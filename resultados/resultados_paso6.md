# Resultados de las consultas de prueba (Paso 6)

## A1 · Fotos con la etiqueta 'templo'

```sql
SELECT d.titulo AS documento, i.codigo AS idioma, im.licencia, im.autor
    FROM imagenes im
    JOIN imagen_etiqueta ie USING (id_img)
    JOIN etiquetas e        USING (id_etiqueta)
    JOIN documentos d       USING (id_doc)
    JOIN idiomas i          USING (id_idioma)
    WHERE e.nombre = 'templo' AND d.activo
    ORDER BY d.titulo
    LIMIT 15
```

| documento                                                   | idioma   | licencia     | autor                  |
|:------------------------------------------------------------|:---------|:-------------|:-----------------------|
| Aguadas                                                     | es       | CC BY-SA 4.0 | XalD                   |
| Armenia (Quindío)                                           | es       | CC0          | Jorgecuyabro           |
| Caldas                                                      | es       | CC BY-SA 4.0 | J Sebastian Escobar    |
| Catedral basílica de Nuestra Señora del Rosario (Manizales) | es       | CC BY-SA 4.0 | Sebastián Gonzalez     |
| Catedral basílica de Nuestra Señora del Rosario (Manizales) | es       | CC BY-SA 3.0 | Claudia milena usma    |
| Catedral basílica de Nuestra Señora del Rosario (Manizales) | es       | CC BY-SA 3.0 | Seinduk                |
| Catedral basílica de Nuestra Señora del Rosario (Manizales) | es       | CC BY-SA 3.0 | Camilo Ramírez Castaño |
| Catedral basílica de Nuestra Señora del Rosario (Manizales) | es       | CC BY-SA 3.0 | Seinduk                |
| Catedral basílica de Nuestra Señora del Rosario (Manizales) | es       | CC BY-SA 3.0 | Linamoc                |
| Catedral basílica de Nuestra Señora del Rosario (Manizales) | es       | CC BY-SA 3.0 | Cristian Aristizabal   |

*15 filas · 88 ms*

## A2 · RF-01 Visitas disponibles (15 días, < $100.000)

```sql
SELECT r.nombre AS ruta, d.fecha_hora::date AS fecha, to_char(d.fecha_hora, 'HH24:MI') AS hora,
           d.precio, d.cupos_disponibles
    FROM v_disponibilidad_visitas d JOIN rutas r USING (id_ruta)
    WHERE d.fecha_hora BETWEEN now() AND now() + INTERVAL '15 days'
      AND d.precio < 100000 AND d.cupos_disponibles > 0
    ORDER BY d.fecha_hora
```

| ruta                     | fecha      | hora   |   precio |   cupos_disponibles |
|:-------------------------|:-----------|:-------|---------:|--------------------:|
| Pereira patrimonial      | 2026-12-07 | 14:00  |    40000 |                   4 |
| Naturaleza de Manizales  | 2026-12-08 | 08:00  |    75000 |                   6 |
| Salento y Cocora         | 2026-12-08 | 09:00  |    85000 |                   1 |
| Manizales clásica        | 2026-12-09 | 09:00  |    55000 |                   3 |
| Oro Quimbaya             | 2026-12-10 | 08:00  |    30000 |                   2 |
| Filandia y sus miradores | 2026-12-10 | 09:00  |    50000 |                   4 |
| Naturaleza de Manizales  | 2026-12-11 | 08:00  |    75000 |                  11 |
| Oro Quimbaya             | 2026-12-12 | 09:00  |    30000 |                   6 |
| Naturaleza de Manizales  | 2026-12-14 | 09:00  |    75000 |                  10 |
| Café de origen en Caldas | 2026-12-14 | 14:00  |    95000 |                   4 |

*18 filas · 85 ms*

## A3 · RF-05 Agenda del guía con más visitas próximas

