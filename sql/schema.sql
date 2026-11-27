-- =====================================================================
--  RutaCafé RAG · Sistema híbrido relacional-vectorial para consulta y
--  reserva de turismo cultural en el Eje Cafetero
--  Bases de Datos Relacionales · Universidad de Caldas · Entrega 1
--
--  Archivo: sql/schema.sql
--  Entorno: Supabase (PostgreSQL + pgvector), ejecutado desde el SQL
--           Editor o desde Colab con psycopg.
--  Requisito: se ejecuta sin errores sobre una base vacía.
--
--  Organización del script
--    0. Extensión vectorial
--    1. Dominio turístico y transacciones (10 tablas)
--    2. Corpus: documentos, imágenes y catálogos (5 tablas)
--    3. Tablas vectoriales de contenido (2 tablas)
--    4. Núcleo RAG y evaluación (5 tablas + query_embeddings)
--    5. Reglas de negocio que un CHECK no alcanza (triggers)
--    6. Transacciones del negocio: reservar y cancelar
--    7. Vistas (datos derivados que NO se almacenan)
--    8. Índices B-tree y vectoriales (HNSW)
--
--  Política de borrado (corrección de la Entrega 1):
--    · ON DELETE CASCADE solo donde el hijo es un dato derivado o una
--      asociación sin historial: ruta_sitio, imagen_etiqueta y los
--      embeddings de documentos/imágenes/consultas.
--    · ON DELETE RESTRICT en todo lo transaccional y del experimento.
--      Así, borrar un documento que ya fue recuperado en una consulta
--      FALLA (resultados -> chunk es RESTRICT) y no se pierden
--      resultados ni evaluaciones. Esos documentos se desactivan
--      (activo = false) en lugar de borrarse.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 0. EXTENSIÓN VECTORIAL
-- ---------------------------------------------------------------------
-- pgvector agrega el tipo VECTOR(n), los operadores de distancia
-- (<=> coseno, <-> L2, <#> producto interno) y los índices HNSW.
CREATE EXTENSION IF NOT EXISTS vector;


-- =====================================================================
-- 1. DOMINIO TURÍSTICO Y TRANSACCIONES
-- =====================================================================

-- Usuarios del sistema. Un mismo usuario consulta el asistente (RAG)
-- y, si es turista, reserva visitas.
CREATE TABLE usuarios (
    id_usuario      SERIAL       PRIMARY KEY,
    nombre          VARCHAR(100) NOT NULL,
    email           VARCHAR(150) NOT NULL,
    rol             VARCHAR(15)  NOT NULL,
    fecha_registro  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT uq_usuarios_email UNIQUE (email),
    CONSTRAINT ck_usuarios_rol   CHECK (rol IN ('turista', 'admin', 'evaluador'))
);

-- Municipios del Paisaje Cultural Cafetero.
-- departamento es atributo con CHECK (y no tabla aparte) porque solo
-- tiene 4 valores posibles y ningún atributo propio (ver 3.3).
CREATE TABLE municipios (
    id_municipio  SERIAL       PRIMARY KEY,
    nombre        VARCHAR(100) NOT NULL,
    departamento  VARCHAR(20)  NOT NULL,
    CONSTRAINT uq_municipios_nombre_depto UNIQUE (nombre, departamento),
    CONSTRAINT ck_municipios_depto
        CHECK (departamento IN ('Caldas', 'Quindío', 'Risaralda', 'Valle del Cauca'))
);

-- Sitios patrimoniales visitables. Cada sitio está en UN municipio (1:N).
CREATE TABLE sitios_patrimoniales (
    id_sitio      SERIAL        PRIMARY KEY,
    id_municipio  INT           NOT NULL
                  REFERENCES municipios (id_municipio) ON DELETE RESTRICT,
    nombre        VARCHAR(150)  NOT NULL,
    tipo_sitio    VARCHAR(20)   NOT NULL,
    direccion     VARCHAR(200),
    latitud       NUMERIC(9,6),
    longitud      NUMERIC(9,6),
    CONSTRAINT uq_sitios_nombre_municipio UNIQUE (nombre, id_municipio),
    CONSTRAINT ck_sitios_tipo CHECK (tipo_sitio IN
        ('hacienda cafetera', 'museo', 'templo', 'centro histórico', 'mirador', 'parque')),
    CONSTRAINT ck_sitios_latitud  CHECK (latitud  BETWEEN -90  AND 90),
    CONSTRAINT ck_sitios_longitud CHECK (longitud BETWEEN -180 AND 180)
);

-- Eventos culturales (informativos: no se reservan).
CREATE TABLE eventos_culturales (
    id_evento     SERIAL       PRIMARY KEY,
    id_municipio  INT          NOT NULL
                  REFERENCES municipios (id_municipio) ON DELETE RESTRICT,
    nombre        VARCHAR(150) NOT NULL,
    fecha_inicio  DATE         NOT NULL,
    fecha_fin     DATE         NOT NULL,
    CONSTRAINT ck_eventos_fechas CHECK (fecha_fin >= fecha_inicio)
);

-- Rutas guiadas. Toda visita se programa sobre una ruta; una visita a
-- un solo sitio es una ruta de una parada (supuesto de 1.5).
CREATE TABLE rutas (
    id_ruta         SERIAL       PRIMARY KEY,
    nombre          VARCHAR(150) NOT NULL,
    duracion_horas  NUMERIC(4,1) NOT NULL,
    dificultad      VARCHAR(5)   NOT NULL,
    CONSTRAINT uq_rutas_nombre     UNIQUE (nombre),
    CONSTRAINT ck_rutas_duracion   CHECK (duracion_horas > 0),
    CONSTRAINT ck_rutas_dificultad CHECK (dificultad IN ('baja', 'media', 'alta'))
);

-- Relación N:M "incluye" (Ruta–Sitio) con su atributo propio: orden.
-- PK compuesta; orden depende de la clave completa (2FN, ver 3.2).
CREATE TABLE ruta_sitio (
    id_ruta   INT NOT NULL REFERENCES rutas (id_ruta) ON DELETE CASCADE,
    id_sitio  INT NOT NULL REFERENCES sitios_patrimoniales (id_sitio) ON DELETE RESTRICT,
    orden     SMALLINT NOT NULL,
    CONSTRAINT pk_ruta_sitio        PRIMARY KEY (id_ruta, id_sitio),
    CONSTRAINT uq_ruta_sitio_orden  UNIQUE (id_ruta, orden),  -- dos paradas no comparten posición
    CONSTRAINT ck_ruta_sitio_orden  CHECK (orden >= 1)
);

-- Guías turísticos.
CREATE TABLE guias (
    id_guia   SERIAL       PRIMARY KEY,
    nombre    VARCHAR(100) NOT NULL,
    email     VARCHAR(150) NOT NULL,
    telefono  VARCHAR(20),
    CONSTRAINT uq_guias_email UNIQUE (email)
);

-- Salida concreta de una ruta: fecha-hora, precio, cupo y guía.
-- Los cupos DISPONIBLES no se guardan: se calculan (vista
-- v_disponibilidad_visitas) para no almacenar un dato derivado (3FN).
CREATE TABLE visitas_programadas (
    id_visita    SERIAL        PRIMARY KEY,
    id_ruta      INT           NOT NULL REFERENCES rutas (id_ruta) ON DELETE RESTRICT,
    id_guia      INT           NOT NULL REFERENCES guias (id_guia) ON DELETE RESTRICT,
    fecha_hora   TIMESTAMPTZ   NOT NULL,
    precio       NUMERIC(10,2) NOT NULL,   -- precio por persona, en COP
    cupo_maximo  SMALLINT      NOT NULL,
    estado       VARCHAR(10)   NOT NULL DEFAULT 'programada',
    CONSTRAINT uq_visitas_guia_hora UNIQUE (id_guia, fecha_hora),  -- un guía no está en dos visitas a la vez
    CONSTRAINT ck_visitas_precio    CHECK (precio >= 0),
    CONSTRAINT ck_visitas_cupo      CHECK (cupo_maximo > 0),
    CONSTRAINT ck_visitas_estado    CHECK (estado IN ('programada', 'realizada', 'cancelada'))
);

-- Reserva de cupos. Se crea ÚNICAMENTE con la función reservar()
-- (sección 6), que garantiza que no haya sobreventa.
CREATE TABLE reservas (
    id_reserva     SERIAL      PRIMARY KEY,
    id_usuario     INT         NOT NULL REFERENCES usuarios (id_usuario) ON DELETE RESTRICT,
    id_visita      INT         NOT NULL REFERENCES visitas_programadas (id_visita) ON DELETE RESTRICT,
    num_personas   SMALLINT    NOT NULL,
    fecha_reserva  TIMESTAMPTZ NOT NULL DEFAULT now(),
    estado         VARCHAR(10) NOT NULL DEFAULT 'confirmada',
    CONSTRAINT ck_reservas_personas CHECK (num_personas >= 1),
    CONSTRAINT ck_reservas_estado   CHECK (estado IN ('confirmada', 'asistida', 'cancelada'))
);

-- Movimientos de dinero de una reserva (1:N): el pago inicial y, si se
-- cancela, un reembolso. El reembolso es una fila nueva; el pago
-- original nunca se modifica ni se borra.
-- monto NO es derivado: es lo que se cobró en ese momento, aunque el
-- precio de la visita cambie después.
-- Pago simulado: se guarda una referencia, nunca datos de tarjeta.
CREATE TABLE pagos (
    id_pago     SERIAL        PRIMARY KEY,
    id_reserva  INT           NOT NULL REFERENCES reservas (id_reserva) ON DELETE RESTRICT,
    tipo        VARCHAR(10)   NOT NULL,
    monto       NUMERIC(10,2) NOT NULL,
    metodo      VARCHAR(10)   NOT NULL,
    referencia  VARCHAR(40)   NOT NULL,
    fecha       TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT uq_pagos_referencia UNIQUE (referencia),
    CONSTRAINT ck_pagos_tipo   CHECK (tipo IN ('pago', 'reembolso')),
    CONSTRAINT ck_pagos_monto  CHECK (monto > 0),
    CONSTRAINT ck_pagos_metodo CHECK (metodo IN ('tarjeta', 'pse', 'efectivo'))
);

-- Reseña de una visita. Máximo una por reserva (UNIQUE = 1:1) y solo
-- si la reserva está 'asistida' (trigger de la sección 5).
CREATE TABLE resenas (
    id_resena     SERIAL      PRIMARY KEY,
    id_reserva    INT         NOT NULL REFERENCES reservas (id_reserva) ON DELETE RESTRICT,
    calificacion  SMALLINT    NOT NULL,
    comentario    TEXT,
    fecha         TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_resenas_reserva      UNIQUE (id_reserva),
    CONSTRAINT ck_resenas_calificacion CHECK (calificacion BETWEEN 1 AND 5)
);


-- =====================================================================
-- 2. CORPUS: DOCUMENTOS, IMÁGENES Y CATÁLOGOS
-- =====================================================================

-- Catálogo de idiomas (ISO 639-1). Corrige "está_en": un documento
-- está en UN idioma; un idioma tiene MUCHOS documentos.
CREATE TABLE idiomas (
    id_idioma  SERIAL      PRIMARY KEY,
    codigo     CHAR(2)     NOT NULL,
    nombre     VARCHAR(30) NOT NULL,
    CONSTRAINT uq_idiomas_codigo UNIQUE (codigo)
);

-- Documentos del corpus. Cada documento trata EXACTAMENTE UN tema:
-- un municipio, un sitio o un evento (relaciones exclusivas del ERD).
-- No se guarda id_municipio cuando el tema es un sitio, porque
-- id_sitio -> id_municipio sería una dependencia transitiva (3FN).
CREATE TABLE documentos (
    id_doc             SERIAL       PRIMARY KEY,
    id_idioma          INT          NOT NULL REFERENCES idiomas (id_idioma) ON DELETE RESTRICT,
    id_municipio       INT          REFERENCES municipios (id_municipio) ON DELETE RESTRICT,
    id_sitio           INT          REFERENCES sitios_patrimoniales (id_sitio) ON DELETE RESTRICT,
    id_evento          INT          REFERENCES eventos_culturales (id_evento) ON DELETE RESTRICT,
    titulo             VARCHAR(255) NOT NULL,
    contenido_texto    TEXT         NOT NULL,
    fuente_url         VARCHAR(500) NOT NULL,
    autor              VARCHAR(150),
    licencia           VARCHAR(50)  NOT NULL,   -- ej. 'CC BY-SA 4.0'
    fecha_publicacion  DATE,
    activo             BOOLEAN      NOT NULL DEFAULT true,  -- se desactiva en vez de borrarse
    CONSTRAINT uq_documentos_fuente UNIQUE (fuente_url),
    -- num_nonnulls cuenta cuántos argumentos NO son NULL: debe ser
    -- exactamente 1, es decir, un solo tema por documento.
    CONSTRAINT ck_documentos_un_tema
        CHECK (num_nonnulls(id_municipio, id_sitio, id_evento) = 1)
);

-- Imágenes. Cada una pertenece a UN documento (1:N).
CREATE TABLE imagenes (
    id_img        SERIAL       PRIMARY KEY,
    id_doc        INT          NOT NULL REFERENCES documentos (id_doc) ON DELETE RESTRICT,
    ruta_archivo  VARCHAR(500) NOT NULL,   -- ubicación del archivo (Supabase Storage)
    descripcion   TEXT,                    -- pie de foto que se pasa al LLM; no se vectoriza
    autor         VARCHAR(150),
    licencia      VARCHAR(50)  NOT NULL,
    CONSTRAINT uq_imagenes_ruta UNIQUE (ruta_archivo)
);

-- Catálogo controlado de etiquetas de imagen.
CREATE TABLE etiquetas (
    id_etiqueta  SERIAL      PRIMARY KEY,
    nombre       VARCHAR(50) NOT NULL,
    CONSTRAINT uq_etiquetas_nombre UNIQUE (nombre)
);

-- Relación N:M "etiquetada_con". Resuelve el atributo multivaluado
-- "etiquetas" de Imagen (1FN).
CREATE TABLE imagen_etiqueta (
    id_img       INT NOT NULL REFERENCES imagenes (id_img) ON DELETE CASCADE,
    id_etiqueta  INT NOT NULL REFERENCES etiquetas (id_etiqueta) ON DELETE CASCADE,
    CONSTRAINT pk_imagen_etiqueta PRIMARY KEY (id_img, id_etiqueta)
);


-- =====================================================================
-- 3. TABLAS VECTORIALES DE CONTENIDO
-- =====================================================================

-- Chunks de documentos con su embedding (entidad "Chunk" del ERD).
-- Cada documento se divide con las 3 estrategias, así que hay un
-- conjunto de chunks por estrategia en la misma tabla.
-- Modelo: intfloat/multilingual-e5-small (384 dim, multilingüe,
-- hasta 512 tokens), con el prefijo "passage: " al vectorizar.
-- El título del documento se antepone a cada chunk antes de vectorizarlo.
CREATE TABLE embeddings_texto (
    id_chunk             SERIAL       PRIMARY KEY,
    id_doc               INT          NOT NULL
                         REFERENCES documentos (id_doc) ON DELETE CASCADE,  -- derivado del documento
    estrategia_chunking  VARCHAR(15)  NOT NULL,
    chunk_index          INT          NOT NULL,  -- posición del chunk dentro del documento (0, 1, 2…)
    chunk_texto          TEXT         NOT NULL,
    num_tokens           INT          NOT NULL,  -- medido con el tokenizador del propio e5
    vector_embedding     VECTOR(384)  NOT NULL,
    modelo               VARCHAR(100) NOT NULL DEFAULT 'intfloat/multilingual-e5-small',
    CONSTRAINT uq_chunk UNIQUE (id_doc, estrategia_chunking, chunk_index),
    CONSTRAINT ck_chunk_estrategia
        CHECK (estrategia_chunking IN ('fixed-size', 'sentence-aware', 'semantic')),
    CONSTRAINT ck_chunk_tokens CHECK (num_tokens BETWEEN 1 AND 512)  -- límite del modelo e5
);

-- Embedding visual de cada imagen (1:1).
-- Modelo: clip-ViT-B-32 aplicado a los PÍXELES (cargados con PIL),
-- nunca a la cadena ruta_archivo.
CREATE TABLE embeddings_imagen (
    id_emb_img        SERIAL       PRIMARY KEY,
    id_img            INT          NOT NULL
                      REFERENCES imagenes (id_img) ON DELETE CASCADE,  -- derivado de la imagen
    vector_embedding  VECTOR(512)  NOT NULL,
    modelo            VARCHAR(100) NOT NULL DEFAULT 'clip-ViT-B-32',
    CONSTRAINT uq_emb_imagen UNIQUE (id_img)
);


-- =====================================================================
-- 4. NÚCLEO RAG Y EVALUACIÓN
-- =====================================================================

-- Banco de preguntas con respuesta esperada (ground truth).
-- Sin esta tabla no se puede calcular context_recall.
-- en_experimento = true marca las 10 preguntas del set fijo del
-- experimento de chunking; el resto completa las ≥ 20 de RAGAS.
CREATE TABLE preguntas_evaluacion (
    id_pregunta     SERIAL  PRIMARY KEY,
    texto_pregunta  TEXT    NOT NULL,
    ground_truth    TEXT    NOT NULL,
    en_experimento  BOOLEAN NOT NULL DEFAULT false,
    CONSTRAINT uq_preguntas_texto UNIQUE (texto_pregunta)
);

-- Cada ejecución del pipeline RAG.
-- · estrategia_chunking y k registran la configuración, para saber
--   qué estrategia produjo cada respuesta (corrección del profesor).
-- · Una consulta es del banco (id_pregunta) O libre (texto_libre), nunca
--   las dos: si fuera del banco y también guardara el texto, existiría
--   id_consulta -> id_pregunta -> texto_pregunta (transitiva, 3FN).
CREATE TABLE consultas (
    id_consulta          SERIAL       PRIMARY KEY,
    id_usuario           INT          NOT NULL REFERENCES usuarios (id_usuario) ON DELETE RESTRICT,
    id_pregunta          INT          REFERENCES preguntas_evaluacion (id_pregunta) ON DELETE RESTRICT,
    texto_libre          TEXT,
    estrategia_chunking  VARCHAR(15)  NOT NULL,
    k                    SMALLINT     NOT NULL,
    modelo_llm           VARCHAR(100) NOT NULL,   -- ej. 'llama-3.1-8b-instant' (Groq)
    respuesta_generada   TEXT,                    -- NULL hasta que el LLM responde
    fecha                TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_consultas_estrategia
        CHECK (estrategia_chunking IN ('fixed-size', 'sentence-aware', 'semantic')),
    CONSTRAINT ck_consultas_k CHECK (k BETWEEN 1 AND 20),
    CONSTRAINT ck_consultas_origen CHECK (num_nonnulls(id_pregunta, texto_libre) = 1)
);

-- Vectores de la pregunta (1:1 con consulta). Se guardan DOS porque
-- vienen de modelos y espacios distintos (corrección del profesor):
-- · vector_texto (384): multilingual-e5-small con prefijo "query: ",
--   para comparar contra embeddings_texto.
-- · vector_clip (512): clip-ViT-B-32-multilingual-v1, en el espacio de
--   las imágenes, para texto→imagen.
CREATE TABLE query_embeddings (
    id_qemb       SERIAL       PRIMARY KEY,
    id_consulta   INT          NOT NULL
                  REFERENCES consultas (id_consulta) ON DELETE CASCADE,  -- derivado de la consulta
    vector_texto  VECTOR(384)  NOT NULL,
    vector_clip   VECTOR(512)  NOT NULL,
    modelo_texto  VARCHAR(100) NOT NULL DEFAULT 'intfloat/multilingual-e5-small',
    modelo_clip   VARCHAR(100) NOT NULL DEFAULT 'clip-ViT-B-32-multilingual-v1',
    CONSTRAINT uq_qemb_consulta UNIQUE (id_consulta)
);

-- Cada elemento recuperado por una consulta: UN chunk o UNA imagen.
-- · Apunta al chunk, no al documento (corrección del profesor).
-- · posicion = puesto en el ranking (1 = el más similar), única por consulta.
-- · El CHECK es EXCLUSIVO (= 1). Con el OR anterior se aceptaban filas
--   con chunk e imagen a la vez.
-- · score_similitud = 1 - distancia coseno (operador <=>).
CREATE TABLE resultados (
    id_resultado     SERIAL   PRIMARY KEY,
    id_consulta      INT      NOT NULL REFERENCES consultas (id_consulta) ON DELETE RESTRICT,
    id_chunk         INT      REFERENCES embeddings_texto (id_chunk) ON DELETE RESTRICT,
    id_img           INT      REFERENCES imagenes (id_img) ON DELETE RESTRICT,
    posicion         SMALLINT NOT NULL,
    score_similitud  REAL     NOT NULL,
    CONSTRAINT ck_resultados_un_elemento CHECK (num_nonnulls(id_chunk, id_img) = 1),
    CONSTRAINT uq_resultados_posicion    UNIQUE (id_consulta, posicion),
    CONSTRAINT ck_resultados_posicion    CHECK (posicion >= 1),
    CONSTRAINT ck_resultados_score       CHECK (score_similitud BETWEEN -1 AND 1)
);

-- Métricas RAGAS de una consulta (0 o 1 por consulta). Se insertan
-- DESPUÉS de generar la respuesta, por eso la participación de
-- Consulta es parcial. Solo se evalúan consultas del banco (trigger).
CREATE TABLE evaluaciones (
    id_eval            SERIAL       PRIMARY KEY,
    id_consulta        INT          NOT NULL REFERENCES consultas (id_consulta) ON DELETE RESTRICT,
    faithfulness       REAL         NOT NULL,
    answer_relevancy   REAL         NOT NULL,
    context_recall     REAL         NOT NULL,
    context_precision  REAL,                  -- métrica opcional (nota extra)
    modelo_eval        VARCHAR(100) NOT NULL, -- LLM juez usado por RAGAS
    fecha              TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT uq_evaluaciones_consulta UNIQUE (id_consulta),  -- 1:1
    CONSTRAINT ck_eval_faithfulness  CHECK (faithfulness      BETWEEN 0 AND 1),
    CONSTRAINT ck_eval_relevancy     CHECK (answer_relevancy  BETWEEN 0 AND 1),
    CONSTRAINT ck_eval_recall        CHECK (context_recall    BETWEEN 0 AND 1),
    CONSTRAINT ck_eval_precision     CHECK (context_precision BETWEEN 0 AND 1)
);


-- =====================================================================
-- 5. REGLAS DE NEGOCIO QUE UN CHECK NO ALCANZA (TRIGGERS)
--    Un CHECK solo ve la fila que se inserta; estas reglas necesitan
--    consultar otra tabla.
-- =====================================================================

-- 5.1 Solo se reseña una reserva en estado 'asistida'.
CREATE FUNCTION fn_resena_solo_asistida() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF (SELECT estado FROM reservas WHERE id_reserva = NEW.id_reserva) <> 'asistida' THEN
        RAISE EXCEPTION 'Solo se puede reseñar una reserva asistida (reserva %)', NEW.id_reserva;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_resena_solo_asistida
    BEFORE INSERT OR UPDATE ON resenas
    FOR EACH ROW EXECUTE FUNCTION fn_resena_solo_asistida();

-- 5.2 Un chunk recuperado debe ser de la MISMA estrategia de la
--     consulta. Si no, el experimento mezclaría estrategias y la
--     comparación dejaría de ser válida.
CREATE FUNCTION fn_resultado_misma_estrategia() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.id_chunk IS NOT NULL AND
       (SELECT estrategia_chunking FROM embeddings_texto WHERE id_chunk = NEW.id_chunk)
       <> (SELECT estrategia_chunking FROM consultas WHERE id_consulta = NEW.id_consulta) THEN
        RAISE EXCEPTION 'El chunk % no pertenece a la estrategia de la consulta %',
                        NEW.id_chunk, NEW.id_consulta;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_resultado_misma_estrategia
    BEFORE INSERT OR UPDATE ON resultados
    FOR EACH ROW EXECUTE FUNCTION fn_resultado_misma_estrategia();

-- 5.3 Solo se evalúan consultas ligadas a una pregunta del banco,
--     porque context_recall necesita un ground truth.
CREATE FUNCTION fn_evaluacion_requiere_ground_truth() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF (SELECT id_pregunta FROM consultas WHERE id_consulta = NEW.id_consulta) IS NULL THEN
        RAISE EXCEPTION 'La consulta % no tiene ground truth y no puede evaluarse', NEW.id_consulta;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER trg_evaluacion_requiere_ground_truth
    BEFORE INSERT OR UPDATE ON evaluaciones
    FOR EACH ROW EXECUTE FUNCTION fn_evaluacion_requiere_ground_truth();


-- =====================================================================
-- 6. TRANSACCIONES DEL NEGOCIO
--    Una función PL/pgSQL se ejecuta de forma ATÓMICA: si cualquier
--    paso lanza un error (RAISE EXCEPTION, CHECK, FK…), se deshace
--    TODO lo que hizo (equivale a un ROLLBACK). Si termina bien, sus
--    cambios se confirman con el COMMIT de la transacción que la llamó.
--    Desde Colab:  SELECT reservar(…);  dentro de un bloque con commit.
-- =====================================================================

-- 6.1 RESERVAR (RF-02).
-- Concurrencia: SELECT … FOR UPDATE bloquea la fila de la visita.
-- Si dos turistas reservan el último cupo al mismo tiempo, el segundo
-- ESPERA a que el primero termine, recalcula los cupos y recibe el
-- error 'Cupo insuficiente'. Así no puede haber sobreventa.
CREATE FUNCTION reservar(
    p_id_usuario  INT,
    p_id_visita   INT,
    p_personas    INT,
    p_metodo      VARCHAR,
    p_referencia  VARCHAR
) RETURNS INT
LANGUAGE plpgsql AS $$
DECLARE
    v_visita      visitas_programadas%ROWTYPE;
    v_ocupados    INT;
    v_id_reserva  INT;
BEGIN
    -- (1) Solo los turistas reservan.
    IF NOT EXISTS (SELECT 1 FROM usuarios
                   WHERE id_usuario = p_id_usuario AND rol = 'turista') THEN
        RAISE EXCEPTION 'El usuario % no existe o no es turista', p_id_usuario;
    END IF;

    -- (2) Bloquear la visita: nadie más puede reservarla hasta que
    --     esta transacción termine.
    SELECT * INTO v_visita
    FROM visitas_programadas
    WHERE id_visita = p_id_visita
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'La visita % no existe', p_id_visita;
    END IF;
    IF v_visita.estado <> 'programada' OR v_visita.fecha_hora <= now() THEN
        RAISE EXCEPTION 'La visita % no está disponible para reservas', p_id_visita;
    END IF;

    -- (3) Calcular los cupos ocupados (no se almacenan, 3FN).
    --     Las reservas canceladas liberan sus cupos.
    SELECT COALESCE(SUM(num_personas), 0) INTO v_ocupados
    FROM reservas
    WHERE id_visita = p_id_visita
      AND estado IN ('confirmada', 'asistida');

    IF v_ocupados + p_personas > v_visita.cupo_maximo THEN
        RAISE EXCEPTION 'Cupo insuficiente: quedan % cupos en la visita %',
                        v_visita.cupo_maximo - v_ocupados, p_id_visita;
    END IF;

    -- (4) Registrar la reserva y su pago. Si el pago falla (por ejemplo,
    --     referencia repetida), también se deshace la reserva.
    INSERT INTO reservas (id_usuario, id_visita, num_personas)
    VALUES (p_id_usuario, p_id_visita, p_personas)
    RETURNING id_reserva INTO v_id_reserva;

    INSERT INTO pagos (id_reserva, tipo, monto, metodo, referencia)
    VALUES (v_id_reserva, 'pago', v_visita.precio * p_personas, p_metodo, p_referencia);

    RETURN v_id_reserva;
END $$;

-- 6.2 CANCELAR (RF-03).
-- Solo reservas 'confirmada' y hasta 24 h antes de la visita. Cambia el
-- estado (lo que libera los cupos) y registra el reembolso, todo junto.
CREATE FUNCTION cancelar_reserva(
    p_id_reserva  INT,
    p_referencia  VARCHAR
) RETURNS VOID
LANGUAGE plpgsql AS $$
DECLARE
    v_estado      VARCHAR;
    v_fecha_hora  TIMESTAMPTZ;
    v_pagado      NUMERIC;
    v_metodo      VARCHAR;
BEGIN
    -- Bloquear la reserva para que no se cancele dos veces en paralelo.
    SELECT r.estado, v.fecha_hora INTO v_estado, v_fecha_hora
    FROM reservas r
    JOIN visitas_programadas v ON v.id_visita = r.id_visita
    WHERE r.id_reserva = p_id_reserva
    FOR UPDATE OF r;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'La reserva % no existe', p_id_reserva;
    END IF;
    IF v_estado <> 'confirmada' THEN
        RAISE EXCEPTION 'Solo se cancelan reservas confirmadas (estado actual: %)', v_estado;
    END IF;
    IF v_fecha_hora - now() < INTERVAL '24 hours' THEN
        RAISE EXCEPTION 'Solo se puede cancelar hasta 24 h antes de la visita';
    END IF;

    UPDATE reservas SET estado = 'cancelada' WHERE id_reserva = p_id_reserva;

    -- El reembolso devuelve lo que se pagó, con el mismo método.
    SELECT SUM(monto), MIN(metodo) INTO v_pagado, v_metodo
    FROM pagos
    WHERE id_reserva = p_id_reserva AND tipo = 'pago';

    INSERT INTO pagos (id_reserva, tipo, monto, metodo, referencia)
    VALUES (p_id_reserva, 'reembolso', v_pagado, v_metodo, p_referencia);
END $$;


-- =====================================================================
-- 7. VISTAS: DATOS DERIVADOS QUE NO SE ALMACENAN
-- =====================================================================

-- Cupos disponibles por visita (RF-01). Se calculan en cada consulta
-- en lugar de guardarse, para que nunca se desincronicen.
CREATE VIEW v_disponibilidad_visitas AS
SELECT v.id_visita,
       v.id_ruta,
       v.fecha_hora,
       v.precio,
       v.cupo_maximo,
       v.cupo_maximo - COALESCE(SUM(r.num_personas)
                               FILTER (WHERE r.estado IN ('confirmada', 'asistida')), 0)
           AS cupos_disponibles
FROM visitas_programadas v
LEFT JOIN reservas r ON r.id_visita = v.id_visita
WHERE v.estado = 'programada'
GROUP BY v.id_visita;

-- Comparación del experimento de chunking (RF-14): promedio de las
-- métricas RAGAS por estrategia, solo sobre el set fijo de preguntas.
CREATE VIEW v_metricas_por_estrategia AS
SELECT c.estrategia_chunking,
       COUNT(*)                          AS n_consultas,
       ROUND(AVG(e.faithfulness)::numeric, 3)     AS faithfulness_prom,
       ROUND(AVG(e.answer_relevancy)::numeric, 3) AS answer_relevancy_prom,
       ROUND(AVG(e.context_recall)::numeric, 3)   AS context_recall_prom
FROM evaluaciones e
JOIN consultas c            ON c.id_consulta = e.id_consulta
JOIN preguntas_evaluacion p ON p.id_pregunta = c.id_pregunta
WHERE p.en_experimento
GROUP BY c.estrategia_chunking;


-- =====================================================================
-- 8. ÍNDICES
-- =====================================================================

-- 8.1 B-tree. PostgreSQL NO crea índices automáticos sobre las FK.
--     Estos aceleran los JOIN y los filtros de las consultas híbridas,
--     y la verificación de RESTRICT al borrar.
CREATE INDEX idx_sitios_municipio       ON sitios_patrimoniales (id_municipio);
CREATE INDEX idx_eventos_municipio      ON eventos_culturales (id_municipio, fecha_inicio);
CREATE INDEX idx_ruta_sitio_sitio       ON ruta_sitio (id_sitio);
CREATE INDEX idx_visitas_ruta_fecha     ON visitas_programadas (id_ruta, fecha_hora);
CREATE INDEX idx_reservas_visita_estado ON reservas (id_visita, estado);
CREATE INDEX idx_reservas_usuario       ON reservas (id_usuario);
CREATE INDEX idx_pagos_reserva          ON pagos (id_reserva);
CREATE INDEX idx_documentos_idioma      ON documentos (id_idioma);
CREATE INDEX idx_documentos_municipio   ON documentos (id_municipio);
CREATE INDEX idx_documentos_sitio       ON documentos (id_sitio);
CREATE INDEX idx_documentos_evento      ON documentos (id_evento);
CREATE INDEX idx_imagenes_doc           ON imagenes (id_doc);
CREATE INDEX idx_imagen_etiqueta_etq    ON imagen_etiqueta (id_etiqueta);
CREATE INDEX idx_consultas_pregunta     ON consultas (id_pregunta, estrategia_chunking);
CREATE INDEX idx_consultas_usuario      ON consultas (id_usuario);
CREATE INDEX idx_resultados_chunk       ON resultados (id_chunk);
CREATE INDEX idx_resultados_img         ON resultados (id_img);
-- embeddings_texto(id_doc) ya queda indexado por UNIQUE (id_doc, estrategia, chunk_index).

-- 8.2 Índices vectoriales HNSW con distancia coseno (vector_cosine_ops).
--
-- embeddings_texto: un índice PARCIAL por estrategia. Toda búsqueda
-- filtra por una sola estrategia (WHERE estrategia_chunking = '…').
-- Con un único índice global, pgvector busca los k vecinos entre los
-- chunks de las 3 estrategias y aplica el filtro DESPUÉS, por lo que
-- puede devolver menos de k resultados. Con índices parciales, cada
-- búsqueda recorre solo los chunks de su estrategia.
CREATE INDEX idx_hnsw_chunks_fixed ON embeddings_texto
    USING hnsw (vector_embedding vector_cosine_ops)
    WHERE estrategia_chunking = 'fixed-size';
CREATE INDEX idx_hnsw_chunks_sentence ON embeddings_texto
    USING hnsw (vector_embedding vector_cosine_ops)
    WHERE estrategia_chunking = 'sentence-aware';
CREATE INDEX idx_hnsw_chunks_semantic ON embeddings_texto
    USING hnsw (vector_embedding vector_cosine_ops)
    WHERE estrategia_chunking = 'semantic';

-- embeddings_imagen: para texto→imagen e imagen→imagen.
CREATE INDEX idx_hnsw_imagenes ON embeddings_imagen
    USING hnsw (vector_embedding vector_cosine_ops);

-- query_embeddings: SIN índice HNSW (corrección del profesor). Las
-- preguntas nunca se buscan por similitud entre sí; su vector solo se
-- usa como punto de partida para buscar chunks e imágenes.

-- ============================ FIN ===================================
