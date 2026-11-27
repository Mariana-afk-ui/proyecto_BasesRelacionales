-- =====================================================================
--  RutaCafé RAG · Pruebas del esquema (sql/pruebas_schema.sql)
--  Ejecutar DESPUÉS de schema.sql, sobre una base de prueba.
--  Cada prueba negativa debe imprimir "OK (rechazado)". Si alguna
--  imprime "FALLA", la restricción no está funcionando.
-- =====================================================================

-- ---------- Datos mínimos ----------
INSERT INTO idiomas (codigo, nombre) VALUES ('es', 'Español'), ('en', 'Inglés');
INSERT INTO usuarios (nombre, email, rol) VALUES
    ('Turista Uno', 't1@correo.co', 'turista'),
    ('Turista Dos', 't2@correo.co', 'turista'),
    ('Eva Evaluadora', 'eva@correo.co', 'evaluador');
INSERT INTO municipios (nombre, departamento) VALUES ('Salamina', 'Caldas');
INSERT INTO sitios_patrimoniales (id_municipio, nombre, tipo_sitio)
    VALUES (1, 'Centro histórico de Salamina', 'centro histórico');
INSERT INTO rutas (nombre, duracion_horas, dificultad) VALUES ('Salamina a pie', 3, 'baja');
INSERT INTO ruta_sitio VALUES (1, 1, 1);
INSERT INTO guias (nombre, email) VALUES ('Guía Uno', 'g1@correo.co');
-- Visita 1: dentro de 5 días, cupo 3.  Visita 2: dentro de 10 horas.
INSERT INTO visitas_programadas (id_ruta, id_guia, fecha_hora, precio, cupo_maximo) VALUES
    (1, 1, now() + INTERVAL '5 days', 40000, 3),
    (1, 1, now() + INTERVAL '10 hours', 40000, 10);

-- Función auxiliar: ejecuta un SQL que DEBE fallar e informa.
CREATE FUNCTION pg_temp.debe_fallar(descripcion TEXT, sql TEXT) RETURNS VOID
LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE sql;
    RAISE NOTICE 'FALLA  · %  (se aceptó y no debía)', descripcion;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'OK (rechazado) · %  → %', descripcion, SQLERRM;
END $$;

-- ---------- 1. Transacciones ----------
SELECT 'Reserva 1 creada: id ' || reservar(1, 1, 2, 'pse', 'REF-001') AS prueba;  -- quedan 1 cupo
SELECT pg_temp.debe_fallar('Sobreventa: pedir 2 cupos cuando queda 1',
    $q$ SELECT reservar(2, 1, 2, 'pse', 'REF-002') $q$);
SELECT pg_temp.debe_fallar('Un evaluador intenta reservar',
    $q$ SELECT reservar(3, 1, 1, 'pse', 'REF-003') $q$);
SELECT pg_temp.debe_fallar('Pago con referencia repetida (debe deshacer también la reserva)',
    $q$ SELECT reservar(2, 1, 1, 'pse', 'REF-001') $q$);
SELECT 'Reservas tras el pago fallido (debe ser 1): ' || count(*) AS prueba FROM reservas;

-- Las secuencias no retroceden con un ROLLBACK: la reserva fallida consumió un id.
-- Por eso se guarda el id que devuelve reservar() en la variable :id_res2.
SELECT reservar(2, 2, 1, 'tarjeta', 'REF-004') AS id_res2 \gset
SELECT 'Reserva 2 creada en visita de mañana: id ' || :id_res2 AS prueba;
SELECT pg_temp.debe_fallar('Cancelar con menos de 24 h de anticipación',
    format($q$ SELECT cancelar_reserva(%s, 'REF-005') $q$, :id_res2));

SELECT cancelar_reserva(1, 'REF-006');
SELECT 'Tras cancelar: estado=' || estado AS prueba FROM reservas WHERE id_reserva = 1;
SELECT 'Movimientos de la reserva 1: ' || string_agg(tipo || ' ' || monto, ', ') AS prueba
    FROM pagos WHERE id_reserva = 1;
SELECT 'Cupos disponibles visita 1 (debe volver a 3): ' || cupos_disponibles AS prueba
    FROM v_disponibilidad_visitas WHERE id_visita = 1;