```sql
WITH guia AS (
        SELECT id_guia FROM visitas_programadas
        WHERE fecha_hora > now() AND estado = 'programada'
        GROUP BY id_guia ORDER BY count(*) DESC, id_guia LIMIT 1)
    SELECT g.nombre AS guia, r.nombre AS ruta, v.fecha_hora::date AS fecha,
           COALESCE(SUM(re.num_personas) FILTER (WHERE re.estado = 'confirmada'), 0) AS confirmados,
           v.cupo_maximo
    FROM visitas_programadas v
    JOIN guia USING (id_guia)
    JOIN guias g USING (id_guia)
    JOIN rutas r USING (id_ruta)
    LEFT JOIN reservas re USING (id_visita)
    WHERE v.fecha_hora > now() AND v.estado = 'programada'
    GROUP BY g.nombre, r.nombre, v.fecha_hora, v.cupo_maximo
    ORDER BY v.fecha_hora
```

| guia                   | ruta                               | fecha      |   confirmados |   cupo_maximo |
|:-----------------------|:-----------------------------------|:-----------|--------------:|--------------:|
| Paola Leidy Valderrama | Salento y Cocora                   | 2026-12-08 |             7 |             8 |
| Paola Leidy Valderrama | Filandia y sus miradores           | 2026-12-10 |             4 |             8 |
| Paola Leidy Valderrama | Café de origen en Caldas           | 2026-12-15 |             9 |            12 |
| Paola Leidy Valderrama | Ruta del bahareque                 | 2026-12-16 |             6 |            12 |
| Paola Leidy Valderrama | Café de origen en Caldas           | 2027-01-04 |            15 |            15 |
| Paola Leidy Valderrama | Pueblos lentos del sur del Quindío | 2027-01-07 |             5 |             8 |
| Paola Leidy Valderrama | Pereira patrimonial                | 2027-01-18 |             8 |            20 |
| Paola Leidy Valderrama | Pereira patrimonial                | 2027-01-19 |             7 |             8 |
| Paola Leidy Valderrama | Cultura cafetera del Quindío       | 2027-01-22 |             8 |            12 |
| Paola Leidy Valderrama | Filandia y sus miradores           | 2027-01-23 |            10 |            10 |

*12 filas · 29 ms*

## A4 · RF-06 Ocupación, ingresos y calificación por ruta

```sql
WITH ocupacion AS (
        SELECT v.id_ruta, v.cupo_maximo,
               COALESCE(SUM(r.num_personas) FILTER (WHERE r.estado = 'asistida'), 0) AS asistentes
        FROM visitas_programadas v LEFT JOIN reservas r USING (id_visita)
        WHERE v.estado = 'realizada'
        GROUP BY v.id_ruta, v.id_visita, v.cupo_maximo),
    dinero AS (
        SELECT v.id_ruta, SUM(CASE p.tipo WHEN 'pago' THEN p.monto ELSE -p.monto END) AS ingresos
        FROM pagos p JOIN reservas r USING (id_reserva) JOIN visitas_programadas v USING (id_visita)
        WHERE v.estado = 'realizada' GROUP BY v.id_ruta),
    notas AS (
        SELECT v.id_ruta, ROUND(AVG(s.calificacion), 2) AS nota
        FROM resenas s JOIN reservas r USING (id_reserva) JOIN visitas_programadas v USING (id_visita)
        GROUP BY v.id_ruta)
    SELECT ru.nombre AS ruta,
           ROUND(100.0 * SUM(o.asistentes) / SUM(o.cupo_maximo), 1) AS ocupacion_pct,
           d.ingresos::bigint AS ingresos_netos_cop, n.nota AS calificacion
    FROM ocupacion o JOIN rutas ru USING (id_ruta) JOIN dinero d USING (id_ruta)
    LEFT JOIN notas n USING (id_ruta)
    GROUP BY ru.nombre, d.ingresos, n.nota
    ORDER BY ocupacion_pct DESC
```

