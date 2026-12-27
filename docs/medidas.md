# Catálogo de Medidas DAX — Distribuidora Quetzal

Todas las medidas del tablero son explícitas, se alojan en la tabla `_Medidas` organizadas en carpetas y llevan su descripción en propiedades. Las columnas numéricas crudas y las llaves técnicas de las tablas de hechos están ocultas en la vista de informe.

---

## 1. Medidas Base (Carpeta `01. Base`)

```dax
Ventas Netas =
SUM(fact_ventas[venta_neta])
```
*Descripción:* Suma de `venta_neta` en quetzales; las devoluciones vienen con signo negativo y ya quedan descontadas.

```dax
Unidades =
SUM(fact_ventas[cantidad])
```
*Descripción:* Unidades netas vendidas (devoluciones restadas por signo negativo).

```dax
Costo =
SUM(fact_ventas[costo])
```
*Descripción:* Costo total de la mercadería vendida en quetzales.

```dax
Margen Bruto =
[Ventas Netas] - [Costo]
```
*Descripción:* Utilidad bruta en quetzales (`Ventas Netas - Costo`).

```dax
Margen % =
DIVIDE([Margen Bruto], [Ventas Netas])
```
*Descripción:* Porcentaje de margen bruto sobre ventas netas.

```dax
Tickets =
CALCULATE(
    DISTINCTCOUNT(fact_ventas[ticket_id]),
    fact_ventas[es_devolucion] = FALSE()
)
```
*Descripción:* Cantidad de tickets distintos de venta, excluyendo líneas de devolución.

```dax
Ticket Promedio =
DIVIDE([Ventas Netas], [Tickets])
```
*Descripción:* Venta neta promedio por ticket en quetzales.

```dax
Descuento sobre Venta Bruta =
DIVIDE(
    SUM(fact_ventas[descuento]),
    SUM(fact_ventas[venta_bruta])
)
```
*Descripción:* Proporción del descuento otorgado respecto a la venta bruta.

```dax
Tasa de Devoluciones =
VAR _devuelto =
    ABS(
        CALCULATE(
            SUM(fact_ventas[venta_neta]),
            fact_ventas[es_devolucion] = TRUE()
        )
    )
VAR _ventas_sin_dev =
    CALCULATE(
        SUM(fact_ventas[venta_neta]),
        fact_ventas[es_devolucion] = FALSE()
    )
RETURN
    DIVIDE(_devuelto, _ventas_sin_dev)
```
*Descripción:* Monto neto devuelto (en positivo) dividido entre las ventas netas de líneas que no son devolución.

```dax
Clientes Activos =
CALCULATE(
    DISTINCTCOUNT(dim_cliente[cliente_id]),
    fact_ventas[es_devolucion] = FALSE(),
    fact_ventas[cliente_sk] <> 0
)
```
*Descripción:* Clientes identificados distintos (`cliente_id`) con al menos una compra, excluyendo Consumidor final (`cliente_sk = 0`).

```dax
Ventas a Clientes Identificados % =
VAR _ventas_ident =
    CALCULATE(
        [Ventas Netas],
        fact_ventas[cliente_sk] <> 0
    )
RETURN
    DIVIDE(_ventas_ident, [Ventas Netas])
```
*Descripción:* Participación de las ventas netas realizadas a clientes identificados sobre el total de ventas netas.

---

## 2. Inteligencia de Tiempo (Carpeta `02. Inteligencia de Tiempo`)

```dax
Fecha Corte Ventas =
VAR _max_sk = CALCULATE(MAX(fact_ventas[fecha_sk]), REMOVEFILTERS())
RETURN
    LOOKUPVALUE(dim_fecha[fecha], dim_fecha[fecha_sk], _max_sk)
```
*Descripción:* Última fecha con transacciones reales registradas en `fact_ventas` (`2026-11-30`), obtenida sin relaciones bidireccionales para evitar comparar diciembre sin ventas contra periodos completos.

```dax
Ventas MTD =
TOTALMTD([Ventas Netas], dim_fecha[fecha])
```
*Descripción:* Ventas netas acumuladas del mes a la fecha.