SELECT pg_temp.debe_fallar('Cancelar dos veces la misma reserva',
    $q$ SELECT cancelar_reserva(1, 'REF-007') $q$);

-- ---------- 2. Reseñas ----------
SELECT pg_temp.debe_fallar('Reseñar una reserva no asistida',
    format($q$ INSERT INTO resenas (id_reserva, calificacion) VALUES (%s, 5) $q$, :id_res2));
UPDATE reservas SET estado = 'asistida' WHERE id_reserva = :id_res2;
INSERT INTO resenas (id_reserva, calificacion, comentario) VALUES (:id_res2, 5, 'Excelente');
SELECT pg_temp.debe_fallar('Segunda reseña para la misma reserva',
    format($q$ INSERT INTO resenas (id_reserva, calificacion) VALUES (%s, 4) $q$, :id_res2));

-- ---------- 3. Corpus ----------
-- A partir de aquí cada id se captura con RETURNING … \gset, porque
-- los INSERT que fallan a propósito también consumen valores de las
-- secuencias SERIAL (no retroceden con el ROLLBACK).
INSERT INTO documentos (id_idioma, id_sitio, titulo, contenido_texto, fuente_url, licencia)
    VALUES (1, 1, 'Salamina', 'Texto de prueba…', 'https://es.wikipedia.org/wiki/Salamina', 'CC BY-SA 4.0')
    RETURNING id_doc AS id_doc1 \gset
SELECT pg_temp.debe_fallar('Documento sobre un sitio Y un municipio a la vez',
    $q$ INSERT INTO documentos (id_idioma, id_sitio, id_municipio, titulo, contenido_texto, fuente_url, licencia)
        VALUES (1, 1, 1, 'X', 'X', 'https://x.org/1', 'CC BY') $q$);
SELECT pg_temp.debe_fallar('Documento sin ningún tema',
    $q$ INSERT INTO documentos (id_idioma, titulo, contenido_texto, fuente_url, licencia)
        VALUES (1, 'X', 'X', 'https://x.org/2', 'CC BY') $q$);
INSERT INTO imagenes (id_doc, ruta_archivo, licencia) VALUES (:id_doc1, 'imgs/salamina_01.jpg', 'CC BY 4.0')
    RETURNING id_img AS id_img1 \gset
-- Documento 2: sobre el municipio, en inglés y SIN imágenes (para la prueba de borrado).
INSERT INTO documentos (id_idioma, id_municipio, titulo, contenido_texto, fuente_url, licencia)
    VALUES (2, 1, 'Salamina (EN)', 'Test text…', 'https://en.wikipedia.org/wiki/Salamina', 'CC BY-SA 4.0')
    RETURNING id_doc AS id_doc2 \gset

-- ---------- 4. Vectores ----------
-- Vectores sintéticos de la dimensión correcta (en el proyecto los
-- produce el modelo). array_fill crea un arreglo de n posiciones.
INSERT INTO embeddings_texto (id_doc, estrategia_chunking, chunk_index, chunk_texto, num_tokens, vector_embedding)
    VALUES (:id_doc1, 'fixed-size', 0, 'chunk fixed', 200, array_fill(0.1, ARRAY[384])::vector)
    RETURNING id_chunk AS ch_fixed \gset
INSERT INTO embeddings_texto (id_doc, estrategia_chunking, chunk_index, chunk_texto, num_tokens, vector_embedding)
    VALUES (:id_doc1, 'semantic', 0, 'chunk sem', 150, array_fill(0.2, ARRAY[384])::vector)
    RETURNING id_chunk AS ch_sem \gset
INSERT INTO embeddings_texto (id_doc, estrategia_chunking, chunk_index, chunk_texto, num_tokens, vector_embedding)
    VALUES (:id_doc2, 'semantic', 0, 'chunk doc2', 120, array_fill(0.4, ARRAY[384])::vector)
    RETURNING id_chunk AS ch_doc2 \gset
SELECT pg_temp.debe_fallar('Embedding de texto con dimensión 512 en VECTOR(384)',
    format($q$ INSERT INTO embeddings_texto (id_doc, estrategia_chunking, chunk_index, chunk_texto, num_tokens, vector_embedding)
        VALUES (%s, 'fixed-size', 1, 'x', 10, array_fill(0.1, ARRAY[512])::vector) $q$, :id_doc1));
