# Copia de la base de datos de RutaCafé RAG

Exportada el 2026-12-09T01:22:19 desde Supabase (PostgreSQL 17.11, pgvector 0.8.2).
Contiene las 23 tablas del esquema, con todas sus filas, incluidos los embeddings,
las consultas del experimento y sus evaluaciones RAGAS. `manifiesto.json` lista las filas de cada tabla.

## Cómo restaurarla

En una base **vacía** con PostgreSQL 15 o superior y la extensión pgvector:

1. Ejecutar `schema.sql`: crea las tablas, restricciones, triggers, funciones, vistas e índices.
2. Cargar las tablas **en el orden** de `orden_de_carga` (`manifiesto.json`), cada archivo con
   `COPY <tabla> (<columnas>) FROM STDIN WITH (FORMAT csv)`; los archivos están comprimidos con gzip.
3. Ajustar las secuencias con `setval` a los valores de `secuencias` (`manifiesto.json`).

La sección 4 del notebook `notebooks/09_exportar_base.ipynb` hace los tres pasos automáticamente.