```dax
Ventas QTD =
TOTALQTD([Ventas Netas], dim_fecha[fecha])
```
*Descripción:* Ventas netas acumuladas del trimestre a la fecha.

```dax
Ventas YTD =
TOTALYTD([Ventas Netas], dim_fecha[fecha])
```
*Descripción:* Ventas netas acumuladas del año a la fecha.

```dax
Ventas Año Anterior =
VAR _corte = [Fecha Corte Ventas]
VAR _fechas_con_datos =
    FILTER(
        VALUES(dim_fecha[fecha]),
        dim_fecha[fecha] <= _corte
    )
RETURN
    CALCULATE(
        [Ventas Netas],
        SAMEPERIODLASTYEAR(_fechas_con_datos)
    )
```
*Descripción:* Ventas netas del mismo periodo del año anterior limitadas a los días que ya tienen ventas reales en el periodo actual.

```dax
Ventas Año Anterior YTD =
VAR _corte = [Fecha Corte Ventas]
VAR _max_fecha = MIN(MAX(dim_fecha[fecha]), _corte)
RETURN
    CALCULATE(
        [Ventas Netas],
        DATESYTD(
            SAMEPERIODLASTYEAR(
                FILTER(
                    ALL(dim_fecha[fecha]),
                    dim_fecha[fecha] <= _max_fecha
                )
            )
        )
    )
```
*Descripción:* Ventas acumuladas del año anterior hasta la misma fecha equivalente del año actual (ene–nov al ver 2026 completo).

```dax
Variación % vs Año Anterior =
VAR _actual = [Ventas Netas]
VAR _ant = [Ventas Año Anterior]
VAR _inicio_periodo_ant = EDATE(MIN(dim_fecha[fecha]), -12)
VAR _una_tienda = HASONEVALUE(dim_tienda[tienda_sk])
VAR _apertura = SELECTEDVALUE(dim_tienda[fecha_apertura])
VAR _sin_base_tienda = _una_tienda && _apertura > _inicio_periodo_ant
RETURN
    IF(
        _sin_base_tienda || ISBLANK(_ant) || _ant <= 0,
        BLANK(),
        DIVIDE(_actual - _ant, _ant)
    )
```
*Descripción:* Variación porcentual de ventas contra el año anterior. Devuelve `BLANK()` si no hay base o si la tienda filtrada (como Quetzal Santa Elena, abierta el 2025-07-01) abrió después del inicio del periodo comparable.

```dax
Variación % vs Mes Anterior =
VAR _actual = [Ventas Netas]
VAR _mes_ant =
    CALCULATE(
        [Ventas Netas],
        DATEADD(dim_fecha[fecha], -1, MONTH)
    )
RETURN
    IF(
        ISBLANK(_mes_ant) || _mes_ant <= 0,
        BLANK(),
        DIVIDE(_actual - _mes_ant, _mes_ant)
    )
```
*Descripción:* Variación porcentual de ventas respecto al mes calendario inmediatamente anterior.

```dax
Ventas Promedio Móvil 3M =
VAR _corte = [Fecha Corte Ventas]
VAR _max_fecha = MIN(MAX(dim_fecha[fecha]), _corte)
RETURN
    AVERAGEX(
        DATESINPERIOD(dim_fecha[fecha], _max_fecha, -3, MONTH),
        [Ventas Netas]
    )
```
*Descripción:* Promedio móvil de ventas de los últimos 3 meses calendario con datos.

---

## 3. Presupuesto (Carpeta `03. Presupuesto`)

```dax
Presupuesto =
IF(
    ISFILTERED(dim_producto[nombre_producto])
        || ISFILTERED(dim_producto[subcategoria])
        || ISFILTERED(dim_producto[marca])
        || ISFILTERED(dim_fecha[fecha]),
    BLANK(),
    SUM(fact_presupuesto[presupuesto_venta])
)
```
*Descripción:* Presupuesto de venta en quetzales a granularidad de mes, tienda y categoría. Devuelve `BLANK()` si el usuario filtra por producto o por día.