| ruta                               |   ocupacion_% |   ingresos_netos_cop |   calificacion |
|:-----------------------------------|--------------:|---------------------:|---------------:|
| Ruta del bahareque                 |          68.6 |             18120000 |           4.42 |
| Termales y montaña de Risaralda    |          67.1 |             20670000 |           4.06 |
| Oro Quimbaya                       |          65.8 |              4380000 |           4.36 |
| Pueblos lentos del sur del Quindío |          64.4 |             14160000 |           4.07 |
| Pereira patrimonial                |          63.8 |              4800000 |           4.41 |
| Naturaleza de Manizales            |          62.4 |              9825000 |           4.23 |
| Filandia y sus miradores           |          61.8 |              6150000 |           4.41 |
| Cultura cafetera del Quindío       |          61.5 |             14560000 |           4.25 |
| Palma de cera: Samaria             |          57.6 |             11970000 |           4.26 |
| Café de origen en Caldas           |          57.6 |              9310000 |           3.85 |

*12 filas · 71 ms*

## A5 · Documentos activos por departamento e idioma

```sql
SELECT m.departamento, i.codigo AS idioma, count(*) AS documentos
    FROM documentos d
    JOIN idiomas i USING (id_idioma)
    LEFT JOIN sitios_patrimoniales s ON s.id_sitio = d.id_sitio
    LEFT JOIN eventos_culturales e   ON e.id_evento = d.id_evento
    JOIN municipios m ON m.id_municipio = COALESCE(d.id_municipio, s.id_municipio, e.id_municipio)
    WHERE d.activo
    GROUP BY m.departamento, i.codigo
    ORDER BY m.departamento, i.codigo
```

| departamento   | idioma   |   documentos |
|:---------------|:---------|-------------:|
| Caldas         | en       |           12 |
| Caldas         | es       |           34 |
| Quindío        | en       |           19 |
| Quindío        | es       |           24 |
| Risaralda      | en       |            5 |
| Risaralda      | es       |            7 |

*6 filas · 37 ms*

B1 · Visita 12: cupos antes = 3 → después = 1. Reserva 1241 creada con pago pago de $110,000 (= 2 × $55,000).

     Tras el ROLLBACK la visita vuelve a tener 3 cupos ✅ (la prueba no dejó rastro)

B2 · Pedir 4 cupos donde quedan 3 → RECHAZADA ✅: Cupo insuficiente: quedan 3 cupos en la visita 12

     Reservas antes = 1237, después = 1237 (no se creó nada)

B3 · Cancelación válida: estado = 'cancelada', movimientos: pago $55000 + reembolso $55000 ✅

B3 · Cancelar la reserva 851 (visita 07/12 10:00) → RECHAZADA ✅: Solo se puede cancelar hasta 24 h antes de la visita

B4 · 17:37:44.811 · Conexión A: reservó (llamada iniciada 17:37:44.774)

B4 · 17:37:47.830 · Conexión A: COMMIT

B4 · 17:37:47.851 · Conexión B: RECHAZADA tras esperar 2.1 s: Cupo insuficiente: quedan 0 cupos en la visita 302

     Reservas en la visita de 1 cupo: 1 → SIN sobreventa ✅

     Datos de la prueba eliminados.

B5 · Reseñar la reserva 758 (confirmada, no asistida) → RECHAZADA ✅: Solo se puede reseñar una reserva asistida (reserva 758)

## C1 · Texto→texto (fixed-size): «pueblos con casas antiguas de colores y balcones de madera»

```sql
SELECT d.titulo, round((1 - (t.vector_embedding <=> %s::vector))::numeric, 3) AS similitud,
               left(t.chunk_texto, 140) || '…' AS fragmento
        FROM embeddings_texto t JOIN documentos d USING (id_doc)
        WHERE t.estrategia_chunking = %s AND d.activo
        ORDER BY t.vector_embedding <=> %s::vector
        LIMIT 3
```

| documento         |   similitud | fragmento                                                                                                                                     |
|:------------------|------------:|:----------------------------------------------------------------------------------------------------------------------------------------------|
| Salamina (Caldas) |       0.845 | Salamina (Caldas): hacen que Salamina se llame, ciudad madre de los pueblos, ya que fue un punto clave por el cual se desarrolló con efectiv… |
| Salamina (Caldas) |       0.843 | Salamina (Caldas): que pretenden dale sombra a las desniveladas calles, moldea un ambiente único, que solamente se vive y se respira en Sala… |
| Salento (Quindío) |       0.84  | Salento (Quindío): s: medio, frío y páramo. En general se destacan tres paisajes: paisaje de montaña, paisaje de piedemonte y paisaje de val… |

