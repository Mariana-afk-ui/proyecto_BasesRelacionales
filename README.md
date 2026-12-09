# RutaCafé RAG · Sistema híbrido relacional-vectorial

Proyecto final de **Bases de Datos Relacionales** · Universidad de Caldas · 2026-2

**Integrantes:** Ana Sofía Rendón Aguirre · Sergio Molina Serna · Mariana Alzate Salazar

RutaCafé es un operador de turismo cultural en el **Paisaje Cultural Cafetero**. El sistema combina:

- **Una base relacional transaccional**: municipios, sitios patrimoniales, eventos, rutas, guías, visitas programadas, reservas, pagos y reseñas. Las reservas se hacen sin sobreventa, aunque dos turistas reserven a la vez.
- **Búsqueda vectorial** con pgvector sobre 101 artículos de Wikipedia (español e inglés) y 407 fotografías de Wikimedia Commons.
- **Un asistente RAG** que responde preguntas en lenguaje natural citando sus fuentes y agrega la disponibilidad real de las visitas.
- **Un experimento** que compara tres estrategias de chunking (fixed-size, sentence-aware y semantic), evaluado con RAGAS.

## Entorno

| Elemento | Valor |
|---|---|
| Base de datos | Supabase · PostgreSQL 17.11 · pgvector 0.8.2 |
| Ejecución | Google Colab (Python 3, psycopg 3) |
| Embeddings de texto | `intfloat/multilingual-e5-small` (384 dimensiones) |
| Embeddings de imagen | `clip-ViT-B-32` y, para la pregunta, `clip-ViT-B-32-multilingual-v1` (512 dimensiones) |
| LLM (respuestas) | `openai/gpt-oss-20b` en Groq (plan gratuito) |
| LLM juez (RAGAS 0.4.4) | `openai/gpt-oss-120b` en Groq |

Las credenciales **no están en el repositorio**: los notebooks las leen de los secretos de Colab `SUPABASE_DB_URL` y `GROQ_API_KEY`.

## Estructura del repositorio

```
├── entrega1/          Documento corregido de la Entrega 1 (PDF) y ERD en notación Chen (PNG, SVG, fuente .dot)
├── informe/           Informe final de la Entrega 2
├── sql/
│   ├── schema.sql          Esquema completo: 23 tablas, triggers, funciones transaccionales, vistas e índices
│   ├── pruebas_schema.sql  22 casos que el esquema debe rechazar y prueba de concurrencia
│   └── reset.sql           Borra el esquema (solo para empezar de cero)
├── data/
│   ├── catalogo_dominio.json  Municipios, sitios, eventos y rutas reales del Paisaje Cultural Cafetero
│   └── banco_preguntas.csv    30 preguntas con ground truth verificado (10 del experimento)
├── notebooks/         Pipeline completo, del 01 al 09 (ver abajo)
├── resultados/        Resultados de las consultas (paso 6), de la evaluación RAGAS (paso 8), gráfico y capturas
└── base_exportada/    Copia completa de la base (CSV comprimidos + manifiesto) para revisar o restaurar
```

## Notebooks, en orden de ejecución

| # | Notebook | Qué hace |
|---|---|---|
| 01 | `01_configuracion.ipynb` | Conecta con Supabase, muestra las versiones y crea el esquema desde `sql/schema.sql` |
| 02 | `02_datos_dominio.ipynb` | Carga el catálogo real y genera los datos transaccionales (semilla fija), con reservas hechas por la función `reservar()` |
| 03 | `03_corpus.ipynb` | Descarga los artículos de Wikipedia y las imágenes de Wikimedia Commons |
| 04 | `04_chunking_embeddings.ipynb` | Divide los documentos con las 3 estrategias y calcula los embeddings de texto e imagen |
| 05 | `05_banco_preguntas.ipynb` | Cura el corpus y carga el banco de preguntas con ground truth |
| 06 | `06_consultas.ipynb` | Consultas SQL, transaccionales (incluida concurrencia real), vectoriales e híbridas, con sus tiempos |
| 07 | `07_pipeline_rag.ipynb` | Asistente RAG para turistas y generación de las respuestas del experimento y del banco |
| 08 | `08_evaluacion_ragas.ipynb` | Evaluación RAGAS, análisis estadístico del experimento y evaluación general con 30 pares |
| 09 | `09_exportar_base.ipynb` | Exporta la base a `base_exportada/` y permite restaurarla en otra base |

> ⚠️ **Los notebooks 01 a 05 cargan datos y se ejecutan una sola vez, en orden, sobre una base vacía.** Por eso se suben sin salidas: volver a ejecutar el 02, el 03 o el 04 duplicaría o cambiaría los datos ya evaluados. Los notebooks 06 a 09 solo leen la base (salvo la evaluación del 08, que guarda las notas) y se suben con sus salidas.

## Cómo revisar el proyecto sin ejecutar nada

- **Consultas y tiempos:** `resultados/resultados_paso6.md` y las salidas de `notebooks/06_consultas.ipynb`.
- **Respuestas del asistente:** salidas de `notebooks/07_pipeline_rag.ipynb`.
- **Experimento de chunking:** `resultados/resultados_paso8.md` y `resultados/grafico_paso8.png`.
- **Datos completos:** `base_exportada/manifiesto.json` lista las filas de cada tabla.

## Cómo reconstruir la base

1. Crear un proyecto en Supabase y guardar su cadena de conexión (Session pooler) en el secreto de Colab `SUPABASE_DB_URL`.
2. **Opción A, idéntica a la evaluada:** ejecutar la sección 4 de `09_exportar_base.ipynb` sobre la base vacía. Restaura las 23 tablas desde `base_exportada/` y verifica las filas contra el manifiesto.
3. **Opción B, desde cero:** ejecutar los notebooks 01 a 08 en orden. El corpus puede variar un poco, porque Wikipedia cambia con el tiempo.

## Licencias de los datos

Los textos provienen de Wikipedia (CC BY-SA 4.0) y las imágenes de Wikimedia Commons, con licencias libres. Cada documento e imagen guarda en la base su autor, su licencia y su URL de origen. Los usuarios, reservas y pagos son sintéticos (Faker) y los pagos son simulados.