```dax
Presupuesto Comparable =
VAR _corte = [Fecha Corte Ventas]
RETURN
    IF(
        ISFILTERED(dim_producto[nombre_producto])
            || ISFILTERED(dim_producto[subcategoria])
            || ISFILTERED(dim_producto[marca])
            || ISFILTERED(dim_fecha[fecha]),
        BLANK(),
        CALCULATE(
            SUM(fact_presupuesto[presupuesto_venta]),
            KEEPFILTERS(dim_fecha[fecha] <= _corte)
        )
    )
```
*Descripción:* Presupuesto de venta acotado con `KEEPFILTERS` a los meses que ya tienen ventas reales (ene–nov en 2026 = `Q 5,741,375.00`) para comparaciones justas de cumplimiento.

```dax
Presupuesto YTD =
VAR _corte = [Fecha Corte Ventas]
RETURN
    IF(
        ISFILTERED(dim_producto[nombre_producto])
            || ISFILTERED(dim_fecha[fecha]),
        BLANK(),
        CALCULATE(
            TOTALYTD(SUM(fact_presupuesto[presupuesto_venta]), dim_fecha[fecha]),
            KEEPFILTERS(dim_fecha[fecha] <= _corte)
        )
    )
```
*Descripción:* Presupuesto acumulado del año hasta el último mes con ventas reales.

```dax
Desviación Presupuesto =
VAR _pres = [Presupuesto Comparable]
RETURN
    IF(ISBLANK(_pres), BLANK(), [Ventas Netas] - _pres)
```
*Descripción:* Diferencia en quetzales entre ventas netas y presupuesto comparable.

```dax
Cumplimiento Presupuesto % =
DIVIDE([Ventas Netas], [Presupuesto Comparable])
```
*Descripción:* Porcentaje de cumplimiento de ventas netas frente al presupuesto comparable.

```dax
Presupuesto Margen =
VAR _corte = [Fecha Corte Ventas]
RETURN
    IF(
        ISFILTERED(dim_producto[nombre_producto])
            || ISFILTERED(dim_fecha[fecha]),
        BLANK(),
        CALCULATE(
            SUM(fact_presupuesto[presupuesto_margen]),
            KEEPFILTERS(dim_fecha[fecha] <= _corte)
        )
    )
```
*Descripción:* Presupuesto de margen bruto acotado a los meses con ventas reales.

```dax
Margen vs Presupuesto Margen =
VAR _pm = [Presupuesto Margen]
RETURN
    IF(ISBLANK(_pm), BLANK(), [Margen Bruto] - _pm)
```
*Descripción:* Desviación en quetzales del margen bruto real frente al presupuesto de margen.

---

## 4. Proyección de Cierre 2026 (Carpeta `04. Proyección de Cierre`)

```dax
Cumplimiento Últimos 3 Meses =
VAR _v3 =
    CALCULATE(
        [Ventas Netas],
        REMOVEFILTERS(dim_fecha),
        dim_fecha[anio] = 2026,
        dim_fecha[mes] IN { 9, 10, 11 }
    )
VAR _p3 =
    CALCULATE(
        SUM(fact_presupuesto[presupuesto_venta]),
        REMOVEFILTERS(dim_fecha),
        dim_fecha[anio] = 2026,
        dim_fecha[mes] IN { 9, 10, 11 }
    )
RETURN
    DIVIDE(_v3, _p3)
```
*Descripción:* Factor de cumplimiento observado entre septiembre y noviembre de 2026 (`98.06 %`) dentro del contexto de tienda y categoría visible.

```dax
Proyección Diciembre 2026 =
VAR _en_mes =
    ISFILTERED(dim_fecha[mes])
        || ISFILTERED(dim_fecha[nombre_mes])
        || ISFILTERED(dim_fecha[anio_mes])
VAR _mostrar =
    NOT _en_mes
        || (SELECTEDVALUE(dim_fecha[mes]) = 12
            && SELECTEDVALUE(dim_fecha[anio], 2026) = 2026)
VAR _pdic =
    CALCULATE(
        SUM(fact_presupuesto[presupuesto_venta]),
        REMOVEFILTERS(dim_fecha),
        dim_fecha[anio] = 2026,
        dim_fecha[mes] = 12
    )
RETURN
    IF(_mostrar, _pdic * [Cumplimiento Últimos 3 Meses], BLANK())
```
*Descripción:* Proyección de ventas de diciembre 2026 (`Q 692,756.41`) ajustando el presupuesto de diciembre por el cumplimiento de septiembre a noviembre; en gráficos mensuales aparece únicamente en la barra de diciembre.

