[resultados_paso8.md](https://github.com/user-attachments/files/36071107/resultados_paso8.md)
# Resultados del Paso 8 · Evaluación RAGAS

Juez: `ragas 0.4.4 · openai/gpt-oss-120b` · answer_relevancy con strictness = 1 y embeddings e5 · 30 evaluaciones · 2026-12-07 14:34

## Promedio ± desviación estándar por estrategia

| estrategia     |   n | faithfulness   | answer_relevancy   | context_recall   |   tokens_contexto |   respuestas_no_encontre |
|:---------------|----:|:---------------|:-------------------|:-----------------|------------------:|-------------------------:|
| fixed-size     |  10 | 0.980 ± 0.063  | 0.938 ± 0.043      | 1.000 ± 0.000    |              1251 |                        0 |
| sentence-aware |  10 | 0.900 ± 0.316  | 0.830 ± 0.293      | 0.900 ± 0.316    |               984 |                        1 |
| semantic       |  10 | 0.980 ± 0.063  | 0.910 ± 0.031      | 1.000 ± 0.000    |              1073 |                        0 |


## Comparaciones pareadas (Wilcoxon)

| métrica          | comparación                  |   n |   gana |   empata |   pierde |   dif. mediana |   r rango-biserial |      p |   p (Holm) |
|:-----------------|:-----------------------------|----:|-------:|---------:|---------:|---------------:|-------------------:|-------:|-----------:|
| faithfulness     | semantic vs fixed-size       |  10 |      0 |       10 |        0 |          0     |               0    | 1      |     1      |
| faithfulness     | sentence-aware vs fixed-size |  10 |      1 |        8 |        1 |          0     |              -0.33 | 1      |     1      |
| faithfulness     | semantic vs sentence-aware   |  10 |      1 |        8 |        1 |          0     |               0.33 | 1      |     1      |
| answer_relevancy | semantic vs fixed-size       |  10 |      0 |        4 |        6 |         -0.008 |              -1    | 0.0312 |     0.2812 |
| answer_relevancy | sentence-aware vs fixed-size |  10 |      1 |        2 |        7 |         -0.024 |              -0.83 | 0.0391 |     0.3125 |
| answer_relevancy | semantic vs sentence-aware   |  10 |      2 |        4 |        4 |          0     |              -0.33 | 0.5625 |     1      |
| context_recall   | semantic vs fixed-size       |  10 |      0 |       10 |        0 |          0     |               0    | 1      |     1      |
| context_recall   | sentence-aware vs fixed-size |  10 |      0 |        9 |        1 |          0     |              -1    | 1      |     1      |
| context_recall   | semantic vs sentence-aware   |  10 |      1 |        9 |        0 |          0     |               1    | 1      |     1      |


## Hipótesis

- **context_recall**: semantic gana en **0** de 10 preguntas (empata 10, pierde 0) → criterio de ≥ 7: **no se cumple ❌** · p unilateral = 1.000 · orden de promedios predicho: no (semantic 1.000, sentence-aware 0.900, fixed-size 1.000)
- **faithfulness**: semantic gana en **0** de 10 preguntas (empata 10, pierde 0) → criterio de ≥ 7: **no se cumple ❌** · p unilateral = 1.000 · orden de promedios predicho: no (semantic 0.980, sentence-aware 0.900, fixed-size 0.980)


## Sensibilidad: sin las preguntas [10] (respuestas «no encontré»)

| métrica          | comparación                  |   n |   gana |   empata |   pierde |   dif. mediana |   r rango-biserial |      p |   p (Holm) |
|:-----------------|:-----------------------------|----:|-------:|---------:|---------:|---------------:|-------------------:|-------:|-----------:|
| faithfulness     | semantic vs fixed-size       |   9 |      0 |        9 |        0 |          0     |               0    | 1      |     1      |
| faithfulness     | sentence-aware vs fixed-size |   9 |      1 |        8 |        0 |          0     |               1    | 1      |     1      |
| faithfulness     | semantic vs sentence-aware   |   9 |      0 |        8 |        1 |          0     |              -1    | 1      |     1      |
| answer_relevancy | semantic vs fixed-size       |   9 |      0 |        3 |        6 |         -0.013 |              -1    | 0.0312 |     0.2812 |
| answer_relevancy | sentence-aware vs fixed-size |   9 |      1 |        2 |        6 |         -0.006 |              -0.79 | 0.0781 |     0.625  |
| answer_relevancy | semantic vs sentence-aware   |   9 |      1 |        4 |        4 |          0     |              -0.87 | 0.125  |     0.875  |
| context_recall   | semantic vs fixed-size       |   9 |      0 |        9 |        0 |          0     |               0    | 1      |     1      |
| context_recall   | sentence-aware vs fixed-size |   9 |      0 |        9 |        0 |          0     |               0    | 1      |     1      |
| context_recall   | semantic vs sentence-aware   |   9 |      0 |        9 |        0 |          0     |               0    | 1      |     1      |


## Control negativo del juez (pregunta con chunks de otra pregunta)

|   pregunta |   chunks de la pregunta |   context_recall |   faithfulness |
|-----------:|------------------------:|-----------------:|---------------:|
|          1 |                       6 |                0 |              0 |
|          2 |                       7 |                0 |              0 |
|          3 |                       8 |                0 |              0 |


## Exploratorio: puesto del documento fuente (no previsto en el protocolo)

| estrategia     |   chunks |   MRR_estricto |   acierto1_estricto |   acierto5_estricto |   puesto_mediano_estricto |   MRR_amplio |   acierto1_amplio |
|:---------------|---------:|---------------:|--------------------:|--------------------:|--------------------------:|-------------:|------------------:|
| fixed-size     |     1198 |          0.84  |                 0.8 |                 1   |                         1 |         1    |               1   |
| sentence-aware |     1956 |          0.822 |                 0.8 |                 0.8 |                         1 |         0.95 |               0.9 |
| semantic       |     1767 |          0.867 |                 0.8 |                 1   |                         1 |         0.95 |               0.9 |


| medida       | comparación                  |   n |   gana |   empata |   pierde |   dif. mediana |   r rango-biserial |   p |   p (Holm) |
|:-------------|:-----------------------------|----:|-------:|---------:|---------:|---------------:|-------------------:|----:|-----------:|
| MRR estricto | semantic vs fixed-size       |  10 |      2 |        8 |        0 |              0 |                  1 | 0.5 |          1 |
| MRR estricto | sentence-aware vs fixed-size |  10 |      0 |        8 |        2 |              0 |                 -1 | 0.5 |          1 |
| MRR estricto | semantic vs sentence-aware   |  10 |      2 |        8 |        0 |              0 |                  1 | 0.5 |          1 |
| MRR amplio   | semantic vs fixed-size       |  10 |      0 |        9 |        1 |              0 |                 -1 | 1   |          1 |
| MRR amplio   | sentence-aware vs fixed-size |  10 |      0 |        9 |        1 |              0 |                 -1 | 1   |          1 |
| MRR amplio   | semantic vs sentence-aware   |  10 |      0 |       10 |        0 |              0 |                  0 | 1   |          1 |


|                     |   fixed-size |   sentence-aware |   semantic |
|:--------------------|-------------:|-----------------:|-----------:|
| (1, 'factual')      |            1 |                1 |          1 |
| (2, 'factual')      |            1 |                1 |          1 |
| (3, 'factual')      |            1 |                1 |          1 |
| (4, 'factual')      |            1 |                1 |          1 |
| (5, 'fecha')        |            1 |                1 |          1 |
| (6, 'fecha')        |            1 |                1 |          1 |
| (7, 'multiseccion') |            1 |                1 |          1 |
| (8, 'multiseccion') |            1 |                1 |          1 |
| (9, 'translingue')  |            5 |               10 |          3 |
| (10, 'translingue') |            5 |                8 |          3 |


## Evaluación general del sistema (30 pares, sentence-aware)

|                  | faithfulness   | answer_relevancy   | context_recall   |
|:-----------------|:---------------|:-------------------|:-----------------|
| promedio ± desv. | 0.914 ± 0.259  | 0.855 ± 0.236      | 0.933 ± 0.254    |
| mediana          | 1.000          | 0.918              | 1.000            |
| mínimo           | 0.000          | 0.000              | 0.000            |


| tipo         |   faithfulness |   answer_relevancy |   context_recall |   n |
|:-------------|---------------:|-------------------:|-----------------:|----:|
| factual      |          0.979 |              0.906 |            1     |  12 |
| fecha        |          1     |              0.959 |            1     |   6 |
| multiseccion |          1     |              0.886 |            1     |   6 |
| translingue  |          0.611 |              0.619 |            0.667 |   6 |


Respuestas «no encontré»: 2 de 30

## context_recall por tipo de pregunta

| tipo         |   fixed-size |   sentence-aware |   semantic |   n preguntas |
|:-------------|-------------:|-----------------:|-----------:|--------------:|
| factual      |            1 |              1   |          1 |             4 |
| fecha        |            1 |              1   |          1 |             2 |
| multiseccion |            1 |              1   |          1 |             2 |
| translingue  |            1 |              0.5 |          1 |             2 |


Spearman tokens de contexto vs context_recall: ρ = 0.29 (p = 0.121, orientativo)

## Datos completos (una fila por consulta)

|   id_pregunta | estrategia     |   faithfulness |   answer_relevancy |   context_recall | context_precision   |   tokens_contexto | no_encontro   | tipo         |
|--------------:|:---------------|---------------:|-------------------:|-----------------:|:--------------------|------------------:|:--------------|:-------------|
|             1 | fixed-size     |            0.8 |              0.938 |                1 |                     |              1315 | False         | factual      |
|             1 | semantic       |            0.8 |              0.938 |                1 |                     |              1153 | False         | factual      |
|             1 | sentence-aware |            1   |              0.938 |                1 |                     |               804 | False         | factual      |
|             2 | fixed-size     |            1   |              0.92  |                1 |                     |              1312 | False         | factual      |
|             2 | semantic       |            1   |              0.917 |                1 |                     |              1044 | False         | factual      |
|             2 | sentence-aware |            1   |              0.917 |                1 |                     |               989 | False         | factual      |
|             3 | fixed-size     |            1   |              0.92  |                1 |                     |              1192 | False         | factual      |
|             3 | semantic       |            1   |              0.907 |                1 |                     |              1069 | False         | factual      |
|             3 | sentence-aware |            1   |              0.913 |                1 |                     |              1128 | False         | factual      |
|             4 | fixed-size     |            1   |              0.942 |                1 |                     |              1235 | False         | factual      |
|             4 | semantic       |            1   |              0.942 |                1 |                     |              1042 | False         | factual      |
|             4 | sentence-aware |            1   |              0.953 |                1 |                     |               992 | False         | factual      |
|             5 | fixed-size     |            1   |              0.999 |                1 |                     |              1192 | False         | fecha        |
|             5 | semantic       |            1   |              0.942 |                1 |                     |              1097 | False         | fecha        |
|             5 | sentence-aware |            1   |              0.942 |                1 |                     |              1091 | False         | fecha        |
|             6 | fixed-size     |            1   |              0.985 |                1 |                     |              1130 | False         | fecha        |
|             6 | semantic       |            1   |              0.931 |                1 |                     |               996 | False         | fecha        |
|             6 | sentence-aware |            1   |              0.936 |                1 |                     |              1018 | False         | fecha        |
|             7 | fixed-size     |            1   |              0.915 |                1 |                     |              1301 | False         | multiseccion |
|             7 | semantic       |            1   |              0.915 |                1 |                     |              1232 | False         | multiseccion |
|             7 | sentence-aware |            1   |              0.915 |                1 |                     |               889 | False         | multiseccion |
|             8 | fixed-size     |            1   |              0.905 |                1 |                     |              1306 | False         | multiseccion |
|             8 | semantic       |            1   |              0.863 |                1 |                     |              1017 | False         | multiseccion |
|             8 | sentence-aware |            1   |              0.863 |                1 |                     |              1053 | False         | multiseccion |
|             9 | fixed-size     |            1   |              0.992 |                1 |                     |              1217 | False         | translingue  |
|             9 | semantic       |            1   |              0.881 |                1 |                     |               897 | False         | translingue  |
|             9 | sentence-aware |            1   |              0.919 |                1 |                     |              1073 | False         | translingue  |
|            10 | fixed-size     |            1   |              0.865 |                1 |                     |              1314 | False         | translingue  |
|            10 | semantic       |            1   |              0.865 |                1 |                     |              1186 | False         | translingue  |
|            10 | sentence-aware |            0   |              0     |                0 |                     |               806 | True          | translingue  |

