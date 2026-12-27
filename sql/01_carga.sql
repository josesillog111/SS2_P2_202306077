-- =============================================================================
-- Practica 2 - Distribuidora Quetzal
-- Carga de archivos CSV desde volumen de Unity Catalog hacia tablas Delta
-- Esquema: practica2
--
-- Previo a ejecutar:
--   1. Crear el esquema y volumen ejecutando las sentencias iniciales.
--   2. Subir los 10 archivos CSV del kit ss2-practica2-datos.zip (sin modificar)
--      a /Volumes/workspace/practica2/datos_raw/
-- =============================================================================

USE CATALOG workspace;

CREATE SCHEMA IF NOT EXISTS practica2
COMMENT 'Data mart de ventas, presupuesto y capacitacion de Distribuidora Quetzal (Practica 2).';

USE SCHEMA practica2;

CREATE VOLUME IF NOT EXISTS practica2.datos_raw
COMMENT 'Volumen de aterrizaje para los archivos CSV originales del kit de Practica 2.';

-- -----------------------------------------------------------------------------
-- 1. Dimensiones
-- -----------------------------------------------------------------------------

CREATE OR REPLACE TABLE practica2.dim_fecha
COMMENT 'Dimension calendario diaria de 2025-01-01 a 2026-12-31 con feriados de Guatemala.'
AS
SELECT
    CAST(fecha_sk AS INT)                AS fecha_sk,
    CAST(fecha AS DATE)                  AS fecha,
    CAST(dia AS INT)                     AS dia,
    CAST(mes AS INT)                     AS mes,
    CAST(nombre_mes AS STRING)           AS nombre_mes,
    CAST(trimestre AS INT)               AS trimestre,
    CAST(anio AS INT)                    AS anio,
    CAST(anio_mes AS STRING)             AS anio_mes,
    CAST(dia_semana AS INT)              AS dia_semana,
    CAST(nombre_dia AS STRING)           AS nombre_dia,
    CAST(es_fin_de_semana AS BOOLEAN)    AS es_fin_de_semana,
    CAST(es_feriado AS BOOLEAN)          AS es_feriado,
    CAST(nombre_feriado AS STRING)       AS nombre_feriado
FROM read_files(
    '/Volumes/workspace/practica2/datos_raw/dim_fecha.csv',
    format => 'csv',
    header => true,
    nullValue => ''
);

CREATE OR REPLACE TABLE practica2.dim_tienda
COMMENT 'Dimension de las 12 tiendas de Distribuidora Quetzal con jerarquia geografica y fecha de apertura.'
AS
SELECT
    CAST(tienda_sk AS INT)               AS tienda_sk,
    CAST(codigo_tienda AS STRING)        AS codigo_tienda,
    CAST(nombre_tienda AS STRING)        AS nombre_tienda,
    CAST(municipio AS STRING)            AS municipio,
    CAST(departamento AS STRING)         AS departamento,
    CAST(region AS STRING)               AS region,
    CAST(fecha_apertura AS DATE)         AS fecha_apertura
FROM read_files(
    '/Volumes/workspace/practica2/datos_raw/dim_tienda.csv',
    format => 'csv',
    header => true,
    nullValue => ''
);

CREATE OR REPLACE TABLE practica2.dim_categoria
COMMENT 'Catalogo de las 8 categorias de productos de Distribuidora Quetzal.'
AS
SELECT
    CAST(categoria_sk AS INT)            AS categoria_sk,
    CAST(codigo_categoria AS STRING)     AS codigo_categoria,
    CAST(nombre_categoria AS STRING)     AS nombre_categoria
FROM read_files(
    '/Volumes/workspace/practica2/datos_raw/dim_categoria.csv',
    format => 'csv',
    header => true,
    nullValue => ''
);

CREATE OR REPLACE TABLE practica2.dim_producto
COMMENT 'Catalogo de 126 productos con subcategoria, marca y precios/costos de lista vigentes al inicio de 2026.'
AS
SELECT
    CAST(producto_sk AS INT)             AS producto_sk,
    CAST(codigo_producto AS STRING)      AS codigo_producto,
    CAST(nombre_producto AS STRING)      AS nombre_producto,
    CAST(categoria_sk AS INT)            AS categoria_sk,
    CAST(subcategoria AS STRING)         AS subcategoria,
    CAST(marca AS STRING)                AS marca,
    CAST(precio_lista AS DECIMAL(10, 2)) AS precio_lista,
    CAST(costo_lista AS DECIMAL(10, 2))  AS costo_lista
FROM read_files(
    '/Volumes/workspace/practica2/datos_raw/dim_producto.csv',
    format => 'csv',
    header => true,
    nullValue => ''
);

CREATE OR REPLACE TABLE practica2.dim_cliente
COMMENT 'Dimension de clientes con historial SCD Tipo 2 sobre segmento (Basico, Frecuente, Premium). Clave 0 = Consumidor final.'
AS
SELECT
    CAST(cliente_sk AS INT)              AS cliente_sk,
    CAST(cliente_id AS STRING)           AS cliente_id,
    CAST(nombre_cliente AS STRING)       AS nombre_cliente,
    CAST(municipio AS STRING)            AS municipio,
    CAST(segmento AS STRING)             AS segmento,
    CAST(fecha_inicio AS DATE)           AS fecha_inicio,
    TRY_CAST(fecha_fin AS DATE)          AS fecha_fin,
    CAST(es_actual AS BOOLEAN)           AS es_actual