SELECT pg_temp.debe_fallar('Estrategia de chunking inválida',
    format($q$ INSERT INTO embeddings_texto (id_doc, estrategia_chunking, chunk_index, chunk_texto, num_tokens, vector_embedding)
        VALUES (%s, 'recursive', 0, 'x', 10, array_fill(0.1, ARRAY[384])::vector) $q$, :id_doc1));
SELECT pg_temp.debe_fallar('Chunk de 600 tokens (supera el límite de 512 del modelo)',
    format($q$ INSERT INTO embeddings_texto (id_doc, estrategia_chunking, chunk_index, chunk_texto, num_tokens, vector_embedding)
        VALUES (%s, 'fixed-size', 9, 'x', 600, array_fill(0.1, ARRAY[384])::vector) $q$, :id_doc1));
INSERT INTO embeddings_imagen (id_img, vector_embedding) VALUES (:id_img1, array_fill(0.3, ARRAY[512])::vector);

-- ---------- 5. Núcleo RAG ----------
INSERT INTO preguntas_evaluacion (texto_pregunta, ground_truth, en_experimento)
    VALUES ('¿Qué caracteriza la arquitectura de Salamina?', 'Casas de bahareque con balcones…', true)
    RETURNING id_pregunta AS id_preg \gset
-- Consulta A: del banco, estrategia fixed-size.  Consulta B: libre, semantic.
INSERT INTO consultas (id_usuario, id_pregunta, estrategia_chunking, k, modelo_llm)
    VALUES (3, :id_preg, 'fixed-size', 5, 'llama-3.1-8b-instant')
    RETURNING id_consulta AS c_banco \gset
INSERT INTO consultas (id_usuario, texto_libre, estrategia_chunking, k, modelo_llm)
    VALUES (1, 'pueblos con casas antiguas de colores', 'semantic', 5, 'llama-3.1-8b-instant')
    RETURNING id_consulta AS c_libre \gset
SELECT pg_temp.debe_fallar('Consulta con pregunta del banco Y texto libre',
    format($q$ INSERT INTO consultas (id_usuario, id_pregunta, texto_libre, estrategia_chunking, k, modelo_llm)
        VALUES (3, %s, 'x', 'semantic', 5, 'm') $q$, :id_preg));
INSERT INTO query_embeddings (id_consulta, vector_texto, vector_clip)
    VALUES (:c_banco, array_fill(0.1, ARRAY[384])::vector, array_fill(0.3, ARRAY[512])::vector);
SELECT pg_temp.debe_fallar('Query embedding con vector CLIP de 384 (debe ser 512)',
    format($q$ INSERT INTO query_embeddings (id_consulta, vector_texto, vector_clip)
        VALUES (%s, array_fill(0.1, ARRAY[384])::vector, array_fill(0.3, ARRAY[384])::vector) $q$, :c_libre));

INSERT INTO resultados (id_consulta, id_chunk, posicion, score_similitud) VALUES (:c_banco, :ch_fixed, 1, 0.91);
INSERT INTO resultados (id_consulta, id_img,   posicion, score_similitud) VALUES (:c_banco, :id_img1,  2, 0.74);
INSERT INTO resultados (id_consulta, id_chunk, posicion, score_similitud) VALUES (:c_libre, :ch_doc2,  1, 0.88);
SELECT pg_temp.debe_fallar('Resultado con chunk E imagen a la vez (antes lo permitía el OR)',
    format($q$ INSERT INTO resultados (id_consulta, id_chunk, id_img, posicion, score_similitud)
        VALUES (%s, %s, %s, 3, 0.5) $q$, :c_banco, :ch_fixed, :id_img1));
SELECT pg_temp.debe_fallar('Resultado sin chunk ni imagen',
    format($q$ INSERT INTO resultados (id_consulta, posicion, score_similitud) VALUES (%s, 4, 0.5) $q$, :c_banco));