*3 filas · 252 ms*

## C1 · Texto→texto (sentence-aware): «pueblos con casas antiguas de colores y balcones de madera»

```sql
SELECT d.titulo, round((1 - (t.vector_embedding <=> %s::vector))::numeric, 3) AS similitud,
               left(t.chunk_texto, 140) || '…' AS fragmento
        FROM embeddings_texto t JOIN documentos d USING (id_doc)
        WHERE t.estrategia_chunking = %s AND d.activo
        ORDER BY t.vector_embedding <=> %s::vector
        LIMIT 3
```

| documento         |   similitud | fragmento                                                                                                                                     |
|:------------------|------------:|:----------------------------------------------------------------------------------------------------------------------------------------------|
| Salamina (Caldas) |       0.856 | Salamina (Caldas): Un precioso conjunto de casas de bahareque, cubiertas con tejas de barro, con aleros que pretenden dale sombra a las desn… |
| Salamina (Caldas) |       0.844 | Salamina (Caldas): Tuvo tanta influencia que era la capital de uno de los cantones de la provincia de Antioquia a mediados del siglo XIX Sal… |
| Aguadas           |       0.842 | Aguadas: Limita por el norte con Abejorral, por el oriente con Sonsón, por el suroriente con Salamina por el sur con Pácora, por el occident… |

*3 filas · 308 ms*

## C1 · Texto→texto (semantic): «pueblos con casas antiguas de colores y balcones de madera»

```sql
SELECT d.titulo, round((1 - (t.vector_embedding <=> %s::vector))::numeric, 3) AS similitud,
               left(t.chunk_texto, 140) || '…' AS fragmento
        FROM embeddings_texto t JOIN documentos d USING (id_doc)
        WHERE t.estrategia_chunking = %s AND d.activo
        ORDER BY t.vector_embedding <=> %s::vector
        LIMIT 3
```

| documento         |   similitud | fragmento                                                                                                                                     |
|:------------------|------------:|:----------------------------------------------------------------------------------------------------------------------------------------------|
| Salamina (Caldas) |       0.858 | Salamina (Caldas): Atractivos turísticos. La impronta de la arquitectura y cultura paisa ha detenido el tiempo en Salamina, de ahí su atract… |
| Salamina (Caldas) |       0.852 | Salamina (Caldas): De Salamina salieron los fundadores de municipios como: Filadelfia, Neira, Santa Rosa de Cabal, Manizales, Aránzazu, Pens… |
| Aguadas           |       0.842 | Aguadas: Cuenta con un clima templado gracias a la variedad de pisos térmicos que van del cálido al páramo. Hace parte de la Red de pueblos … |

*3 filas · 275 ms*

## C2 · Texto→imagen: «interior de una iglesia con arcos y vitrales»

```sql
SELECT im.id_img, im.ruta_archivo, d.titulo,
           round((1 - (e.vector_embedding <=> %s::vector))::numeric, 3) AS similitud
    FROM embeddings_imagen e JOIN imagenes im USING (id_img) JOIN documentos d USING (id_doc)
    WHERE d.activo
    ORDER BY e.vector_embedding <=> %s::vector
    LIMIT 4
```