```dax
Proyección Cierre 2026 =
VAR _v_ytd =
    CALCULATE(
        [Ventas Netas],
        REMOVEFILTERS(dim_fecha),
        dim_fecha[anio] = 2026,
        dim_fecha[mes] <= 11
    )
VAR _p_dic =
    CALCULATE(
        [Proyección Diciembre 2026],
        REMOVEFILTERS(dim_fecha)
    )
RETURN
    _v_ytd + _p_dic
```
*Descripción:* Proyección anual de cierre 2026 (`Q 6,405,226.98`): ventas reales ene–nov más proyección ajustada de diciembre.

```dax
Presupuesto Anual 2026 =
CALCULATE(
    [Presupuesto],
    REMOVEFILTERS(dim_fecha),
    dim_fecha[anio] = 2026
)
```
*Descripción:* Presupuesto anual completo de 2026 (ene–dic = `Q 6,447,825.00`) respetando filtros de tienda y categoría.

```dax
Ventas 2025 =
CALCULATE(
    [Ventas Netas],
    REMOVEFILTERS(dim_fecha),
    dim_fecha[anio] = 2025
)
```
*Descripción:* Ventas netas anuales cerradas de 2025 (`Q 5,707,424.47`) para comparación contra el cierre proyectado 2026.

---

## 5. Clientes SCD Tipo 2 (Carpeta `05. Clientes`)

```dax
Ventas por Segmento al Comprar =
IF(
    ISFILTERED(dim_cliente_actual[segmento_actual])
        && NOT ISFILTERED(dim_cliente[segmento]),
    CALCULATE(
        [Ventas Netas],
        TREATAS(
            VALUES(dim_cliente_actual[segmento_actual]),
            dim_cliente[segmento]
        )
    ),
    [Ventas Netas]
)
```
*Descripción:* Ventas netas según la versión SCD Tipo 2 vigente al momento de la compra (`dim_cliente[segmento]`), compatible también con comparativos directos sobre el eje `dim_cliente_actual[segmento_actual]`.

```dax
Ventas por Segmento Actual =
CALCULATE(
    [Ventas Netas],
    TREATAS(
        VALUES(dim_cliente_actual[cliente_id]),
        dim_cliente[cliente_id]
    )
)
```
*Descripción:* Ventas netas agrupadas por el segmento actual (`dim_cliente_actual[segmento_actual]`), propagando `cliente_id` sobre todas las versiones históricas del cliente en `dim_cliente`.

```dax
Ventas a Clientes Premium % =
VAR _ventas_ident =
    CALCULATE([Ventas Netas], fact_ventas[cliente_sk] <> 0)
VAR _ventas_prem =
    CALCULATE(
        [Ventas Netas],
        fact_ventas[cliente_sk] <> 0,
        dim_cliente[segmento] = "Premium"
    )
RETURN
    DIVIDE(_ventas_prem, _ventas_ident)
```
*Descripción:* Porcentaje de ventas netas del segmento Premium (al momento de la compra) sobre ventas a clientes identificados.

---

## 6. Aprendizaje y Crecimiento (Carpeta `06. Aprendizaje`)

```dax
Empleados Elegibles Trimestre =
VAR _corte = [Fecha Corte Ventas]
VAR _fin_periodo = MIN(MAX(dim_fecha[fecha]), _corte)
RETURN
    CALCULATE(
        DISTINCTCOUNT(dim_empleado[empleado_sk]),
        REMOVEFILTERS(dim_fecha),
        dim_empleado[fecha_ingreso] <= _fin_periodo
    )
```
*Descripción:* Cantidad de empleados con `fecha_ingreso` anterior o igual al último día del trimestre (o fecha de corte).