FROM read_files(
    '/Volumes/workspace/practica2/datos_raw/dim_cliente.csv',
    format => 'csv',
    header => true,
    nullValue => ''
);

CREATE OR REPLACE TABLE practica2.dim_empleado
COMMENT 'Dimension de empleados por tienda con puesto y fecha de ingreso.'
AS
SELECT
    CAST(empleado_sk AS INT)             AS empleado_sk,
    CAST(codigo_empleado AS STRING)      AS codigo_empleado,
    CAST(nombre_empleado AS STRING)      AS nombre_empleado,
    CAST(puesto AS STRING)               AS puesto,
    CAST(tienda_sk AS INT)               AS tienda_sk,
    CAST(fecha_ingreso AS DATE)          AS fecha_ingreso
FROM read_files(
    '/Volumes/workspace/practica2/datos_raw/dim_empleado.csv',
    format => 'csv',
    header => true,
    nullValue => ''
);

CREATE OR REPLACE TABLE practica2.metas_bsc
COMMENT 'Metas, umbrales de alerta y sentido de evaluacion para los 10 indicadores del Balanced Scorecard.'
AS
SELECT
    CAST(indicador_id AS INT)            AS indicador_id,
    CAST(perspectiva AS STRING)          AS perspectiva,
    CAST(indicador AS STRING)            AS indicador,
    CAST(unidad AS STRING)               AS unidad,
    CAST(meta AS DECIMAL(10, 4))         AS meta,
    CAST(umbral_alerta AS DECIMAL(10, 4)) AS umbral_alerta,
    CAST(sentido AS STRING)              AS sentido
FROM read_files(
    '/Volumes/workspace/practica2/datos_raw/metas_bsc.csv',
    format => 'csv',
    header => true,
    nullValue => ''
);

-- -----------------------------------------------------------------------------
-- 2. Tablas de hechos
-- -----------------------------------------------------------------------------

CREATE OR REPLACE TABLE practica2.fact_ventas
COMMENT 'Hechos de ventas a granularidad de linea de ticket (ene 2025 - nov 2026). Incluye devoluciones con montos negativos.'
AS
SELECT
    CAST(venta_sk AS BIGINT)                 AS venta_sk,
    CAST(ticket_id AS BIGINT)                AS ticket_id,
    CAST(linea AS INT)                       AS linea,
    CAST(fecha_sk AS INT)                    AS fecha_sk,
    CAST(tienda_sk AS INT)                   AS tienda_sk,
    CAST(producto_sk AS INT)                 AS producto_sk,
    CAST(cliente_sk AS INT)                  AS cliente_sk,
    CAST(empleado_sk AS INT)                 AS empleado_sk,
    CAST(es_devolucion AS BOOLEAN)           AS es_devolucion,
    TRY_CAST(ticket_origen_id AS BIGINT)     AS ticket_origen_id,
    CAST(cantidad AS INT)                    AS cantidad,
    CAST(precio_unitario AS DECIMAL(10, 2))  AS precio_unitario,
    CAST(venta_bruta AS DECIMAL(12, 2))      AS venta_bruta,
    CAST(descuento AS DECIMAL(12, 2))        AS descuento,
    CAST(venta_neta AS DECIMAL(12, 2))       AS venta_neta,
    CAST(costo AS DECIMAL(12, 2))            AS costo
FROM read_files(
    '/Volumes/workspace/practica2/datos_raw/fact_ventas.csv',
    format => 'csv',
    header => true,
    nullValue => ''
);

CREATE OR REPLACE TABLE practica2.fact_presupuesto
COMMENT 'Presupuesto mensual de venta y margen por tienda y categoria (ene 2025 - dic 2026). fecha_sk apunta al dia 1 del mes.'
AS
SELECT
    CAST(fecha_sk AS INT)                       AS fecha_sk,
    CAST(anio AS INT)                           AS anio,
    CAST(mes AS INT)                            AS mes,
    CAST(tienda_sk AS INT)                      AS tienda_sk,
    CAST(categoria_sk AS INT)                   AS categoria_sk,
    CAST(presupuesto_venta AS DECIMAL(12, 2))   AS presupuesto_venta,
    CAST(presupuesto_margen AS DECIMAL(12, 2))  AS presupuesto_margen
FROM read_files(
    '/Volumes/workspace/practica2/datos_raw/fact_presupuesto.csv',
    format => 'csv',
    header => true,
    nullValue => ''
);

CREATE OR REPLACE TABLE practica2.capacitacion
COMMENT 'Registro de cursos de capacitacion recibidos por cada empleado con fecha y horas.'
AS
SELECT
    CAST(capacitacion_sk AS INT)         AS capacitacion_sk,
    CAST(empleado_sk AS INT)             AS empleado_sk,
    CAST(fecha_sk AS INT)                AS fecha_sk,
    CAST(curso AS STRING)                AS curso,
    CAST(horas AS DECIMAL(6, 2))         AS horas
FROM read_files(
    '/Volumes/workspace/practica2/datos_raw/capacitacion.csv',
    format => 'csv',
    header => true,
    nullValue => ''
);

SHOW TABLES IN workspace.practica2;