SELECT pg_temp.debe_fallar('Dos resultados en la misma posición',
    format($q$ INSERT INTO resultados (id_consulta, id_img, posicion, score_similitud) VALUES (%s, %s, 1, 0.5) $q$,
           :c_banco, :id_img1));
SELECT pg_temp.debe_fallar('Chunk semantic en una consulta fixed-size (mezcla estrategias)',
    format($q$ INSERT INTO resultados (id_consulta, id_chunk, posicion, score_similitud) VALUES (%s, %s, 5, 0.5) $q$,
           :c_banco, :ch_sem));

INSERT INTO evaluaciones (id_consulta, faithfulness, answer_relevancy, context_recall, modelo_eval)
    VALUES (:c_banco, 0.9, 0.85, 0.8, 'llama-3.1-8b-instant');
SELECT pg_temp.debe_fallar('Evaluar una consulta libre (sin ground truth)',
    format($q$ INSERT INTO evaluaciones (id_consulta, faithfulness, answer_relevancy, context_recall, modelo_eval)
        VALUES (%s, 0.5, 0.5, 0.5, 'm') $q$, :c_libre));
SELECT pg_temp.debe_fallar('Métrica RAGAS fuera de [0,1]',
    format($q$ UPDATE evaluaciones SET faithfulness = 1.4 WHERE id_consulta = %s $q$, :c_banco));

-- ---------- 6. Política de borrado ----------
-- documento 2 → (CASCADE) su chunk → (RESTRICT) el resultado que lo usa.
-- El CASCADE intentaría borrar el chunk, el RESTRICT lo impide y se
-- deshace todo: el documento NO se borra.
SELECT pg_temp.debe_fallar('Borrar un documento cuyo chunk ya fue recuperado (protege el experimento)',
    format($q$ DELETE FROM documentos WHERE id_doc = %s $q$, :id_doc2));
UPDATE documentos SET activo = false WHERE id_doc = :id_doc2;   -- la alternativa correcta
SELECT 'Documento 2 desactivado; su resultado sigue guardado: ' || count(*) AS prueba
    FROM resultados WHERE id_consulta = :c_libre;
SELECT pg_temp.debe_fallar('Borrar una visita con reservas',
    $q$ DELETE FROM visitas_programadas WHERE id_visita = 1 $q$);

-- ---------- 7. Búsqueda vectorial y vistas ----------
SELECT 'Top chunk fixed-size: ' || chunk_texto || ' · score=' ||
       round((1 - (vector_embedding <=> (SELECT vector_texto FROM query_embeddings WHERE id_consulta = :c_banco)))::numeric, 3)
       AS prueba
FROM embeddings_texto
WHERE estrategia_chunking = 'fixed-size'
ORDER BY vector_embedding <=> (SELECT vector_texto FROM query_embeddings WHERE id_consulta = :c_banco)
LIMIT 1;
SELECT * FROM v_metricas_por_estrategia;

-- =====================================================================
-- 8. PRUEBA DE CONCURRENCIA (manual, dos pestañas del SQL Editor o dos
--    conexiones desde Colab). Demuestra que no hay sobreventa.
--    Prerrequisito: una visita con cupo_maximo = 1, aquí con id = :V.
--
--  Pestaña A:   BEGIN;
--               SELECT reservar(1, :V, 1, 'pse', 'CONC-A');
--               -- (no confirmar todavía)
--  Pestaña B:   SELECT reservar(2, :V, 1, 'pse', 'CONC-B');
--               -- queda ESPERANDO: la fila de la visita está bloqueada
--  Pestaña A:   COMMIT;
--  Pestaña B:   termina con  ERROR: Cupo insuficiente: quedan 0 cupos…
--
--  Resultado verificado (PostgreSQL 16 + pgvector): B esperó ~3 s el
--  COMMIT de A y fue rechazada; la visita quedó con 1 sola reserva.
-- =====================================================================

-- Verificación del índice HNSW parcial (debe aparecer
-- "Index Scan using idx_hnsw_chunks_semantic"):
-- EXPLAIN SELECT id_chunk FROM embeddings_texto
--  WHERE estrategia_chunking = 'semantic'
--  ORDER BY vector_embedding <=> (SELECT vector_texto FROM query_embeddings LIMIT 1)
--  LIMIT 5;