```dax
Empleados Capacitados Trimestre % =
VAR _corte = [Fecha Corte Ventas]
VAR _ult_trim =
    CALCULATE(
        MAX(dim_fecha[trimestre]),
        dim_fecha[fecha] <= _corte
    )
RETURN
    IF(
        HASONEVALUE(dim_fecha[trimestre]),
        DIVIDE(
            DISTINCTCOUNT(capacitacion[empleado_sk]),
            [Empleados Elegibles Trimestre]
        ),
        CALCULATE(
            DIVIDE(
                DISTINCTCOUNT(capacitacion[empleado_sk]),
                [Empleados Elegibles Trimestre]
            ),
            dim_fecha[trimestre] = _ult_trim
        )
    )
```
*Descripción:* Porcentaje de empleados elegibles capacitados en el trimestre filtrado (o en el último trimestre activo con datos cuando se consulta a nivel anual).

```dax
Horas Capacitación por Empleado =
VAR _corte = [Fecha Corte Ventas]
VAR _ult_trim =
    CALCULATE(
        MAX(dim_fecha[trimestre]),
        dim_fecha[fecha] <= _corte
    )
RETURN
    IF(
        HASONEVALUE(dim_fecha[trimestre]),
        DIVIDE(
            SUM(capacitacion[horas]),
            [Empleados Elegibles Trimestre]
        ),
        CALCULATE(
            DIVIDE(
                SUM(capacitacion[horas]),
                [Empleados Elegibles Trimestre]
            ),
            dim_fecha[trimestre] = _ult_trim
        )
    )
```
*Descripción:* Promedio de horas de capacitación recibidas por empleado elegible en el trimestre filtrado (o en el último trimestre activo a nivel anual).

---

## 7. Semáforos Dinámicos (`metas_bsc`) y Ranking (Carpeta `07. Semáforos y Ranking`)

Patrón único que lee `meta`, `umbral_alerta` y `sentido` directamente de `metas_bsc` sin escribir valores fijos (aplicado a cada uno de los 10 indicadores del BSC usando su `indicador_id` del 1 al 10):

```dax
Estado BSC Cumplimiento =
VAR _val = [Cumplimiento Presupuesto %]
VAR _meta = LOOKUPVALUE(metas_bsc[meta], metas_bsc[indicador_id], 3)
VAR _umbral = LOOKUPVALUE(metas_bsc[umbral_alerta], metas_bsc[indicador_id], 3)
VAR _sentido = LOOKUPVALUE(metas_bsc[sentido], metas_bsc[indicador_id], 3)
RETURN
    SWITCH(
        TRUE(),
        ISBLANK(_val), "⚪ — Sin base",
        _sentido = "mayor" && _val >= _meta, "🟢 ▲ Verde",
        _sentido = "mayor" && _val >= _umbral, "🟡 ◆ Amarillo",
        _sentido = "menor" && _val <= _meta, "🟢 ▲ Verde",
        _sentido = "menor" && _val <= _umbral, "🟡 ◆ Amarillo",
        "🔴 ▼ Rojo"
    )
```
*Descripción:* Evalúa dinámicamente el estado (con ícono de color, forma geométrica diferenciada y texto) del indicador 3 contra `metas_bsc`. Se replica el mismo patrón cambiando `indicador_id` (1 al 10) y la medida evaluada (`Estado BSC YoY`, `Estado BSC Margen`, `Estado BSC Ticket Promedio`, `Estado BSC Clientes Identificados`, `Estado BSC Clientes Premium`, `Estado BSC Devoluciones`, `Estado BSC Descuento`, `Estado BSC Empleados Capacitados`, `Estado BSC Horas Capacitación`).

```dax
Valor Numérico BSC =
SWITCH(
    SELECTEDVALUE(metas_bsc[indicador_id]),
    1, [Variación % vs Año Anterior],
    2, [Margen %],
    3, [Cumplimiento Presupuesto %],
    4, [Ticket Promedio],
    5, [Ventas a Clientes Identificados %],
    6, [Ventas a Clientes Premium %],
    7, [Tasa de Devoluciones],
    8, [Descuento sobre Venta Bruta],
    9, [Empleados Capacitados Trimestre %],
    10, [Horas Capacitación por Empleado]
)
```
*Descripción:* Valor numérico dinámico de cada fila de `metas_bsc` para graficar el sparkline trimestral en el Balanced Scorecard.

