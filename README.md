# Práctica 2 — Analítica en Power BI: KPIs, DAX y Balanced Scorecard

**Curso:** 798 - Seminario de Sistemas 2 (Sección P)  
**Estudiante:** Jose David Mota González (`202306077`)  
**Caso:** Distribuidora Quetzal (ene 2025 – nov 2026 + presupuesto 2025–2026)

Tablero ejecutivo en Power BI Desktop conectado al data mart de Distribuidora Quetzal publicado en Unity Catalog de Databricks Free Edition (`workspace.practica2`).

---

## Estructura del repositorio

```text
README.md               # guía de carga, conexión, decisiones de modelado y capturas
sql/01_carga.sql        # creación de esquema practica2, volumen y 10 tablas Delta
sql/02_validacion.sql   # conteos de filas y sumas de control oficiales
powerbi/practica2.pbix  # tablero ejecutivo conectado al SQL Warehouse de Databricks
docs/modelo.png         # captura de la vista de modelo en estrella
docs/medidas.md         # fórmulas DAX de los 7 grupos y 3 explicaciones de contexto
docs/hallazgos.md       # tres hallazgos de negocio con cifra, página y recomendación
```

*(Los archivos CSV originales del kit `ss2-practica2-datos.zip` no se versionan en Git.)*

---

## 1. Carga de datos en Databricks Free Edition

1. Abrir el **SQL Editor** en Databricks Free Edition usando `Serverless Starter Warehouse`.
2. Ejecutar las sentencias iniciales de `sql/01_carga.sql` para crear el esquema `workspace.practica2` y el volumen `/Volumes/workspace/practica2/datos_raw`.
3. Subir los **10 archivos CSV** del kit `ss2-practica2-datos.zip` (sin modificarlos) a `/Volumes/workspace/practica2/datos_raw/`.
4. Ejecutar completo `sql/01_carga.sql`: crea las 10 tablas Delta con sus tipos exactos (`INT`, `BIGINT`, `DATE`, `BOOLEAN`, `STRING` y `DECIMAL(12,2)` para montos, sin `DOUBLE`) y comentarios por tabla.
5. Ejecutar `sql/02_validacion.sql` y confirmar que las 10 tablas reportan `OK` en conteos (`fact_ventas = 686,150`, `fact_presupuesto = 2,256`, etc.) y las dos sumas de control coinciden exactamente:
   - `SUM(venta_neta)` en `fact_ventas` = **`11,419,895.04`**
   - `SUM(presupuesto_venta)` en `fact_presupuesto` = **`12,183,875.00`**

---

## 2. Conexión desde Power BI Desktop

1. En Power BI Desktop: **Obtener datos → Azure → Azure Databricks** (compatible con workspaces Databricks Free Edition en AWS).
2. Ingresar `Server Hostname` y `HTTP Path` del `Serverless Starter Warehouse` y seleccionar catálogo `workspace`, esquema `practica2`.
3. Autenticarse con **Personal Access Token (PAT)** generado en *Settings → Developer → Access tokens* (el token se guarda únicamente en el administrador local de credenciales de Power BI Desktop y nunca se versiona en el repositorio ni aparece en capturas).
4. Elegir modo **Importación** y cargar las 10 tablas de `workspace.practica2` (más la referencia `dim_cliente_actual` filtrada a `es_actual = true` para el análisis SCD Tipo 2 por segmento actual).

### Importación vs DirectQuery
Se utiliza **Importación** porque las 686,150 filas caben cómodamente en memoria VertiPaq, habilitan todas las funciones de inteligencia de tiempo DAX con respuesta instantánea y evitan consumir la cuota diaria de cómputo serverless de Databricks Free Edition en cada clic del usuario. Con **DirectQuery**, cada interacción en los segmentadores enviaría consultas SQL al SQL Warehouse, aumentando la latencia, agotando más rápido la cuota diaria y restringiendo algunas expresiones DAX avanzadas.

---

## 3. Decisiones del modelo semántico

![Modelo en estrella](docs/modelo.png)

- **Esquema en estrella con filtro simple:** todas las relaciones van de uno a muchos (`1:*`) desde las dimensiones hacia las tablas de hechos con dirección de filtro **única** (sin relaciones bidireccionales). `metas_bsc` permanece desconectada y se consulta con `LOOKUPVALUE` por `indicador_id`.
- **Tabla de fechas:** `dim_fecha` marcada como tabla de fechas sobre `dim_fecha[fecha]`, con jerarquía `Año > Trimestre > Mes > Día` y `nombre_mes` ordenado por `mes`.
- **Granularidad de `fact_presupuesto`:** `fact_presupuesto` está a nivel de **mes, tienda y categoría** (`fecha_sk` apunta al primer día del mes). Se relaciona por filtro simple con `dim_fecha[fecha_sk]`, `dim_tienda[tienda_sk]` y `dim_categoria[categoria_sk]`, lo que permite comparar ventas contra presupuesto por tienda, categoría, mes, trimestre y año. Si un usuario filtra por **producto** o por **día**, las medidas de presupuesto detectan el filtro con `ISFILTERED(...)` y devuelven `BLANK()` para no mostrar cifras repetidas o engañosas fuera de su granularidad.
- **SCD Tipo 2 en `dim_cliente`:** la relación activa `dim_cliente[cliente_sk] -> fact_ventas[cliente_sk]` permite analizar las ventas por el **segmento que tenía el cliente al comprar**. Para ver las ventas por su **segmento actual** sin relaciones bidireccionales, se incluye la tabla auxiliar `dim_cliente_actual` (filtrada a `es_actual = true`) y la medida `[Ventas por Segmento Actual]` propaga `cliente_id` mediante `CALCULATE` + `TREATAS` hacia todas las versiones históricas de `dim_cliente`.
- **Trampas de datos controladas:**
  - *Quetzal Santa Elena* abrió el `2025-07-01`: la medida `[Variación % vs Año Anterior]` valida `fecha_apertura` contra el inicio del periodo comparable y devuelve `BLANK()` cuando no hay año anterior completo (mientras los totales consolidados sí incluyen todas las tiendas).
  - *Devoluciones negativas:* `fact_ventas[venta_neta]` ya descuenta devoluciones; `[Tickets]` excluye `es_devolucion = TRUE()` y `[Tasa de Devoluciones]` divide el monto devuelto en positivo entre las ventas netas sin devoluciones.
- **Orden y limpieza:** todas las llaves `_sk` y columnas numéricas base de hechos están ocultas; se crearon las jerarquías de **Fecha**, **Tienda** (`Región > Departamento > Tienda`) y **Producto** (`Categoría > Subcategoría > Producto`); y todas las medidas viven en la tabla `_Medidas` organizadas en 7 carpetas con descripción.

---

## 4. Capturas del tablero

*(Agregar aquí las capturas finales exportadas desde Power BI Desktop sin exponer tokens ni credenciales.)*

1. **Resumen ejecutivo:** `docs/captura_01_resumen.png`
2. **Balanced Scorecard:** `docs/captura_02_bsc.png`
3. **Tiendas y categorías (+ Detalle de tienda):** `docs/captura_03_tiendas.png`
4. **Cierre del año 2026:** `docs/captura_04_cierre.png`