|   id_img | url                                                                                                                                                                                                                                                                                          | documento                                                   |   similitud |
|---------:|:---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|:------------------------------------------------------------|------------:|
|      204 | https://thumb.wikimedia.org/wikipedia/commons/thumb/3/31/Catedral_de_Pereira_-_Nave_central_1.jpg/960px-Catedral_de_Pereira_-_Nave_central_1.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail                                                               | Catedral de Nuestra Señora de la Pobreza (Pereira)          |       0.32  |
|      130 | https://thumb.wikimedia.org/wikipedia/commons/thumb/5/58/Altar_de_ola_catedral_de_Manizales.JPG/960px-Altar_de_ola_catedral_de_Manizales.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail                                                                   | Catedral basílica de Nuestra Señora del Rosario (Manizales) |       0.312 |
|      135 | https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a4/Catedral_Bas%C3%ADlica_Nuestra_Se%C3%B1ora_del_Rosario_de_Manizales.JPG/960px-Catedral_Bas%C3%ADlica_Nuestra_Se%C3%B1ora_del_Rosario_de_Manizales.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail | Catedral basílica de Nuestra Señora del Rosario (Manizales) |       0.308 |
|       15 | https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b6/Basilica_inmaculda_concepcion.JPG/960px-Basilica_inmaculda_concepcion.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail                                                                             | Salamina (Caldas)                                           |       0.308 |

*4 filas · 23 ms*

## C3 · Imagen→imagen (referencia: imagen 204)

```sql
SELECT im.ruta_archivo, d.titulo,
           round((1 - (e.vector_embedding <=> r.vector_embedding))::numeric, 3) AS similitud
    FROM embeddings_imagen e
    JOIN imagenes im USING (id_img) JOIN documentos d USING (id_doc),
         (SELECT vector_embedding FROM embeddings_imagen WHERE id_img = %s) r
    WHERE e.id_img <> %s AND d.activo
    ORDER BY e.vector_embedding <=> r.vector_embedding
    LIMIT 4
```

| url                                                                                                                                                                                                                        | documento                                                   |   similitud |
|:---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|:------------------------------------------------------------|------------:|
| https://thumb.wikimedia.org/wikipedia/commons/thumb/1/1e/Catedral_de_Pereira-interior.JPG/960px-Catedral_de_Pereira-interior.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail             | Pereira                                                     |       0.854 |
| https://thumb.wikimedia.org/wikipedia/commons/thumb/5/58/Altar_de_ola_catedral_de_Manizales.JPG/960px-Altar_de_ola_catedral_de_Manizales.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail | Catedral basílica de Nuestra Señora del Rosario (Manizales) |       0.816 |
| https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b6/Basilica_inmaculda_concepcion.JPG/960px-Basilica_inmaculda_concepcion.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail           | Salamina (Caldas)                                           |       0.811 |
| https://thumb.wikimedia.org/wikipedia/commons/thumb/0/0a/ARTE_Y_RELIGI%C3%93N.JPG/960px-ARTE_Y_RELIGI%C3%93N.JPG?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail                             | Catedral basílica de Nuestra Señora del Rosario (Manizales) |       0.769 |

*4 filas · 25 ms*

C3 · (imagen→texto no aplica: los chunks están en el espacio de e5 (384) y las imágenes en el de CLIP (512); el enunciado pide texto→imagen **o** imagen→texto, y se implementa texto→imagen.)

## D1 · Híbrida: «montañas cubiertas de niebla» + etiqueta 'paisaje' + inglés + antes de 2010

```sql
SELECT im.ruta_archivo, d.titulo, d.fecha_publicacion,
               round((1 - (e.vector_embedding <=> %s::vector))::numeric, 3) AS similitud
        FROM embeddings_imagen e
        JOIN imagenes im        USING (id_img)
        JOIN documentos d       USING (id_doc)
        JOIN idiomas i          USING (id_idioma)
        JOIN imagen_etiqueta ie ON ie.id_img = im.id_img
        JOIN etiquetas et       USING (id_etiqueta)
        WHERE et.nombre = 'paisaje' AND i.codigo = 'en'
          AND d.fecha_publicacion < DATE '2010-01-01' AND d.activo
        ORDER BY e.vector_embedding <=> %s::vector
        LIMIT 4
```