```dax
Valor Real BSC =
VAR _id = SELECTEDVALUE(metas_bsc[indicador_id])
VAR _val = [Valor Numérico BSC]
RETURN
    IF(
        ISBLANK(_id) || ISBLANK(_val),
        BLANK(),
        SWITCH(
            TRUE(),
            _id = 4, FORMAT(_val, """Q ""#,0.00", "es-GT"),
            _id = 10, FORMAT(_val, "0.00", "es-GT") & " h",
            FORMAT(_val, "0.00%", "es-GT")
        )
    )
```
*Descripción:* Valor real formateado dinámicamente según la unidad del indicador en `metas_bsc` (`%`, `Q` u `horas`).

```dax
Meta BSC =
VAR _id = SELECTEDVALUE(metas_bsc[indicador_id])
VAR _meta = SELECTEDVALUE(metas_bsc[meta])
VAR _sentido = SELECTEDVALUE(metas_bsc[sentido])
VAR _pref = IF(_sentido = "menor", "≤ ", "≥ ")
RETURN
    IF(
        ISBLANK(_id) || ISBLANK(_meta),
        BLANK(),
        _pref & SWITCH(
            TRUE(),
            _id = 4, FORMAT(_meta, """Q ""#,0.00", "es-GT"),
            _id = 10, FORMAT(_meta, "0.00", "es-GT") & " h",
            FORMAT(_meta, "0.00%", "es-GT")
        )
    )
```
*Descripción:* Meta oficial leída dinámicamente desde `metas_bsc[meta]` y `metas_bsc[sentido]` sin arrastrar columnas numéricas crudas ni fijar valores.

```dax
Estado BSC =
SWITCH(
    SELECTEDVALUE(metas_bsc[indicador_id]),
    1, [Estado BSC YoY],
    2, [Estado BSC Margen],
    3, [Estado BSC Cumplimiento],
    4, [Estado BSC Ticket Promedio],
    5, [Estado BSC Clientes Identificados],
    6, [Estado BSC Clientes Premium],
    7, [Estado BSC Devoluciones],
    8, [Estado BSC Descuento],
    9, [Estado BSC Empleados Capacitados],
    10, [Estado BSC Horas Capacitación]
)
```
*Descripción:* Semáforo consolidado con ícono y forma para los 10 indicadores de `metas_bsc` en la tabla del Balanced Scorecard.

```dax
Título Detalle Tienda =
VAR _t = SELECTEDVALUE(dim_tienda[nombre_tienda], "Todas las tiendas")
VAR _r = SELECTEDVALUE(dim_tienda[region], "")
RETURN
    "Detalle operativo de tienda: " & _t & IF(_r <> "", " — Región " & _r, "")
```
*Descripción:* Encabezado dinámico para la página oculta de drill-through `Detalle de tienda`.

```dax
Ranking Tiendas Cumplimiento =
IF(
    HASONEVALUE(dim_tienda[nombre_tienda]),
    RANKX(
        ALLSELECTED(dim_tienda),
        [Cumplimiento Presupuesto %],
        ,
        DESC,
        DENSE
    )
)
```
*Descripción:* Posición de cada tienda ordenada de mayor a menor según su cumplimiento de presupuesto dentro de la selección activa.

---

## 8. Explicación Paso a Paso del Contexto de Filtro (3 Medidas)

### 1. `Variación % vs Año Anterior`
1. **Contexto de filtro inicial:** Supóngase que el usuario visualiza una fila de la matriz con `dim_fecha[anio] = 2026` y `dim_tienda[nombre_tienda] = "Quetzal Santa Elena"`.
2. **Evaluación de variables:**
   - `_actual` evalúa `[Ventas Netas]` bajo ese contexto (ene–nov 2026 de Santa Elena = `Q 315,861.46`).
   - `_inicio_periodo_ant` toma `MIN(dim_fecha[fecha])` (`2026-01-01`) y retrocede 12 meses (`2025-01-01`).
   - `_apertura` lee `fecha_apertura` (`2025-07-01`) usando `SELECTEDVALUE`. Como `2025-07-01 > 2025-01-01` y solo hay una tienda seleccionada (`HASONEVALUE = TRUE`), `_sin_base_tienda` se vuelve `TRUE`.
