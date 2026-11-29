-- =====================================================================
--  RutaCafé RAG · sql/reset.sql
--  Borra TODOS los objetos creados por schema.sql para poder volver a
--  ejecutarlo desde cero. ¡CUIDADO! Elimina también los datos.
--
--  No se usa "DROP SCHEMA public CASCADE": en Supabase el esquema
--  public trae permisos para sus roles internos (anon, authenticated,
--  service_role) que se perderían. Por eso se borran solo nuestros
--  objetos, por nombre.
-- =====================================================================

DROP VIEW IF EXISTS v_metricas_por_estrategia, v_disponibilidad_visitas;

-- CASCADE elimina también triggers, índices y FK que dependen de cada tabla.
DROP TABLE IF EXISTS
    evaluaciones, resultados, query_embeddings, consultas, preguntas_evaluacion,
    embeddings_imagen, embeddings_texto,
    imagen_etiqueta, etiquetas, imagenes, documentos, idiomas,
    resenas, pagos, reservas, visitas_programadas, guias,
    ruta_sitio, rutas, eventos_culturales, sitios_patrimoniales, municipios,
    usuarios
CASCADE;

-- Tablas del esquema ANTERIOR (Entrega 1 original) que ya no existen en el
-- diseño corregido: eran los catálogos criticados en la revisión. Se borran
-- para que la base quede limpia (verificado en Supabase el 29/11/2026).
DROP TABLE IF EXISTS imagen_etiquetas, documento_categoria, categorias, proveedores CASCADE;

DROP FUNCTION IF EXISTS
    reservar(INT, INT, INT, VARCHAR, VARCHAR),
    cancelar_reserva(INT, VARCHAR),
    fn_resena_solo_asistida(),
    fn_resultado_misma_estrategia(),
    fn_evaluacion_requiere_ground_truth();

-- La extensión vector NO se borra: Supabase la comparte con otros esquemas.