| url                                                                                                                                                                                                                                                  | documento                         | fecha_publicacion   |   similitud |
|:-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|:----------------------------------|:--------------------|------------:|
| https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7b/Ella_Gap_%28Valley%29%2C_mountains_of_Sri_Lanka.jpg/960px-Ella_Gap_%28Valley%29%2C_mountains_of_Sri_Lanka.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail | Cloud forest                      | 2002-06-22          |       0.293 |
| https://thumb.wikimedia.org/wikipedia/commons/thumb/0/0a/Nevado_del_Ruiz_from_the_air.jpg/960px-Nevado_del_Ruiz_from_the_air.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail                                       | Nevado del Ruiz                   | 2003-08-10          |       0.271 |
| https://thumb.wikimedia.org/wikipedia/commons/thumb/5/56/Nevado_del_Ruiz_-_Tolima_-_P%C3%A1ramo.jpg/960px-Nevado_del_Ruiz_-_Tolima_-_P%C3%A1ramo.jpg?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail                   | Los Nevados National Natural Park | 2007-06-28          |       0.262 |
| https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a8/Nevado_del_Ruiz_by_Edgar.png/960px-Nevado_del_Ruiz_by_Edgar.png?utm_source=commons.wikimedia.org&utm_campaign=imageinfo&utm_content=thumbnail                                               | Nevado del Ruiz                   | 2003-08-10          |       0.26  |

*4 filas · 23 ms*

## D2 · RF-10 Híbrida: «quiero caminar entre palmas de cera y ver naturaleza» + visitable en 30 días + < $100.000

```sql
WITH visitable AS (              -- próxima visita con cupo de cada sitio
            SELECT DISTINCT ON (rs.id_sitio) rs.id_sitio, s.id_municipio, ru.nombre AS ruta,
                   dv.fecha_hora, dv.precio, dv.cupos_disponibles
            FROM v_disponibilidad_visitas dv
            JOIN rutas ru               USING (id_ruta)
            JOIN ruta_sitio rs          USING (id_ruta)
            JOIN sitios_patrimoniales s USING (id_sitio)
            WHERE dv.fecha_hora BETWEEN now() AND now() + INTERVAL '30 days'
              AND dv.cupos_disponibles > 0 AND dv.precio < 100000
            ORDER BY rs.id_sitio, dv.fecha_hora)
        SELECT d.titulo AS documento, v.ruta, v.fecha_hora::date AS proxima_fecha, v.precio,
               v.cupos_disponibles,
               round((1 - (t.vector_embedding <=> %s::vector))::numeric, 3) AS similitud,
               left(t.chunk_texto, 110) || '…' AS fragmento
        FROM embeddings_texto t
        JOIN documentos d USING (id_doc)
        JOIN visitable v ON v.id_sitio = d.id_sitio          -- documentos sobre un sitio visitable
        WHERE t.estrategia_chunking = 'sentence-aware' AND d.activo
        ORDER BY t.vector_embedding <=> %s::vector
        LIMIT 5
```

| documento             | ruta             | proxima_fecha   |   precio |   cupos |   similitud | fragmento                                                                                                       |
|:----------------------|:-----------------|:----------------|---------:|--------:|------------:|:----------------------------------------------------------------------------------------------------------------|
| Ceroxylon quindiuense | Salento y Cocora | 2026-12-08      |    85000 |       1 |       0.849 | Ceroxylon quindiuense: La palma de cera del Quindío (Ceroxylon quindiuense) es una palma nativa de los bosques… |
| Ceroxylon quindiuense | Salento y Cocora | 2026-12-08      |    85000 |       1 |       0.848 | Ceroxylon quindiuense: Usos y riesgos de extinción. La palma está en riesgo de extinción por varias acciones: … |
| Ceroxylon quindiuense | Salento y Cocora | 2026-12-08      |    85000 |       1 |       0.845 | Ceroxylon quindiuense: Fue adoptada oficialmente como árbol nacional mediante la Ley 61 del 16 de septiembre d… |
| Ceroxylon quindiuense | Salento y Cocora | 2026-12-08      |    85000 |       1 |       0.836 | Ceroxylon quindiuense: Es una especie protegida. Ceroxylon quindiuense tiene un crecimiento extremadamente alt… |
| Valle de Cocora       | Salento y Cocora | 2026-12-08      |    85000 |       1 |       0.836 | Valle de Cocora: El valle de Cocora es un paisaje natural localizado en la cordillera central de los Andes col… |

