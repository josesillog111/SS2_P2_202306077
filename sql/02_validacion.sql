-- =============================================================================
-- Practica 2 - Distribuidora Quetzal
-- Validacion de conteos de filas y sumas de control contra README del kit
-- =============================================================================

USE CATALOG workspace;
USE SCHEMA practica2;

-- 1. Validacion de conteos de filas por tabla
WITH conteos AS (
    SELECT 'fact_ventas'      AS tabla, 686150L AS esperado, COUNT(*) AS obtenido FROM practica2.fact_ventas
    UNION ALL
    SELECT 'fact_presupuesto' AS tabla,   2256L AS esperado, COUNT(*) AS obtenido FROM practica2.fact_presupuesto
    UNION ALL
    SELECT 'dim_fecha'        AS tabla,    730L AS esperado, COUNT(*) AS obtenido FROM practica2.dim_fecha
    UNION ALL
    SELECT 'dim_tienda'       AS tabla,     12L AS esperado, COUNT(*) AS obtenido FROM practica2.dim_tienda
    UNION ALL
    SELECT 'dim_producto'     AS tabla,    126L AS esperado, COUNT(*) AS obtenido FROM practica2.dim_producto
    UNION ALL
    SELECT 'dim_categoria'    AS tabla,      8L AS esperado, COUNT(*) AS obtenido FROM practica2.dim_categoria
    UNION ALL
    SELECT 'dim_cliente'      AS tabla,   5468L AS esperado, COUNT(*) AS obtenido FROM practica2.dim_cliente
    UNION ALL
    SELECT 'dim_empleado'     AS tabla,    108L AS esperado, COUNT(*) AS obtenido FROM practica2.dim_empleado
    UNION ALL
    SELECT 'capacitacion'     AS tabla,    552L AS esperado, COUNT(*) AS obtenido FROM practica2.capacitacion
    UNION ALL
    SELECT 'metas_bsc'        AS tabla,     10L AS esperado, COUNT(*) AS obtenido FROM practica2.metas_bsc
)
SELECT
    tabla,
    esperado,
    obtenido,
    obtenido - esperado AS diferencia,
    CASE WHEN obtenido = esperado THEN 'OK' ELSE 'ERROR' END AS estado
FROM conteos
ORDER BY tabla;

-- 2. Validacion de las dos sumas de control oficiales
WITH sumas AS (
    SELECT
        'SUM(venta_neta) en fact_ventas' AS control,
        CAST(11419895.04 AS DECIMAL(18, 2)) AS esperado,
        CAST(SUM(venta_neta) AS DECIMAL(18, 2)) AS obtenido
    FROM practica2.fact_ventas
    UNION ALL
    SELECT
        'SUM(presupuesto_venta) en fact_presupuesto' AS control,
        CAST(12183875.00 AS DECIMAL(18, 2)) AS esperado,
        CAST(SUM(presupuesto_venta) AS DECIMAL(18, 2)) AS obtenido
    FROM practica2.fact_presupuesto
)
SELECT
    control,
    esperado,
    obtenido,
    obtenido - esperado AS diferencia,
    CASE WHEN obtenido = esperado THEN 'OK' ELSE 'ERROR' END AS estado
FROM sumas;