3. **Cambio de contexto en `CALCULATE`:** Dentro de `[Ventas Año Anterior]`, `SAMEPERIODLASTYEAR(_fechas_con_datos)` reemplaza el filtro de `dim_fecha[fecha]` por el rango desplazado un año atrás (`2025-01-01` a `2025-11-30`), manteniendo intacto el filtro de `dim_tienda`.
4. **Resultado protegido:** Aunque Santa Elena sí vendió entre julio y noviembre de 2025, la bandera `_sin_base_tienda` intercepta el cálculo y devuelve `BLANK()` para no reportar una variación artificial de `+202.43 %`. En la fila de total nacional, `HASONEVALUE(dim_tienda[tienda_sk])` es `FALSE`, por lo que se incluyen todas las tiendas y se reporta `+12.92 %`.

### 2. `Ventas por Segmento Actual`
1. **Contexto de filtro inicial:** El visual agrupa por `dim_cliente_actual[segmento_actual] = "Premium"`, que es una tabla desconectada (sin relación física directa con `fact_ventas` para evitar ambigüedades o filtros bidireccionales).
2. **Problema sin `CALCULATE`:** Si se evaluara `[Ventas Netas]` directamente, el filtro sobre `dim_cliente_actual` no viajaría hacia `fact_ventas` y todas las filas repetirían el gran total.
3. **Propagación con `CALCULATE` + `TREATAS`:** `VALUES(dim_cliente_actual[cliente_id])` extrae la lista de clientes cuyo segmento actual es `Premium`. `TREATAS` proyecta esa lista como un nuevo filtro sobre `dim_cliente[cliente_id]` dentro de `CALCULATE`.
4. **Propagación por la estrella:** Al filtrarse `dim_cliente[cliente_id]`, quedan seleccionadas **todas las versiones SCD Tipo 2** (`cliente_sk`) que esos clientes tuvieron en el pasado (incluso cuando eran `Frecuente` o `Básico`), y la relación 1:* `dim_cliente[cliente_sk] -> fact_ventas[cliente_sk]` filtra `fact_ventas`. Así, en 2026 las ventas del segmento Premium pasan de `Q 879,128.53` (al comprar) a `Q 887,224.66` (segmento actual).

### 3. `Ranking Tiendas Cumplimiento` (`RANKX` y transición de contexto)
1. **Contexto de filtro inicial:** En una tabla por tienda, cada fila tiene un contexto de filtro sobre una única tienda (por ejemplo, `Quetzal Xela`).
2. **Modificación de contexto con `ALLSELECTED`:** `RANKX` recibe como primer argumento `ALLSELECTED(dim_tienda)`, que elimina los filtros de jerarquía de la fila actual (región, departamento y tienda) pero respeta los segmentadores externos (como Año o Región), construyendo la lista de todas las tiendas visibles a iterar.
3. **Contexto de fila → Transición de contexto:** Para cada tienda de esa lista, `RANKX` abre un **contexto de fila**. Al invocar la medida explícita `[Cumplimiento Presupuesto %]`, DAX aplica automáticamente un `CALCULATE` implícito (**transición de contexto**) que convierte el nombre de tienda del contexto de fila en un contexto de filtro equivalente sobre `dim_tienda`, el cual se propaga simultáneamente hacia `fact_ventas` y `fact_presupuesto`.
4. **Ordenamiento:** `RANKX` compara el cumplimiento de la tienda de la fila actual contra los resultados de la tabla iterada y asigna el puesto (en 2026 YTD: `#1 Quetzal Santa Elena` con `113.49 %`, `#2 Quetzal Xela` con `113.44 %`, hasta `#12 Quetzal Escuintla` con `82.36 %`).