*5 filas · 139 ms*

## D3 · Híbrida: «observación de aves y especies en peligro» + documentos en inglés + sitios tipo parque

```sql
SELECT s.nombre AS sitio, d.titulo AS documento,
               round((1 - (t.vector_embedding <=> %s::vector))::numeric, 3) AS similitud,
               left(t.chunk_texto, 130) || '…' AS fragmento
        FROM embeddings_texto t
        JOIN documentos d           USING (id_doc)
        JOIN idiomas i              USING (id_idioma)
        JOIN sitios_patrimoniales s ON s.id_sitio = d.id_sitio
        WHERE i.codigo = 'en' AND s.tipo_sitio = 'parque'
          AND t.estrategia_chunking = 'semantic' AND d.activo
        ORDER BY t.vector_embedding <=> %s::vector
        LIMIT 4
```

| sitio                               | documento             |   similitud | fragmento                                                                                                                           |
|:------------------------------------|:----------------------|------------:|:------------------------------------------------------------------------------------------------------------------------------------|
| Parque Nacional Natural Los Nevados | Nevado del Ruiz       |       0.811 | Nevado del Ruiz: Animals living on the volcano include the mountain tapir and spectacled bear, both of which are designated as thr… |
| Valle de Cocora                     | Cocora Valley         |       0.811 | Cocora Valley: Flora. pino romeron (Retrophyllum rospigilosii) sietecueros (Andesanthus lepidotus, syn. Tibouchina lepidota). ence… |
| Valle de Cocora                     | Ceroxylon quindiuense |       0.798 | Ceroxylon quindiuense: Wax palms provide habitats for many unique life forms, including endangered species such as the yellow-eare… |
| Valle de Cocora                     | Ceroxylon quindiuense |       0.798 | Ceroxylon quindiuense: Conservation. Populations of Ceroxylon quindiuense are threatened by habitat disturbance, overharvesting an… |

*4 filas · 125 ms*

Consultas vectoriales/híbridas: máximo 308 ms · mediana 132 ms → cumple el requisito de < 1 s

## Tiempos

| consulta                                                                                                       |    ms |   filas |
|:---------------------------------------------------------------------------------------------------------------|------:|--------:|
| A1 · Fotos con la etiqueta 'templo'                                                                            |  88.5 |      15 |
| A2 · RF-01 Visitas disponibles (15 días, < $100.000)                                                           |  84.8 |      18 |
| A3 · RF-05 Agenda del guía con más visitas próximas                                                            |  28.8 |      12 |
| A4 · RF-06 Ocupación, ingresos y calificación por ruta                                                         |  71.1 |      12 |
| A5 · Documentos activos por departamento e idioma                                                              |  37.1 |       6 |
| C1 · Texto→texto (fixed-size): «pueblos con casas antiguas de colores y balcones de madera»                    | 251.7 |       3 |
| C1 · Texto→texto (sentence-aware): «pueblos con casas antiguas de colores y balcones de madera»                | 308.3 |       3 |
| C1 · Texto→texto (semantic): «pueblos con casas antiguas de colores y balcones de madera»                      | 274.6 |       3 |
| C2 · Texto→imagen: «interior de una iglesia con arcos y vitrales»                                              |  22.6 |       4 |
| C3 · Imagen→imagen (referencia: imagen 204)                                                                    |  24.9 |       4 |
| D1 · Híbrida: «montañas cubiertas de niebla» + etiqueta 'paisaje' + inglés + antes de 2010                     |  23.5 |       4 |
| D2 · RF-10 Híbrida: «quiero caminar entre palmas de cera y ver naturaleza» + visitable en 30 días + < $100.000 | 139.1 |       5 |
| D3 · Híbrida: «observación de aves y especies en peligro» + documentos en inglés + sitios tipo parque          | 124.5 |       4 |
