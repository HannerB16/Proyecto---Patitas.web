-- =====================================================================
-- BASE DE DATOS PATITAS - Sistema de Gestion de Ventas (Oracle + PL/SQL)
-- Modulo: Programacion en Bases de Datos - Parcial 2
-- Script 01: esquema, secuencias, indices, tipos, vistas, paquetes,
--            triggers y datos de prueba.
--
-- COMO EJECUTARLO (SQL Developer): abrir el archivo y pulsar
-- "Ejecutar script" (F5), NO "Ejecutar instruccion" (Ctrl+Enter).
-- Se puede ejecutar varias veces: la seccion 0 limpia lo anterior.
--
-- Nota: los textos (datos y mensajes de error) van sin tildes a
-- proposito, para evitar problemas de codificacion entre cliente y BD.
--
-- CODIGOS DE ERROR (RAISE_APPLICATION_ERROR) usados en el paquete:
--   -20002 usuario inactivo        -20003 empleado no existe
--   -20004 permiso denegado        -20005 credenciales invalidas
--   -20007 dato duplicado          -20008 registro no encontrado
--   -20009 dato invalido           -20010 stock insuficiente/negativo
--   -20011 precio de venta <= compra   -20012 referencia inexistente
--   -20020..-20023 cajas           -20030..-20036 ventas
--   -20040..-20042 anulacion       -20050..-20051 triggers
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

-- =====================================================================
-- 0. LIMPIEZA (permite re-ejecutar el script)
-- =====================================================================
DECLARE
  PROCEDURE ignorar(p_sql IN VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
  EXCEPTION
    WHEN OTHERS THEN NULL;
  END;
BEGIN
  ignorar('DROP PACKAGE pkg_patitas');
  ignorar('DROP PACKAGE pkg_sesion');
  FOR v IN (SELECT view_name FROM user_views WHERE view_name LIKE 'VW\_%' ESCAPE '\') LOOP
    ignorar('DROP VIEW ' || v.view_name);
  END LOOP;
  ignorar('DROP TABLE alertas_stock CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE auditoria CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE movimientos_inventario CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE facturas CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE pagos_venta CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE detalle_venta CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE ventas CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE cajas CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE productos CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE mascotas CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE empleados CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE clientes CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TABLE categorias CASCADE CONSTRAINTS PURGE');
  ignorar('DROP TYPE t_linea_venta_tab FORCE');
  ignorar('DROP TYPE t_linea_venta FORCE');
  ignorar('DROP TYPE t_pago_venta_tab FORCE');
  ignorar('DROP TYPE t_pago_venta FORCE');
  FOR s IN (SELECT sequence_name FROM user_sequences WHERE sequence_name LIKE 'SEQ\_%' ESCAPE '\') LOOP
    ignorar('DROP SEQUENCE ' || s.sequence_name);
  END LOOP;
END;
/

-- =====================================================================
-- 1. SECUENCIAS (todos los IDs y el consecutivo de factura)
-- =====================================================================
CREATE SEQUENCE seq_categorias      START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_clientes        START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_empleados       START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_mascotas        START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_productos       START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_cajas           START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_ventas          START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_detalle_venta   START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_pagos_venta     START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_facturas        START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_numero_factura  START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_movimientos     START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_auditoria       START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE seq_alertas         START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;

-- =====================================================================
-- 2. TABLAS PRINCIPALES
-- =====================================================================
CREATE TABLE categorias (
  id_categoria  NUMBER        NOT NULL,
  nombre        VARCHAR2(50)  NOT NULL,
  CONSTRAINT pk_categorias        PRIMARY KEY (id_categoria),
  CONSTRAINT uq_categorias_nombre UNIQUE (nombre)
);

CREATE TABLE clientes (
  id_cliente      NUMBER         NOT NULL,
  documento       VARCHAR2(20)   NOT NULL,
  nombre_completo VARCHAR2(100)  NOT NULL,
  telefono        VARCHAR2(20),
  correo          VARCHAR2(100)  NOT NULL,
  direccion       VARCHAR2(150),
  fecha_registro  DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_clientes           PRIMARY KEY (id_cliente),
  CONSTRAINT uq_clientes_documento UNIQUE (documento),
  CONSTRAINT uq_clientes_correo    UNIQUE (correo)
);

CREATE TABLE empleados (
  id_empleado     NUMBER         NOT NULL,
  documento       VARCHAR2(20)   NOT NULL,
  nombre_completo VARCHAR2(100)  NOT NULL,
  rol             VARCHAR2(20)   NOT NULL,
  usuario         VARCHAR2(30)   NOT NULL,
  clave_hash      VARCHAR2(255)  NOT NULL,   -- hash bcrypt (nunca texto plano)
  estado          VARCHAR2(15)   NOT NULL,
  fecha_creacion  DATE DEFAULT SYSDATE NOT NULL,
  ultimo_acceso   DATE,
  CONSTRAINT pk_empleados           PRIMARY KEY (id_empleado),
  CONSTRAINT uq_empleados_documento UNIQUE (documento),
  CONSTRAINT uq_empleados_usuario   UNIQUE (usuario),
  CONSTRAINT ck_empleados_rol    CHECK (rol IN ('ADMINISTRADOR', 'CAJERO', 'SUPERVISOR')),
  CONSTRAINT ck_empleados_estado CHECK (estado IN ('ACTIVO', 'INACTIVO'))
);

CREATE TABLE mascotas (
  id_mascota       NUMBER       NOT NULL,
  id_cliente       NUMBER       NOT NULL,
  nombre           VARCHAR2(60) NOT NULL,
  especie          VARCHAR2(40) NOT NULL,
  raza             VARCHAR2(50),
  fecha_nacimiento DATE,
  CONSTRAINT pk_mascotas         PRIMARY KEY (id_mascota),
  CONSTRAINT fk_mascotas_cliente FOREIGN KEY (id_cliente) REFERENCES clientes (id_cliente)
);

CREATE TABLE productos (
  id_producto       NUMBER        NOT NULL,
  id_categoria      NUMBER        NOT NULL,
  codigo_sku        VARCHAR2(30)  NOT NULL,
  nombre            VARCHAR2(100) NOT NULL,
  descripcion       VARCHAR2(250),
  presentacion      VARCHAR2(60)  NOT NULL,
  precio_compra     NUMBER(12,2)  NOT NULL,
  precio_unitario   NUMBER(12,2)  NOT NULL,   -- precio de venta
  stock             NUMBER        NOT NULL,
  stock_minimo      NUMBER DEFAULT 5 NOT NULL,
  fecha_vencimiento DATE,
  estado            VARCHAR2(15) DEFAULT 'ACTIVO' NOT NULL,  -- eliminacion logica
  CONSTRAINT pk_productos           PRIMARY KEY (id_producto),
  CONSTRAINT uq_productos_sku       UNIQUE (codigo_sku),
  CONSTRAINT fk_productos_categoria FOREIGN KEY (id_categoria) REFERENCES categorias (id_categoria),
  CONSTRAINT ck_productos_compra    CHECK (precio_compra >= 0),
  CONSTRAINT ck_productos_precio    CHECK (precio_unitario > 0),
  CONSTRAINT ck_productos_margen    CHECK (precio_unitario > precio_compra),
  CONSTRAINT ck_productos_stock     CHECK (stock >= 0),
  CONSTRAINT ck_productos_stock_min CHECK (stock_minimo >= 0),
  CONSTRAINT ck_productos_estado    CHECK (estado IN ('ACTIVO', 'INACTIVO'))
);

-- =====================================================================
-- 3. CAJAS, VENTAS Y FACTURACION
-- =====================================================================
CREATE TABLE cajas (
  id_caja              NUMBER       NOT NULL,
  id_empleado          NUMBER       NOT NULL,
  fecha_apertura       DATE DEFAULT SYSDATE NOT NULL,
  monto_inicial        NUMBER(14,2) NOT NULL,
  fecha_cierre         DATE,
  total_ventas         NUMBER(14,2),
  ventas_efectivo      NUMBER(14,2),
  ventas_tarjeta       NUMBER(14,2),
  ventas_transferencia NUMBER(14,2),
  total_esperado       NUMBER(14,2),   -- monto_inicial + ventas en efectivo
  monto_final_contado  NUMBER(14,2),
  diferencia           NUMBER(14,2),   -- contado - esperado
  estado               VARCHAR2(10) DEFAULT 'ABIERTA' NOT NULL,
  CONSTRAINT pk_cajas          PRIMARY KEY (id_caja),
  CONSTRAINT fk_cajas_empleado FOREIGN KEY (id_empleado) REFERENCES empleados (id_empleado),
  CONSTRAINT ck_cajas_monto    CHECK (monto_inicial >= 0),
  CONSTRAINT ck_cajas_estado   CHECK (estado IN ('ABIERTA', 'CERRADA')),
  CONSTRAINT ck_cajas_cierre   CHECK (
       (estado = 'ABIERTA' AND fecha_cierre IS NULL)
    OR (estado = 'CERRADA' AND fecha_cierre IS NOT NULL))
);

-- Regla: un cajero NO puede tener dos cajas abiertas al mismo tiempo.
-- Indice unico basado en funcion: solo cuenta las filas ABIERTA.
CREATE UNIQUE INDEX uq_cajas_una_abierta
  ON cajas (CASE WHEN estado = 'ABIERTA' THEN id_empleado END);

CREATE TABLE ventas (
  id_venta     NUMBER       NOT NULL,
  id_cliente   NUMBER       NOT NULL,
  id_empleado  NUMBER       NOT NULL,
  id_caja      NUMBER       NOT NULL,
  fecha_venta  DATE DEFAULT SYSDATE NOT NULL,
  metodo_pago  VARCHAR2(20) NOT NULL,
  subtotal     NUMBER(14,2) NOT NULL,
  descuento    NUMBER(14,2) DEFAULT 0 NOT NULL,
  impuestos    NUMBER(14,2) DEFAULT 0 NOT NULL,
  total        NUMBER(14,2) NOT NULL,
  estado       VARCHAR2(15) NOT NULL,
  CONSTRAINT pk_ventas          PRIMARY KEY (id_venta),
  CONSTRAINT fk_ventas_cliente  FOREIGN KEY (id_cliente)  REFERENCES clientes (id_cliente),
  CONSTRAINT fk_ventas_empleado FOREIGN KEY (id_empleado) REFERENCES empleados (id_empleado),
  CONSTRAINT fk_ventas_caja     FOREIGN KEY (id_caja)     REFERENCES cajas (id_caja),
  CONSTRAINT ck_ventas_metodo   CHECK (metodo_pago IN ('EFECTIVO', 'TARJETA', 'TRANSFERENCIA', 'MIXTO')),
  CONSTRAINT ck_ventas_estado   CHECK (estado IN ('PENDIENTE', 'PAGADA', 'ANULADA')),
  CONSTRAINT ck_ventas_subtotal CHECK (subtotal > 0),
  CONSTRAINT ck_ventas_descuento CHECK (descuento >= 0 AND descuento <= subtotal),
  CONSTRAINT ck_ventas_impuestos CHECK (impuestos >= 0),
  CONSTRAINT ck_ventas_total    CHECK (total > 0),
  CONSTRAINT ck_ventas_calculo  CHECK (total = subtotal - descuento + impuestos)
);

CREATE TABLE detalle_venta (
  id_detalle      NUMBER       NOT NULL,
  id_venta        NUMBER       NOT NULL,
  id_producto     NUMBER       NOT NULL,
  cantidad        NUMBER       NOT NULL,
  precio_unitario NUMBER(12,2) NOT NULL,
  subtotal_linea  NUMBER(14,2) NOT NULL,
  CONSTRAINT pk_detalle_venta     PRIMARY KEY (id_detalle),
  CONSTRAINT fk_detalle_venta     FOREIGN KEY (id_venta)    REFERENCES ventas (id_venta),
  CONSTRAINT fk_detalle_producto  FOREIGN KEY (id_producto) REFERENCES productos (id_producto),
  CONSTRAINT ck_detalle_cantidad  CHECK (cantidad > 0),
  CONSTRAINT ck_detalle_precio    CHECK (precio_unitario > 0),
  CONSTRAINT ck_detalle_subtotal  CHECK (subtotal_linea > 0),
  CONSTRAINT ck_detalle_calculo   CHECK (subtotal_linea = cantidad * precio_unitario)
);

-- Pagos de una venta. Una venta normal tiene 1 pago; una MIXTA tiene 2 o mas.
CREATE TABLE pagos_venta (
  id_pago   NUMBER       NOT NULL,
  id_venta  NUMBER       NOT NULL,
  metodo    VARCHAR2(20) NOT NULL,
  monto     NUMBER(14,2) NOT NULL,
  CONSTRAINT pk_pagos_venta  PRIMARY KEY (id_pago),
  CONSTRAINT fk_pagos_venta  FOREIGN KEY (id_venta) REFERENCES ventas (id_venta),
  CONSTRAINT ck_pagos_metodo CHECK (metodo IN ('EFECTIVO', 'TARJETA', 'TRANSFERENCIA')),
  CONSTRAINT ck_pagos_monto  CHECK (monto > 0)
);

CREATE TABLE facturas (
  id_factura         NUMBER       NOT NULL,
  numero_factura     VARCHAR2(20) NOT NULL,
  id_venta           NUMBER       NOT NULL,
  fecha_emision      DATE DEFAULT SYSDATE NOT NULL,
  estado             VARCHAR2(10) DEFAULT 'EMITIDA' NOT NULL,
  fecha_anulacion    DATE,
  id_empleado_anula  NUMBER,
  motivo_anulacion   VARCHAR2(250),
  CONSTRAINT pk_facturas         PRIMARY KEY (id_factura),
  CONSTRAINT uq_facturas_numero  UNIQUE (numero_factura),
  CONSTRAINT uq_facturas_venta   UNIQUE (id_venta),
  CONSTRAINT fk_facturas_venta   FOREIGN KEY (id_venta) REFERENCES ventas (id_venta),
  CONSTRAINT fk_facturas_anula   FOREIGN KEY (id_empleado_anula) REFERENCES empleados (id_empleado),
  CONSTRAINT ck_facturas_estado  CHECK (estado IN ('EMITIDA', 'ANULADA')),
  CONSTRAINT ck_facturas_anulada CHECK (
       (estado = 'EMITIDA' AND fecha_anulacion IS NULL AND id_empleado_anula IS NULL)
    OR (estado = 'ANULADA' AND fecha_anulacion IS NOT NULL AND id_empleado_anula IS NOT NULL))
);

-- =====================================================================
-- 4. INVENTARIO, ALERTAS Y AUDITORIA
-- =====================================================================
CREATE TABLE movimientos_inventario (
  id_movimiento  NUMBER       NOT NULL,
  id_producto    NUMBER       NOT NULL,
  tipo           VARCHAR2(10) NOT NULL,
  motivo         VARCHAR2(15) NOT NULL,
  cantidad       NUMBER       NOT NULL,   -- siempre positiva (valor absoluto)
  stock_anterior NUMBER       NOT NULL,
  stock_nuevo    NUMBER       NOT NULL,
  fecha          DATE DEFAULT SYSDATE NOT NULL,
  id_empleado    NUMBER       NOT NULL,
  id_venta       NUMBER,                  -- solo para ventas y anulaciones
  observacion    VARCHAR2(250),
  CONSTRAINT pk_movimientos       PRIMARY KEY (id_movimiento),
  CONSTRAINT fk_mov_producto      FOREIGN KEY (id_producto) REFERENCES productos (id_producto),
  CONSTRAINT fk_mov_empleado      FOREIGN KEY (id_empleado) REFERENCES empleados (id_empleado),
  CONSTRAINT fk_mov_venta         FOREIGN KEY (id_venta)    REFERENCES ventas (id_venta),
  CONSTRAINT ck_mov_cantidad      CHECK (cantidad > 0),
  CONSTRAINT ck_mov_stock         CHECK (stock_anterior >= 0 AND stock_nuevo >= 0),
  CONSTRAINT ck_mov_tipo_motivo   CHECK (
       (tipo = 'ENTRADA' AND motivo IN ('COMPRA', 'DEVOLUCION', 'ANULACION'))
    OR (tipo = 'SALIDA'  AND motivo IN ('VENTA', 'PERDIDA'))
    OR (tipo = 'AJUSTE'  AND motivo = 'AJUSTE'))
);

CREATE TABLE alertas_stock (
  id_alerta        NUMBER       NOT NULL,
  id_producto      NUMBER       NOT NULL,
  stock_registrado NUMBER       NOT NULL,
  stock_minimo     NUMBER       NOT NULL,
  fecha_generacion DATE DEFAULT SYSDATE NOT NULL,
  estado           VARCHAR2(10) DEFAULT 'ACTIVA' NOT NULL,
  fecha_resolucion DATE,
  CONSTRAINT pk_alertas_stock      PRIMARY KEY (id_alerta),
  CONSTRAINT fk_alertas_producto   FOREIGN KEY (id_producto) REFERENCES productos (id_producto),
  CONSTRAINT ck_alertas_estado     CHECK (estado IN ('ACTIVA', 'RESUELTA'))
);

CREATE TABLE auditoria (
  id_auditoria   NUMBER        NOT NULL,
  fecha          DATE DEFAULT SYSDATE NOT NULL,
  id_empleado    NUMBER,
  evento         VARCHAR2(30)  NOT NULL,
  tabla_afectada VARCHAR2(30),
  id_registro    NUMBER,
  detalle        VARCHAR2(500),
  CONSTRAINT pk_auditoria        PRIMARY KEY (id_auditoria),
  CONSTRAINT fk_auditoria_emp    FOREIGN KEY (id_empleado) REFERENCES empleados (id_empleado),
  CONSTRAINT ck_auditoria_evento CHECK (evento IN
    ('INICIO_SESION', 'VENTA', 'ANULACION', 'CAMBIO_INVENTARIO',
     'CAMBIO_PRODUCTO', 'APERTURA_CAJA', 'CIERRE_CAJA'))
);

-- =====================================================================
-- 5. INDICES (llaves foraneas y columnas de busqueda)
--    documento y codigo_sku ya tienen indice por su UNIQUE.
-- =====================================================================
CREATE INDEX ix_clientes_nombre     ON clientes (nombre_completo);
CREATE INDEX ix_productos_nombre    ON productos (nombre);
CREATE INDEX ix_productos_categoria ON productos (id_categoria);
CREATE INDEX ix_mascotas_cliente    ON mascotas (id_cliente);
CREATE INDEX ix_cajas_empleado      ON cajas (id_empleado);
CREATE INDEX ix_ventas_fecha        ON ventas (fecha_venta);
CREATE INDEX ix_ventas_cliente      ON ventas (id_cliente);
CREATE INDEX ix_ventas_empleado     ON ventas (id_empleado);
CREATE INDEX ix_ventas_caja         ON ventas (id_caja);
CREATE INDEX ix_detalle_venta       ON detalle_venta (id_venta);
CREATE INDEX ix_detalle_producto    ON detalle_venta (id_producto);
CREATE INDEX ix_pagos_venta         ON pagos_venta (id_venta);
CREATE INDEX ix_facturas_anula      ON facturas (id_empleado_anula);
CREATE INDEX ix_mov_producto        ON movimientos_inventario (id_producto);
CREATE INDEX ix_mov_empleado        ON movimientos_inventario (id_empleado);
CREATE INDEX ix_mov_venta           ON movimientos_inventario (id_venta);
CREATE INDEX ix_mov_fecha           ON movimientos_inventario (fecha);
CREATE INDEX ix_alertas_producto    ON alertas_stock (id_producto);
CREATE INDEX ix_auditoria_empleado  ON auditoria (id_empleado);
CREATE INDEX ix_auditoria_fecha     ON auditoria (fecha);

-- =====================================================================
-- 6. TIPOS SQL (para enviar el carrito y los pagos al procedimiento
--    de venta, tambien desde Python con oracledb)
-- =====================================================================
CREATE OR REPLACE TYPE t_linea_venta AS OBJECT (
  id_producto NUMBER,
  cantidad    NUMBER
);
/
CREATE OR REPLACE TYPE t_linea_venta_tab AS TABLE OF t_linea_venta;
/
CREATE OR REPLACE TYPE t_pago_venta AS OBJECT (
  metodo VARCHAR2(20),
  monto  NUMBER
);
/
CREATE OR REPLACE TYPE t_pago_venta_tab AS TABLE OF t_pago_venta;
/

-- =====================================================================
-- 7. VISTAS (reportes RF13, RF14, RF15 y dashboard)
--    Se cuentan solo ventas PAGADA (las ANULADA no suman).
-- =====================================================================
CREATE OR REPLACE VIEW vw_ventas_detalle AS
SELECT
  v.id_venta,
  f.numero_factura,
  v.fecha_venta,
  c.nombre_completo AS cliente,
  e.nombre_completo AS empleado,
  p.nombre          AS producto,
  d.cantidad,
  d.precio_unitario,
  d.subtotal_linea,
  v.subtotal,
  v.descuento,
  v.impuestos,
  v.total,
  v.metodo_pago,
  v.estado
FROM ventas v
JOIN clientes c       ON c.id_cliente  = v.id_cliente
JOIN empleados e      ON e.id_empleado = v.id_empleado
JOIN detalle_venta d  ON d.id_venta    = v.id_venta
JOIN productos p      ON p.id_producto = d.id_producto
LEFT JOIN facturas f  ON f.id_venta    = v.id_venta;

CREATE OR REPLACE VIEW vw_ventas_diarias AS
SELECT TRUNC(fecha_venta) AS fecha,
       COUNT(*)           AS num_ventas,
       SUM(subtotal)      AS subtotal,
       SUM(descuento)     AS descuentos,
       SUM(impuestos)     AS impuestos,
       SUM(total)         AS total_vendido
FROM ventas
WHERE estado = 'PAGADA'
GROUP BY TRUNC(fecha_venta);

CREATE OR REPLACE VIEW vw_ventas_mensuales AS
SELECT TO_CHAR(fecha_venta, 'YYYY-MM') AS mes,
       COUNT(*)           AS num_ventas,
       SUM(subtotal)      AS subtotal,
       SUM(descuento)     AS descuentos,
       SUM(impuestos)     AS impuestos,
       SUM(total)         AS total_vendido
FROM ventas
WHERE estado = 'PAGADA'
GROUP BY TO_CHAR(fecha_venta, 'YYYY-MM');

-- Incluye productos sin ventas (unidades = 0) para medir rotacion.
CREATE OR REPLACE VIEW vw_ventas_por_producto AS
SELECT p.id_producto,
       p.codigo_sku,
       p.nombre,
       p.estado,
       NVL(SUM(x.cantidad), 0)       AS unidades_vendidas,
       NVL(SUM(x.subtotal_linea), 0) AS ingresos
FROM productos p
LEFT JOIN (SELECT d.id_producto, d.cantidad, d.subtotal_linea
             FROM detalle_venta d
             JOIN ventas v ON v.id_venta = d.id_venta
            WHERE v.estado = 'PAGADA') x
       ON x.id_producto = p.id_producto
GROUP BY p.id_producto, p.codigo_sku, p.nombre, p.estado;

CREATE OR REPLACE VIEW vw_ventas_por_cliente AS
SELECT c.id_cliente,
       c.documento,
       c.nombre_completo,
       COUNT(v.id_venta)     AS num_compras,
       NVL(SUM(v.total), 0)  AS total_comprado,
       MAX(v.fecha_venta)    AS ultima_compra
FROM clientes c
LEFT JOIN ventas v ON v.id_cliente = c.id_cliente AND v.estado = 'PAGADA'
GROUP BY c.id_cliente, c.documento, c.nombre_completo;

CREATE OR REPLACE VIEW vw_ventas_por_cajero AS
SELECT e.id_empleado,
       e.nombre_completo AS cajero,
       COUNT(v.id_venta)     AS num_ventas,
       NVL(SUM(v.total), 0)  AS total_vendido
FROM empleados e
LEFT JOIN ventas v ON v.id_empleado = e.id_empleado AND v.estado = 'PAGADA'
WHERE e.rol IN ('CAJERO', 'ADMINISTRADOR')
GROUP BY e.id_empleado, e.nombre_completo;

CREATE OR REPLACE VIEW vw_inventario_actual AS
SELECT p.id_producto,
       p.codigo_sku,
       p.nombre,
       c.nombre AS categoria,
       p.stock,
       p.stock_minimo,
       p.fecha_vencimiento,
       p.estado,
       p.stock * p.precio_compra AS valor_inventario,
       CASE WHEN p.stock <= p.stock_minimo THEN 'BAJO' ELSE 'OK' END AS nivel_stock
FROM productos p
JOIN categorias c ON c.id_categoria = p.id_categoria;

-- RF06: alerta cuando stock_actual <= stock_minimo
CREATE OR REPLACE VIEW vw_productos_bajo_stock AS
SELECT id_producto, codigo_sku, nombre, stock, stock_minimo
FROM productos
WHERE estado = 'ACTIVO'
  AND stock <= stock_minimo;

CREATE OR REPLACE VIEW vw_alertas_stock_activas AS
SELECT a.id_alerta,
       p.codigo_sku,
       p.nombre,
       p.stock          AS stock_actual,
       a.stock_minimo,
       a.fecha_generacion
FROM alertas_stock a
JOIN productos p ON p.id_producto = a.id_producto
WHERE a.estado = 'ACTIVA';

CREATE OR REPLACE VIEW vw_productos_mas_vendidos AS
SELECT RANK() OVER (ORDER BY unidades_vendidas DESC) AS puesto,
       codigo_sku, nombre, unidades_vendidas, ingresos
FROM vw_ventas_por_producto
WHERE unidades_vendidas > 0;

CREATE OR REPLACE VIEW vw_productos_menos_rotacion AS
SELECT RANK() OVER (ORDER BY unidades_vendidas ASC) AS puesto,
       codigo_sku, nombre, unidades_vendidas, ingresos
FROM vw_ventas_por_producto
WHERE estado = 'ACTIVO';

-- Ingresos y ganancia bruta. La ganancia usa el precio_compra vigente del producto.
CREATE OR REPLACE VIEW vw_ingresos_diarios AS
SELECT TRUNC(v.fecha_venta)           AS fecha,
       COUNT(*)                       AS num_ventas,
       SUM(v.total)                   AS ingresos,
       SUM(g.ganancia) - SUM(v.descuento) AS ganancia_bruta
FROM ventas v
JOIN (SELECT d.id_venta,
             SUM(d.subtotal_linea - d.cantidad * p.precio_compra) AS ganancia
        FROM detalle_venta d
        JOIN productos p ON p.id_producto = d.id_producto
       GROUP BY d.id_venta) g ON g.id_venta = v.id_venta
WHERE v.estado = 'PAGADA'
GROUP BY TRUNC(v.fecha_venta);

CREATE OR REPLACE VIEW vw_ingresos_mensuales AS
SELECT TO_CHAR(v.fecha_venta, 'YYYY-MM') AS mes,
       COUNT(*)                          AS num_ventas,
       SUM(v.total)                      AS ingresos,
       SUM(g.ganancia) - SUM(v.descuento) AS ganancia_bruta
FROM ventas v
JOIN (SELECT d.id_venta,
             SUM(d.subtotal_linea - d.cantidad * p.precio_compra) AS ganancia
        FROM detalle_venta d
        JOIN productos p ON p.id_producto = d.id_producto
       GROUP BY d.id_venta) g ON g.id_venta = v.id_venta
WHERE v.estado = 'PAGADA'
GROUP BY TO_CHAR(v.fecha_venta, 'YYYY-MM');

CREATE OR REPLACE VIEW vw_ganancia_por_producto AS
SELECT p.id_producto,
       p.codigo_sku,
       p.nombre,
       p.precio_compra,
       p.precio_unitario,
       p.precio_unitario - p.precio_compra AS ganancia_unitaria,
       NVL(SUM(x.cantidad), 0)             AS unidades_vendidas,
       NVL(SUM(x.cantidad * (x.precio_unitario - p.precio_compra)), 0) AS ganancia_total
FROM productos p
LEFT JOIN (SELECT d.id_producto, d.cantidad, d.precio_unitario
             FROM detalle_venta d
             JOIN ventas v ON v.id_venta = d.id_venta
            WHERE v.estado = 'PAGADA') x
       ON x.id_producto = p.id_producto
GROUP BY p.id_producto, p.codigo_sku, p.nombre, p.precio_compra, p.precio_unitario;

CREATE OR REPLACE VIEW vw_historial_compras_cliente AS
SELECT c.id_cliente,
       c.nombre_completo AS cliente,
       v.id_venta,
       f.numero_factura,
       v.fecha_venta,
       p.nombre          AS producto,
       d.cantidad,
       d.subtotal_linea,
       v.total,
       v.estado
FROM clientes c
JOIN ventas v        ON v.id_cliente  = c.id_cliente
JOIN detalle_venta d ON d.id_venta    = v.id_venta
JOIN productos p     ON p.id_producto = d.id_producto
LEFT JOIN facturas f ON f.id_venta    = v.id_venta;

-- =====================================================================
-- 8. PAQUETE PKG_SESION
--    Guarda en memoria "quien esta operando" para que los triggers de
--    auditoria sepan que empleado hizo el cambio. Cada procedimiento
--    de PKG_PATITAS lo establece al inicio con el empleado que llama.
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_sesion AS
  PROCEDURE set_empleado(p_id_empleado IN NUMBER);
  FUNCTION  get_empleado RETURN NUMBER;
  PROCEDURE auditar(p_evento      IN VARCHAR2,
                    p_tabla       IN VARCHAR2,
                    p_id_registro IN NUMBER,
                    p_detalle     IN VARCHAR2);
END pkg_sesion;
/

CREATE OR REPLACE PACKAGE BODY pkg_sesion AS
  g_id_empleado NUMBER;

  PROCEDURE set_empleado(p_id_empleado IN NUMBER) IS
  BEGIN
    g_id_empleado := p_id_empleado;
  END set_empleado;

  FUNCTION get_empleado RETURN NUMBER IS
  BEGIN
    RETURN g_id_empleado;
  END get_empleado;

  -- Inserta en la misma transaccion: si la operacion se revierte, la
  -- auditoria de esa operacion tambien (solo queda lo que se confirma).
  PROCEDURE auditar(p_evento      IN VARCHAR2,
                    p_tabla       IN VARCHAR2,
                    p_id_registro IN NUMBER,
                    p_detalle     IN VARCHAR2) IS
  BEGIN
    INSERT INTO auditoria (id_auditoria, fecha, id_empleado, evento,
                           tabla_afectada, id_registro, detalle)
    VALUES (seq_auditoria.NEXTVAL, SYSDATE, g_id_empleado, p_evento,
            p_tabla, p_id_registro, SUBSTR(p_detalle, 1, 500));
  END auditar;
END pkg_sesion;
/

-- =====================================================================
-- 9. PAQUETE PKG_PATITAS - logica de negocio (especificacion)
-- =====================================================================
CREATE OR REPLACE PACKAGE pkg_patitas AS
  c_tasa_iva CONSTANT NUMBER := 0.19;   -- IVA por defecto (se suma al subtotal)

  ---------------------------------------------------------------- FUNCIONES
  FUNCTION fn_stock_actual(p_id_producto IN NUMBER) RETURN NUMBER;
  FUNCTION fn_calcular_impuestos(p_subtotal  IN NUMBER,
                                 p_descuento IN NUMBER,
                                 p_tasa      IN NUMBER DEFAULT c_tasa_iva) RETURN NUMBER;
  FUNCTION fn_calcular_total_venta(p_subtotal  IN NUMBER,
                                   p_descuento IN NUMBER,
                                   p_tasa      IN NUMBER DEFAULT c_tasa_iva) RETURN NUMBER;
  FUNCTION fn_total_ventas_cajero_en_caja(p_id_empleado IN NUMBER,
                                          p_id_caja     IN NUMBER,
                                          p_metodo      IN VARCHAR2 DEFAULT NULL) RETURN NUMBER;
  FUNCTION fn_siguiente_numero_factura RETURN VARCHAR2;

  ----------------------------------------------------- AUTENTICACION (RF01)
  -- Paso 1: devuelve el hash para que Python lo compare con bcrypt.
  PROCEDURE sp_login(p_usuario     IN  VARCHAR2,
                     p_id_empleado OUT NUMBER,
                     p_nombre      OUT VARCHAR2,
                     p_rol         OUT VARCHAR2,
                     p_clave_hash  OUT VARCHAR2);
  -- Paso 2: si la clave es correcta, registra ultimo acceso y auditoria.
  PROCEDURE sp_registrar_acceso(p_id_empleado IN NUMBER);

  ------------------------------------------------------------ USUARIOS (RF02)
  PROCEDURE sp_crear_usuario(p_id_actor IN NUMBER, p_documento IN VARCHAR2,
                             p_nombre IN VARCHAR2, p_rol IN VARCHAR2,
                             p_usuario IN VARCHAR2, p_clave_hash IN VARCHAR2,
                             p_id_empleado OUT NUMBER);
  PROCEDURE sp_editar_usuario(p_id_actor IN NUMBER, p_id_empleado IN NUMBER,
                              p_nombre IN VARCHAR2, p_rol IN VARCHAR2,
                              p_clave_hash IN VARCHAR2 DEFAULT NULL);
  PROCEDURE sp_cambiar_estado_usuario(p_id_actor IN NUMBER, p_id_empleado IN NUMBER,
                                      p_estado IN VARCHAR2);

  ----------------------------------------------------- CLIENTES (RF03)
  PROCEDURE sp_crear_cliente(p_id_actor IN NUMBER, p_documento IN VARCHAR2,
                             p_nombre IN VARCHAR2, p_telefono IN VARCHAR2,
                             p_correo IN VARCHAR2, p_direccion IN VARCHAR2,
                             p_id_cliente OUT NUMBER);
  PROCEDURE sp_editar_cliente(p_id_actor IN NUMBER, p_id_cliente IN NUMBER,
                              p_nombre IN VARCHAR2, p_telefono IN VARCHAR2,
                              p_correo IN VARCHAR2, p_direccion IN VARCHAR2);
  PROCEDURE sp_buscar_clientes(p_texto IN VARCHAR2, p_resultado OUT SYS_REFCURSOR);
  PROCEDURE sp_crear_mascota(p_id_actor IN NUMBER, p_id_cliente IN NUMBER,
                             p_nombre IN VARCHAR2, p_especie IN VARCHAR2,
                             p_raza IN VARCHAR2, p_fecha_nacimiento IN DATE,
                             p_id_mascota OUT NUMBER);
  PROCEDURE sp_editar_mascota(p_id_actor IN NUMBER, p_id_mascota IN NUMBER,
                              p_nombre IN VARCHAR2, p_especie IN VARCHAR2,
                              p_raza IN VARCHAR2, p_fecha_nacimiento IN DATE);

  ------------------------------------------- CATEGORIAS Y PRODUCTOS (RF04)
  PROCEDURE sp_crear_categoria(p_id_actor IN NUMBER, p_nombre IN VARCHAR2,
                               p_id_categoria OUT NUMBER);
  PROCEDURE sp_editar_categoria(p_id_actor IN NUMBER, p_id_categoria IN NUMBER,
                                p_nombre IN VARCHAR2);
  PROCEDURE sp_crear_producto(p_id_actor IN NUMBER, p_id_categoria IN NUMBER,
                              p_codigo_sku IN VARCHAR2, p_nombre IN VARCHAR2,
                              p_descripcion IN VARCHAR2, p_presentacion IN VARCHAR2,
                              p_precio_compra IN NUMBER, p_precio_unitario IN NUMBER,
                              p_stock_inicial IN NUMBER, p_stock_minimo IN NUMBER,
                              p_fecha_vencimiento IN DATE, p_id_producto OUT NUMBER);
  PROCEDURE sp_editar_producto(p_id_actor IN NUMBER, p_id_producto IN NUMBER,
                               p_id_categoria IN NUMBER, p_nombre IN VARCHAR2,
                               p_descripcion IN VARCHAR2, p_presentacion IN VARCHAR2,
                               p_precio_compra IN NUMBER, p_precio_unitario IN NUMBER,
                               p_stock_minimo IN NUMBER, p_fecha_vencimiento IN DATE);
  -- Eliminacion logica: p_estado = 'INACTIVO' (o 'ACTIVO' para reactivar).
  PROCEDURE sp_cambiar_estado_producto(p_id_actor IN NUMBER, p_id_producto IN NUMBER,
                                       p_estado IN VARCHAR2);
  PROCEDURE sp_buscar_productos(p_texto IN VARCHAR2, p_resultado OUT SYS_REFCURSOR,
                                p_solo_activos IN NUMBER DEFAULT 1);

  ------------------------------------------------------ INVENTARIO (RF05)
  PROCEDURE sp_registrar_entrada_inventario(p_id_actor IN NUMBER, p_id_producto IN NUMBER,
                                            p_cantidad IN NUMBER, p_motivo IN VARCHAR2,
                                            p_observacion IN VARCHAR2 DEFAULT NULL);
  -- p_cantidad_delta con signo. p_motivo = 'PERDIDA' (delta negativo)
  -- o 'AJUSTE' (delta positivo o negativo).
  PROCEDURE sp_ajuste_inventario(p_id_actor IN NUMBER, p_id_producto IN NUMBER,
                                 p_cantidad_delta IN NUMBER, p_motivo IN VARCHAR2,
                                 p_observacion IN VARCHAR2 DEFAULT NULL);

  ------------------------------------------------------------ CAJA (RF11, RF12)
  PROCEDURE sp_abrir_caja(p_id_empleado IN NUMBER, p_monto_inicial IN NUMBER,
                          p_id_caja OUT NUMBER);
  PROCEDURE sp_cerrar_caja(p_id_empleado IN NUMBER, p_id_caja IN NUMBER,
                           p_monto_final_contado IN NUMBER);

  ----------------------------------------- VENTAS Y FACTURACION (RF07-RF10)
  PROCEDURE sp_registrar_venta(p_id_cliente     IN  NUMBER,
                               p_id_empleado    IN  NUMBER,
                               p_metodo_pago    IN  VARCHAR2,
                               p_detalle        IN  t_linea_venta_tab,
                               p_id_venta       OUT NUMBER,
                               p_numero_factura OUT VARCHAR2,
                               p_descuento      IN  NUMBER DEFAULT 0,
                               p_pagos          IN  t_pago_venta_tab DEFAULT NULL,
                               p_tasa_impuesto  IN  NUMBER DEFAULT c_tasa_iva);
  PROCEDURE sp_anular_factura(p_id_actor IN NUMBER, p_id_factura IN NUMBER,
                              p_motivo IN VARCHAR2);

  ------------------------------------- REPORTES CON CURSORES (DBMS_OUTPUT)
  PROCEDURE sp_reporte_ventas_por_cajero(p_desde IN DATE DEFAULT TRUNC(SYSDATE, 'MM'),
                                         p_hasta IN DATE DEFAULT SYSDATE);
  PROCEDURE sp_reporte_bajo_stock;
END pkg_patitas;
/

-- =====================================================================
-- 10. PAQUETE PKG_PATITAS - cuerpo
-- =====================================================================
CREATE OR REPLACE PACKAGE BODY pkg_patitas AS

  e_fk_no_existe EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_fk_no_existe, -2291);   -- ORA-02291: llave padre no existe

  -------------------------------------------------------------------
  -- Utilidades privadas
  -------------------------------------------------------------------
  -- Devuelve el rol de un empleado ACTIVO (o lanza error).
  FUNCTION fn_rol_activo(p_id_empleado IN NUMBER) RETURN VARCHAR2 IS
    v_rol    empleados.rol%TYPE;
    v_estado empleados.estado%TYPE;
  BEGIN
    SELECT rol, estado INTO v_rol, v_estado
      FROM empleados WHERE id_empleado = p_id_empleado;
    IF v_estado <> 'ACTIVO' THEN
      RAISE_APPLICATION_ERROR(-20002, 'El usuario esta inactivo.');
    END IF;
    RETURN v_rol;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003, 'El empleado no existe.');
  END fn_rol_activo;

  -- Control de acceso por rol en la propia base de datos + deja
  -- registrado quien opera (para los triggers de auditoria).
  PROCEDURE pr_exigir_rol(p_id_empleado IN NUMBER,
                          p_rol1        IN VARCHAR2,
                          p_rol2        IN VARCHAR2 DEFAULT NULL) IS
    v_rol VARCHAR2(20);
  BEGIN
    v_rol := fn_rol_activo(p_id_empleado);
    IF v_rol NOT IN (p_rol1, NVL(p_rol2, p_rol1)) THEN
      RAISE_APPLICATION_ERROR(-20004,
        'Permiso denegado: el rol ' || v_rol || ' no puede realizar esta operacion.');
    END IF;
    pkg_sesion.set_empleado(p_id_empleado);
  END pr_exigir_rol;

  -- Unica rutina que modifica el stock. Bloquea la fila, valida que no
  -- quede negativo, actualiza el producto y registra el movimiento.
  -- p_delta > 0 suma stock; p_delta < 0 lo resta.
  PROCEDURE pr_mover_stock(p_id_producto IN NUMBER,
                           p_tipo        IN VARCHAR2,
                           p_motivo      IN VARCHAR2,
                           p_delta       IN NUMBER,
                           p_id_empleado IN NUMBER,
                           p_id_venta    IN NUMBER DEFAULT NULL,
                           p_observacion IN VARCHAR2 DEFAULT NULL) IS
    v_anterior NUMBER;
    v_nuevo    NUMBER;
    v_nombre   productos.nombre%TYPE;
  BEGIN
    BEGIN
      SELECT stock, nombre INTO v_anterior, v_nombre
        FROM productos
       WHERE id_producto = p_id_producto
         FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20008, 'El producto ' || p_id_producto || ' no existe.');
    END;

    v_nuevo := v_anterior + p_delta;
    IF v_nuevo < 0 THEN
      RAISE_APPLICATION_ERROR(-20010,
        'Stock insuficiente para "' || v_nombre || '": disponible ' || v_anterior ||
        ', movimiento ' || p_delta || '. El inventario no puede quedar negativo.');
    END IF;

    UPDATE productos SET stock = v_nuevo WHERE id_producto = p_id_producto;

    INSERT INTO movimientos_inventario
      (id_movimiento, id_producto, tipo, motivo, cantidad, stock_anterior,
       stock_nuevo, fecha, id_empleado, id_venta, observacion)
    VALUES
      (seq_movimientos.NEXTVAL, p_id_producto, p_tipo, p_motivo, ABS(p_delta),
       v_anterior, v_nuevo, SYSDATE, p_id_empleado, p_id_venta, p_observacion);
  END pr_mover_stock;

  -------------------------------------------------------------------
  -- FUNCIONES PUBLICAS
  -------------------------------------------------------------------
  FUNCTION fn_stock_actual(p_id_producto IN NUMBER) RETURN NUMBER IS
    v_stock NUMBER;
  BEGIN
    SELECT stock INTO v_stock FROM productos WHERE id_producto = p_id_producto;
    RETURN v_stock;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20008, 'El producto ' || p_id_producto || ' no existe.');
  END fn_stock_actual;

  FUNCTION fn_calcular_impuestos(p_subtotal  IN NUMBER,
                                 p_descuento IN NUMBER,
                                 p_tasa      IN NUMBER DEFAULT c_tasa_iva) RETURN NUMBER IS
  BEGIN
    RETURN ROUND((p_subtotal - NVL(p_descuento, 0)) * NVL(p_tasa, 0), 2);
  END fn_calcular_impuestos;

  FUNCTION fn_calcular_total_venta(p_subtotal  IN NUMBER,
                                   p_descuento IN NUMBER,
                                   p_tasa      IN NUMBER DEFAULT c_tasa_iva) RETURN NUMBER IS
  BEGIN
    RETURN p_subtotal - NVL(p_descuento, 0)
           + fn_calcular_impuestos(p_subtotal, p_descuento, p_tasa);
  END fn_calcular_total_venta;

  -- Suma de pagos recibidos en una caja por un cajero (ventas PAGADA).
  -- Si p_metodo es NULL suma todos los metodos.
  FUNCTION fn_total_ventas_cajero_en_caja(p_id_empleado IN NUMBER,
                                          p_id_caja     IN NUMBER,
                                          p_metodo      IN VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
    v_total NUMBER;
  BEGIN
    SELECT NVL(SUM(pv.monto), 0)
      INTO v_total
      FROM pagos_venta pv
      JOIN ventas ve ON ve.id_venta = pv.id_venta
     WHERE ve.id_caja     = p_id_caja
       AND ve.id_empleado = p_id_empleado
       AND ve.estado      = 'PAGADA'
       AND (p_metodo IS NULL OR pv.metodo = p_metodo);
    RETURN v_total;
  END fn_total_ventas_cajero_en_caja;

  FUNCTION fn_siguiente_numero_factura RETURN VARCHAR2 IS
    v_n NUMBER;
  BEGIN
    SELECT seq_numero_factura.NEXTVAL INTO v_n FROM dual;
    RETURN 'FAC-' || TO_CHAR(SYSDATE, 'YYYY') || '-' || LPAD(v_n, 6, '0');
  END fn_siguiente_numero_factura;

  -------------------------------------------------------------------
  -- AUTENTICACION
  -------------------------------------------------------------------
  PROCEDURE sp_login(p_usuario     IN  VARCHAR2,
                     p_id_empleado OUT NUMBER,
                     p_nombre      OUT VARCHAR2,
                     p_rol         OUT VARCHAR2,
                     p_clave_hash  OUT VARCHAR2) IS
    v_estado empleados.estado%TYPE;
  BEGIN
    SELECT id_empleado, nombre_completo, rol, clave_hash, estado
      INTO p_id_empleado, p_nombre, p_rol, p_clave_hash, v_estado
      FROM empleados
     WHERE usuario = p_usuario;

    IF v_estado <> 'ACTIVO' THEN
      RAISE_APPLICATION_ERROR(-20002, 'El usuario esta inactivo. Contacte al administrador.');
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      -- Mensaje generico: no revela si el usuario existe o no.
      RAISE_APPLICATION_ERROR(-20005, 'Usuario o contrasena incorrectos.');
  END sp_login;

  PROCEDURE sp_registrar_acceso(p_id_empleado IN NUMBER) IS
  BEGIN
    pkg_sesion.set_empleado(p_id_empleado);
    UPDATE empleados SET ultimo_acceso = SYSDATE WHERE id_empleado = p_id_empleado;
    pkg_sesion.auditar('INICIO_SESION', 'EMPLEADOS', p_id_empleado, 'Inicio de sesion');
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_registrar_acceso;

  -------------------------------------------------------------------
  -- USUARIOS (solo ADMINISTRADOR)
  -------------------------------------------------------------------
  PROCEDURE sp_crear_usuario(p_id_actor IN NUMBER, p_documento IN VARCHAR2,
                             p_nombre IN VARCHAR2, p_rol IN VARCHAR2,
                             p_usuario IN VARCHAR2, p_clave_hash IN VARCHAR2,
                             p_id_empleado OUT NUMBER) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR');
    INSERT INTO empleados (id_empleado, documento, nombre_completo, rol, usuario,
                           clave_hash, estado)
    VALUES (seq_empleados.NEXTVAL, p_documento, p_nombre, p_rol, p_usuario,
            p_clave_hash, 'ACTIVO')
    RETURNING id_empleado INTO p_id_empleado;
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20007, 'Ya existe un usuario con ese documento o nombre de usuario.');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_crear_usuario;

  PROCEDURE sp_editar_usuario(p_id_actor IN NUMBER, p_id_empleado IN NUMBER,
                              p_nombre IN VARCHAR2, p_rol IN VARCHAR2,
                              p_clave_hash IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR');
    UPDATE empleados
       SET nombre_completo = p_nombre,
           rol             = p_rol,
           clave_hash      = NVL(p_clave_hash, clave_hash)
     WHERE id_empleado = p_id_empleado;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20008, 'El usuario no existe.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_editar_usuario;

  PROCEDURE sp_cambiar_estado_usuario(p_id_actor IN NUMBER, p_id_empleado IN NUMBER,
                                      p_estado IN VARCHAR2) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR');
    IF p_estado NOT IN ('ACTIVO', 'INACTIVO') THEN
      RAISE_APPLICATION_ERROR(-20009, 'Estado invalido. Use ACTIVO o INACTIVO.');
    END IF;
    IF p_id_actor = p_id_empleado AND p_estado = 'INACTIVO' THEN
      RAISE_APPLICATION_ERROR(-20009, 'No puede desactivar su propio usuario.');
    END IF;
    UPDATE empleados SET estado = p_estado WHERE id_empleado = p_id_empleado;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20008, 'El usuario no existe.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_cambiar_estado_usuario;

  -------------------------------------------------------------------
  -- CLIENTES Y MASCOTAS (ADMINISTRADOR y CAJERO)
  -------------------------------------------------------------------
  PROCEDURE sp_crear_cliente(p_id_actor IN NUMBER, p_documento IN VARCHAR2,
                             p_nombre IN VARCHAR2, p_telefono IN VARCHAR2,
                             p_correo IN VARCHAR2, p_direccion IN VARCHAR2,
                             p_id_cliente OUT NUMBER) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR', 'CAJERO');
    INSERT INTO clientes (id_cliente, documento, nombre_completo, telefono, correo, direccion)
    VALUES (seq_clientes.NEXTVAL, p_documento, p_nombre, p_telefono, p_correo, p_direccion)
    RETURNING id_cliente INTO p_id_cliente;
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20007, 'Ya existe un cliente con ese documento o correo.');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_crear_cliente;

  PROCEDURE sp_editar_cliente(p_id_actor IN NUMBER, p_id_cliente IN NUMBER,
                              p_nombre IN VARCHAR2, p_telefono IN VARCHAR2,
                              p_correo IN VARCHAR2, p_direccion IN VARCHAR2) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR', 'CAJERO');
    UPDATE clientes
       SET nombre_completo = p_nombre, telefono = p_telefono,
           correo = p_correo, direccion = p_direccion
     WHERE id_cliente = p_id_cliente;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20008, 'El cliente no existe.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20007, 'Ese correo ya pertenece a otro cliente.');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_editar_cliente;

  -- Busca por documento o por nombre (parcial, sin distinguir mayusculas).
  PROCEDURE sp_buscar_clientes(p_texto IN VARCHAR2, p_resultado OUT SYS_REFCURSOR) IS
  BEGIN
    OPEN p_resultado FOR
      SELECT id_cliente, documento, nombre_completo, telefono, correo, direccion
        FROM clientes
       WHERE documento LIKE '%' || p_texto || '%'
          OR UPPER(nombre_completo) LIKE '%' || UPPER(p_texto) || '%'
       ORDER BY nombre_completo;
  END sp_buscar_clientes;

  PROCEDURE sp_crear_mascota(p_id_actor IN NUMBER, p_id_cliente IN NUMBER,
                             p_nombre IN VARCHAR2, p_especie IN VARCHAR2,
                             p_raza IN VARCHAR2, p_fecha_nacimiento IN DATE,
                             p_id_mascota OUT NUMBER) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR', 'CAJERO');
    INSERT INTO mascotas (id_mascota, id_cliente, nombre, especie, raza, fecha_nacimiento)
    VALUES (seq_mascotas.NEXTVAL, p_id_cliente, p_nombre, p_especie, p_raza, p_fecha_nacimiento)
    RETURNING id_mascota INTO p_id_mascota;
    COMMIT;
  EXCEPTION
    WHEN e_fk_no_existe THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20012, 'El cliente indicado no existe.');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_crear_mascota;

  PROCEDURE sp_editar_mascota(p_id_actor IN NUMBER, p_id_mascota IN NUMBER,
                              p_nombre IN VARCHAR2, p_especie IN VARCHAR2,
                              p_raza IN VARCHAR2, p_fecha_nacimiento IN DATE) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR', 'CAJERO');
    UPDATE mascotas
       SET nombre = p_nombre, especie = p_especie, raza = p_raza,
           fecha_nacimiento = p_fecha_nacimiento
     WHERE id_mascota = p_id_mascota;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20008, 'La mascota no existe.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_editar_mascota;

  -------------------------------------------------------------------
  -- CATEGORIAS Y PRODUCTOS (solo ADMINISTRADOR)
  -------------------------------------------------------------------
  PROCEDURE sp_crear_categoria(p_id_actor IN NUMBER, p_nombre IN VARCHAR2,
                               p_id_categoria OUT NUMBER) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR');
    INSERT INTO categorias (id_categoria, nombre)
    VALUES (seq_categorias.NEXTVAL, p_nombre)
    RETURNING id_categoria INTO p_id_categoria;
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20007, 'Ya existe una categoria con ese nombre.');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_crear_categoria;

  PROCEDURE sp_editar_categoria(p_id_actor IN NUMBER, p_id_categoria IN NUMBER,
                                p_nombre IN VARCHAR2) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR');
    UPDATE categorias SET nombre = p_nombre WHERE id_categoria = p_id_categoria;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20008, 'La categoria no existe.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20007, 'Ya existe una categoria con ese nombre.');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_editar_categoria;

  -- El producto se crea con stock 0; si hay stock inicial se registra como
  -- ENTRADA/COMPRA para que el kardex quede completo desde el primer dia.
  PROCEDURE sp_crear_producto(p_id_actor IN NUMBER, p_id_categoria IN NUMBER,
                              p_codigo_sku IN VARCHAR2, p_nombre IN VARCHAR2,
                              p_descripcion IN VARCHAR2, p_presentacion IN VARCHAR2,
                              p_precio_compra IN NUMBER, p_precio_unitario IN NUMBER,
                              p_stock_inicial IN NUMBER, p_stock_minimo IN NUMBER,
                              p_fecha_vencimiento IN DATE, p_id_producto OUT NUMBER) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR');
    IF p_precio_unitario <= p_precio_compra THEN
      RAISE_APPLICATION_ERROR(-20011, 'El precio de venta debe ser mayor al precio de compra.');
    END IF;
    IF NVL(p_stock_inicial, 0) < 0 THEN
      RAISE_APPLICATION_ERROR(-20010, 'El stock inicial no puede ser negativo.');
    END IF;

    INSERT INTO productos (id_producto, id_categoria, codigo_sku, nombre, descripcion,
                           presentacion, precio_compra, precio_unitario, stock,
                           stock_minimo, fecha_vencimiento, estado)
    VALUES (seq_productos.NEXTVAL, p_id_categoria, p_codigo_sku, p_nombre, p_descripcion,
            p_presentacion, p_precio_compra, p_precio_unitario, 0,
            NVL(p_stock_minimo, 5), p_fecha_vencimiento, 'ACTIVO')
    RETURNING id_producto INTO p_id_producto;

    IF NVL(p_stock_inicial, 0) > 0 THEN
      pr_mover_stock(p_id_producto, 'ENTRADA', 'COMPRA', p_stock_inicial,
                     p_id_actor, NULL, 'Stock inicial');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20007, 'Ya existe un producto con ese codigo SKU.');
    WHEN e_fk_no_existe THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20012, 'La categoria indicada no existe.');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_crear_producto;

  PROCEDURE sp_editar_producto(p_id_actor IN NUMBER, p_id_producto IN NUMBER,
                               p_id_categoria IN NUMBER, p_nombre IN VARCHAR2,
                               p_descripcion IN VARCHAR2, p_presentacion IN VARCHAR2,
                               p_precio_compra IN NUMBER, p_precio_unitario IN NUMBER,
                               p_stock_minimo IN NUMBER, p_fecha_vencimiento IN DATE) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR');
    IF p_precio_unitario <= p_precio_compra THEN
      RAISE_APPLICATION_ERROR(-20011, 'El precio de venta debe ser mayor al precio de compra.');
    END IF;
    UPDATE productos
       SET id_categoria = p_id_categoria, nombre = p_nombre, descripcion = p_descripcion,
           presentacion = p_presentacion, precio_compra = p_precio_compra,
           precio_unitario = p_precio_unitario, stock_minimo = p_stock_minimo,
           fecha_vencimiento = p_fecha_vencimiento
     WHERE id_producto = p_id_producto;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20008, 'El producto no existe.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN e_fk_no_existe THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20012, 'La categoria indicada no existe.');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_editar_producto;

  PROCEDURE sp_cambiar_estado_producto(p_id_actor IN NUMBER, p_id_producto IN NUMBER,
                                       p_estado IN VARCHAR2) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR');
    IF p_estado NOT IN ('ACTIVO', 'INACTIVO') THEN
      RAISE_APPLICATION_ERROR(-20009, 'Estado invalido. Use ACTIVO o INACTIVO.');
    END IF;
    UPDATE productos SET estado = p_estado WHERE id_producto = p_id_producto;
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20008, 'El producto no existe.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_cambiar_estado_producto;

  PROCEDURE sp_buscar_productos(p_texto IN VARCHAR2, p_resultado OUT SYS_REFCURSOR,
                                p_solo_activos IN NUMBER DEFAULT 1) IS
  BEGIN
    OPEN p_resultado FOR
      SELECT id_producto, codigo_sku, nombre, presentacion, precio_unitario,
             stock, stock_minimo, estado
        FROM productos
       WHERE (UPPER(codigo_sku) LIKE '%' || UPPER(p_texto) || '%'
           OR UPPER(nombre)     LIKE '%' || UPPER(p_texto) || '%')
         AND (p_solo_activos = 0 OR estado = 'ACTIVO')
       ORDER BY nombre;
  END sp_buscar_productos;

  -------------------------------------------------------------------
  -- INVENTARIO (solo ADMINISTRADOR)
  -------------------------------------------------------------------
  PROCEDURE sp_registrar_entrada_inventario(p_id_actor IN NUMBER, p_id_producto IN NUMBER,
                                            p_cantidad IN NUMBER, p_motivo IN VARCHAR2,
                                            p_observacion IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR');
    IF p_cantidad IS NULL OR p_cantidad <= 0 OR p_cantidad <> TRUNC(p_cantidad) THEN
      RAISE_APPLICATION_ERROR(-20009, 'La cantidad debe ser un entero mayor que cero.');
    END IF;
    IF p_motivo NOT IN ('COMPRA', 'DEVOLUCION') THEN
      RAISE_APPLICATION_ERROR(-20009, 'Motivo de entrada invalido. Use COMPRA o DEVOLUCION.');
    END IF;
    pr_mover_stock(p_id_producto, 'ENTRADA', p_motivo, p_cantidad, p_id_actor, NULL, p_observacion);
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_registrar_entrada_inventario;

  PROCEDURE sp_ajuste_inventario(p_id_actor IN NUMBER, p_id_producto IN NUMBER,
                                 p_cantidad_delta IN NUMBER, p_motivo IN VARCHAR2,
                                 p_observacion IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR');
    IF p_cantidad_delta IS NULL OR p_cantidad_delta = 0
       OR p_cantidad_delta <> TRUNC(p_cantidad_delta) THEN
      RAISE_APPLICATION_ERROR(-20009, 'La cantidad debe ser un entero distinto de cero.');
    END IF;
    IF p_motivo = 'PERDIDA' THEN
      IF p_cantidad_delta > 0 THEN
        RAISE_APPLICATION_ERROR(-20009, 'Una perdida debe registrarse con cantidad negativa.');
      END IF;
      pr_mover_stock(p_id_producto, 'SALIDA', 'PERDIDA', p_cantidad_delta, p_id_actor, NULL, p_observacion);
    ELSIF p_motivo = 'AJUSTE' THEN
      pr_mover_stock(p_id_producto, 'AJUSTE', 'AJUSTE', p_cantidad_delta, p_id_actor, NULL, p_observacion);
    ELSE
      RAISE_APPLICATION_ERROR(-20009, 'Motivo invalido. Use PERDIDA o AJUSTE.');
    END IF;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_ajuste_inventario;

  -------------------------------------------------------------------
  -- CAJA
  -------------------------------------------------------------------
  PROCEDURE sp_abrir_caja(p_id_empleado IN NUMBER, p_monto_inicial IN NUMBER,
                          p_id_caja OUT NUMBER) IS
  BEGIN
    pr_exigir_rol(p_id_empleado, 'CAJERO', 'ADMINISTRADOR');
    IF p_monto_inicial IS NULL OR p_monto_inicial < 0 THEN
      RAISE_APPLICATION_ERROR(-20009, 'El monto inicial no puede ser negativo.');
    END IF;
    INSERT INTO cajas (id_caja, id_empleado, fecha_apertura, monto_inicial, estado)
    VALUES (seq_cajas.NEXTVAL, p_id_empleado, SYSDATE, p_monto_inicial, 'ABIERTA')
    RETURNING id_caja INTO p_id_caja;
    pkg_sesion.auditar('APERTURA_CAJA', 'CAJAS', p_id_caja,
                       'Apertura con monto inicial ' || p_monto_inicial);
    COMMIT;
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20020, 'Ya tiene una caja abierta. Debe cerrarla antes de abrir otra.');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_abrir_caja;

  PROCEDURE sp_cerrar_caja(p_id_empleado IN NUMBER, p_id_caja IN NUMBER,
                           p_monto_final_contado IN NUMBER) IS
    v_rol       VARCHAR2(20);
    v_caja      cajas%ROWTYPE;
    v_efectivo  NUMBER;
    v_tarjeta   NUMBER;
    v_transf    NUMBER;
    v_total     NUMBER;
    v_esperado  NUMBER;
  BEGIN
    pr_exigir_rol(p_id_empleado, 'CAJERO', 'ADMINISTRADOR');
    v_rol := fn_rol_activo(p_id_empleado);
    IF p_monto_final_contado IS NULL OR p_monto_final_contado < 0 THEN
      RAISE_APPLICATION_ERROR(-20009, 'El monto contado no puede ser negativo.');
    END IF;

    BEGIN
      SELECT * INTO v_caja FROM cajas WHERE id_caja = p_id_caja FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20021, 'La caja indicada no existe.');
    END;
    IF v_caja.estado = 'CERRADA' THEN
      RAISE_APPLICATION_ERROR(-20022, 'La caja ya esta cerrada.');
    END IF;
    IF v_caja.id_empleado <> p_id_empleado AND v_rol <> 'ADMINISTRADOR' THEN
      RAISE_APPLICATION_ERROR(-20023, 'Solo el cajero titular o un administrador puede cerrar esta caja.');
    END IF;

    v_efectivo := fn_total_ventas_cajero_en_caja(v_caja.id_empleado, p_id_caja, 'EFECTIVO');
    v_tarjeta  := fn_total_ventas_cajero_en_caja(v_caja.id_empleado, p_id_caja, 'TARJETA');
    v_transf   := fn_total_ventas_cajero_en_caja(v_caja.id_empleado, p_id_caja, 'TRANSFERENCIA');
    v_total    := v_efectivo + v_tarjeta + v_transf;
    v_esperado := v_caja.monto_inicial + v_efectivo;   -- efectivo que debe haber en caja

    UPDATE cajas
       SET fecha_cierre         = SYSDATE,
           total_ventas         = v_total,
           ventas_efectivo      = v_efectivo,
           ventas_tarjeta       = v_tarjeta,
           ventas_transferencia = v_transf,
           total_esperado       = v_esperado,
           monto_final_contado  = p_monto_final_contado,
           diferencia           = p_monto_final_contado - v_esperado,
           estado               = 'CERRADA'
     WHERE id_caja = p_id_caja;

    pkg_sesion.auditar('CIERRE_CAJA', 'CAJAS', p_id_caja,
        'Total ventas ' || v_total || ', esperado ' || v_esperado ||
        ', contado ' || p_monto_final_contado ||
        ', diferencia ' || (p_monto_final_contado - v_esperado));
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_cerrar_caja;

  -------------------------------------------------------------------
  -- VENTA (transaccion atomica)
  -- Pasos: 1) validar y bloquear productos  2) calcular totales
  --        3) insertar venta, detalle y pagos  4) descontar stock y
  --        registrar movimientos  5) generar factura.
  -- Cualquier error -> ROLLBACK de TODO.
  -------------------------------------------------------------------
  PROCEDURE sp_registrar_venta(p_id_cliente     IN  NUMBER,
                               p_id_empleado    IN  NUMBER,
                               p_metodo_pago    IN  VARCHAR2,
                               p_detalle        IN  t_linea_venta_tab,
                               p_id_venta       OUT NUMBER,
                               p_numero_factura OUT VARCHAR2,
                               p_descuento      IN  NUMBER DEFAULT 0,
                               p_pagos          IN  t_pago_venta_tab DEFAULT NULL,
                               p_tasa_impuesto  IN  NUMBER DEFAULT c_tasa_iva) IS
    TYPE t_precios IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    v_precios     t_precios;
    v_id_caja     cajas.id_caja%TYPE;
    v_n           NUMBER;
    v_precio      productos.precio_unitario%TYPE;
    v_stock       productos.stock%TYPE;
    v_estado_prod productos.estado%TYPE;
    v_nombre      productos.nombre%TYPE;
    v_subtotal    NUMBER := 0;
    v_descuento   NUMBER := NVL(p_descuento, 0);
    v_impuestos   NUMBER;
    v_total       NUMBER;
    v_suma_pagos  NUMBER := 0;
    v_id_venta    NUMBER;
  BEGIN
    pr_exigir_rol(p_id_empleado, 'CAJERO', 'ADMINISTRADOR');

    IF p_metodo_pago IS NULL OR p_metodo_pago NOT IN ('EFECTIVO', 'TARJETA', 'TRANSFERENCIA', 'MIXTO') THEN
      RAISE_APPLICATION_ERROR(-20030, 'Metodo de pago invalido.');
    END IF;
    IF p_detalle IS NULL OR p_detalle.COUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20031, 'La venta debe tener al menos un producto.');
    END IF;
    IF v_descuento < 0 THEN
      RAISE_APPLICATION_ERROR(-20030, 'El descuento no puede ser negativo.');
    END IF;

    -- El cajero debe tener una caja abierta (flujo RF07 paso 1).
    BEGIN
      SELECT id_caja INTO v_id_caja
        FROM cajas
       WHERE id_empleado = p_id_empleado AND estado = 'ABIERTA';
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20032, 'Debe abrir caja antes de registrar ventas.');
    END;

    SELECT COUNT(*) INTO v_n FROM clientes WHERE id_cliente = p_id_cliente;
    IF v_n = 0 THEN
      RAISE_APPLICATION_ERROR(-20012, 'El cliente indicado no existe.');
    END IF;

    -- Paso 1: validar cada linea y bloquear el producto (FOR UPDATE).
    FOR i IN 1 .. p_detalle.COUNT LOOP
      IF p_detalle(i).cantidad IS NULL OR p_detalle(i).cantidad <= 0
         OR p_detalle(i).cantidad <> TRUNC(p_detalle(i).cantidad) THEN
        RAISE_APPLICATION_ERROR(-20033, 'La cantidad de cada producto debe ser un entero mayor que cero.');
      END IF;
      BEGIN
        SELECT precio_unitario, stock, estado, nombre
          INTO v_precio, v_stock, v_estado_prod, v_nombre
          FROM productos
         WHERE id_producto = p_detalle(i).id_producto
           FOR UPDATE;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20034, 'El producto con id ' || p_detalle(i).id_producto || ' no existe.');
      END;
      IF v_estado_prod <> 'ACTIVO' THEN
        RAISE_APPLICATION_ERROR(-20034, 'El producto "' || v_nombre || '" esta inactivo.');
      END IF;
      IF v_stock < p_detalle(i).cantidad THEN
        RAISE_APPLICATION_ERROR(-20035,
          'Stock insuficiente para "' || v_nombre || '": disponible ' || v_stock ||
          ', solicitado ' || p_detalle(i).cantidad || '.');
      END IF;
      v_precios(i) := v_precio;
      v_subtotal   := v_subtotal + v_precio * p_detalle(i).cantidad;
    END LOOP;

    -- Paso 2: totales.
    IF v_descuento > v_subtotal THEN
      RAISE_APPLICATION_ERROR(-20030, 'El descuento no puede superar el subtotal.');
    END IF;
    v_impuestos := fn_calcular_impuestos(v_subtotal, v_descuento, p_tasa_impuesto);
    v_total     := v_subtotal - v_descuento + v_impuestos;

    -- Paso 3: encabezado de la venta.
    v_id_venta := seq_ventas.NEXTVAL;
    INSERT INTO ventas (id_venta, id_cliente, id_empleado, id_caja, fecha_venta,
                        metodo_pago, subtotal, descuento, impuestos, total, estado)
    VALUES (v_id_venta, p_id_cliente, p_id_empleado, v_id_caja, SYSDATE,
            p_metodo_pago, v_subtotal, v_descuento, v_impuestos, v_total, 'PAGADA');

    -- Paso 4: detalle, descuento de stock y movimiento de inventario.
    FOR i IN 1 .. p_detalle.COUNT LOOP
      INSERT INTO detalle_venta (id_detalle, id_venta, id_producto, cantidad,
                                 precio_unitario, subtotal_linea)
      VALUES (seq_detalle_venta.NEXTVAL, v_id_venta, p_detalle(i).id_producto,
              p_detalle(i).cantidad, v_precios(i), v_precios(i) * p_detalle(i).cantidad);

      pr_mover_stock(p_detalle(i).id_producto, 'SALIDA', 'VENTA',
                     -p_detalle(i).cantidad, p_id_empleado, v_id_venta, NULL);
    END LOOP;

    -- Pagos (RF10).
    IF p_metodo_pago <> 'MIXTO' THEN
      INSERT INTO pagos_venta (id_pago, id_venta, metodo, monto)
      VALUES (seq_pagos_venta.NEXTVAL, v_id_venta, p_metodo_pago, v_total);
    ELSE
      IF p_pagos IS NULL OR p_pagos.COUNT < 2 THEN
        RAISE_APPLICATION_ERROR(-20036, 'El pago mixto requiere al menos dos pagos.');
      END IF;
      FOR i IN 1 .. p_pagos.COUNT LOOP
        IF p_pagos(i).metodo IS NULL
           OR p_pagos(i).metodo NOT IN ('EFECTIVO', 'TARJETA', 'TRANSFERENCIA')
           OR p_pagos(i).monto IS NULL OR p_pagos(i).monto <= 0 THEN
          RAISE_APPLICATION_ERROR(-20036, 'Pago mixto invalido: revise metodo y monto de cada pago.');
        END IF;
        v_suma_pagos := v_suma_pagos + p_pagos(i).monto;
        INSERT INTO pagos_venta (id_pago, id_venta, metodo, monto)
        VALUES (seq_pagos_venta.NEXTVAL, v_id_venta, p_pagos(i).metodo, p_pagos(i).monto);
      END LOOP;
      IF v_suma_pagos <> v_total THEN
        RAISE_APPLICATION_ERROR(-20036,
          'La suma de los pagos (' || v_suma_pagos || ') no coincide con el total (' || v_total || ').');
      END IF;
    END IF;

    -- Paso 5: factura.
    p_numero_factura := fn_siguiente_numero_factura;
    INSERT INTO facturas (id_factura, numero_factura, id_venta, fecha_emision, estado)
    VALUES (seq_facturas.NEXTVAL, p_numero_factura, v_id_venta, SYSDATE, 'EMITIDA');

    p_id_venta := v_id_venta;
    COMMIT;   -- La auditoria de VENTA la hace el trigger trg_ventas_auditoria.
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      p_id_venta       := NULL;
      p_numero_factura := NULL;
      RAISE;
  END sp_registrar_venta;

  -------------------------------------------------------------------
  -- ANULACION (solo ADMINISTRADOR): marca la factura y la venta como
  -- ANULADA y devuelve las unidades al inventario.
  -------------------------------------------------------------------
  PROCEDURE sp_anular_factura(p_id_actor IN NUMBER, p_id_factura IN NUMBER,
                              p_motivo IN VARCHAR2) IS
    v_id_venta NUMBER;
    v_estado   facturas.estado%TYPE;
    v_numero   facturas.numero_factura%TYPE;
  BEGIN
    pr_exigir_rol(p_id_actor, 'ADMINISTRADOR');
    IF p_motivo IS NULL OR LENGTH(TRIM(p_motivo)) = 0 THEN
      RAISE_APPLICATION_ERROR(-20042, 'Debe indicar el motivo de la anulacion.');
    END IF;

    BEGIN
      SELECT id_venta, estado, numero_factura
        INTO v_id_venta, v_estado, v_numero
        FROM facturas
       WHERE id_factura = p_id_factura
         FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20040, 'La factura indicada no existe.');
    END;
    IF v_estado = 'ANULADA' THEN
      RAISE_APPLICATION_ERROR(-20041, 'La factura ya fue anulada.');
    END IF;

    UPDATE facturas
       SET estado = 'ANULADA', fecha_anulacion = SYSDATE,
           id_empleado_anula = p_id_actor, motivo_anulacion = SUBSTR(p_motivo, 1, 250)
     WHERE id_factura = p_id_factura;

    UPDATE ventas SET estado = 'ANULADA' WHERE id_venta = v_id_venta;

    FOR d IN (SELECT id_producto, cantidad FROM detalle_venta WHERE id_venta = v_id_venta) LOOP
      pr_mover_stock(d.id_producto, 'ENTRADA', 'ANULACION', d.cantidad,
                     p_id_actor, v_id_venta, 'Anulacion de factura ' || v_numero);
    END LOOP;
    COMMIT;   -- La auditoria ANULACION la hace trg_ventas_auditoria.
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END sp_anular_factura;

  -------------------------------------------------------------------
  -- REPORTE 1: cursor EXPLICITO con parametros (ventas por cajero).
  -- Para verlo: SET SERVEROUTPUT ON y luego
  --   EXEC pkg_patitas.sp_reporte_ventas_por_cajero(SYSDATE-60, SYSDATE);
  -------------------------------------------------------------------
  PROCEDURE sp_reporte_ventas_por_cajero(p_desde IN DATE DEFAULT TRUNC(SYSDATE, 'MM'),
                                         p_hasta IN DATE DEFAULT SYSDATE) IS
    CURSOR c_cajeros(cp_desde DATE, cp_hasta DATE) IS
      SELECT e.nombre_completo AS cajero,
             COUNT(v.id_venta) AS num_ventas,
             NVL(SUM(v.total), 0) AS total_vendido
        FROM empleados e
        LEFT JOIN ventas v
               ON v.id_empleado = e.id_empleado
              AND v.estado = 'PAGADA'
              AND v.fecha_venta BETWEEN cp_desde AND cp_hasta
       WHERE e.rol IN ('CAJERO', 'ADMINISTRADOR')
       GROUP BY e.nombre_completo
       ORDER BY 3 DESC;
    v_fila c_cajeros%ROWTYPE;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('VENTAS POR CAJERO  ' || TO_CHAR(p_desde, 'DD/MM/YYYY') ||
                         ' - ' || TO_CHAR(p_hasta, 'DD/MM/YYYY'));
    DBMS_OUTPUT.PUT_LINE(RPAD('Cajero', 30) || RPAD('Ventas', 10) || 'Total');
    OPEN c_cajeros(p_desde, p_hasta);
    LOOP
      FETCH c_cajeros INTO v_fila;
      EXIT WHEN c_cajeros%NOTFOUND;
      DBMS_OUTPUT.PUT_LINE(RPAD(v_fila.cajero, 30) || RPAD(v_fila.num_ventas, 10) ||
                           TO_CHAR(v_fila.total_vendido, 'FM999,999,990.00'));
    END LOOP;
    CLOSE c_cajeros;
  END sp_reporte_ventas_por_cajero;

  -------------------------------------------------------------------
  -- REPORTE 2: BULK COLLECT con LIMIT (productos con bajo stock).
  -------------------------------------------------------------------
  PROCEDURE sp_reporte_bajo_stock IS
    CURSOR c_bajo IS
      SELECT codigo_sku, nombre, stock, stock_minimo
        FROM vw_productos_bajo_stock
       ORDER BY stock;
    TYPE t_bajo IS TABLE OF c_bajo%ROWTYPE;
    v_bajo t_bajo;
  BEGIN
    DBMS_OUTPUT.PUT_LINE('PRODUCTOS CON BAJO STOCK');
    DBMS_OUTPUT.PUT_LINE(RPAD('SKU', 12) || RPAD('Producto', 34) || RPAD('Stock', 8) || 'Minimo');
    OPEN c_bajo;
    LOOP
      FETCH c_bajo BULK COLLECT INTO v_bajo LIMIT 50;
      EXIT WHEN v_bajo.COUNT = 0;
      FOR i IN 1 .. v_bajo.COUNT LOOP
        DBMS_OUTPUT.PUT_LINE(RPAD(v_bajo(i).codigo_sku, 12) || RPAD(v_bajo(i).nombre, 34) ||
                             RPAD(v_bajo(i).stock, 8) || v_bajo(i).stock_minimo);
      END LOOP;
    END LOOP;
    CLOSE c_bajo;
  END sp_reporte_bajo_stock;

END pkg_patitas;
/

-- =====================================================================
-- 11. TRIGGERS
--
-- DISENO ELEGIDO (punto b del enunciado): el stock se modifica SOLO a
-- traves de pkg_patitas.pr_mover_stock, que siempre inserta una fila en
-- MOVIMIENTOS_INVENTARIO. Por eso el trigger AFTER INSERT va sobre
-- MOVIMIENTOS_INVENTARIO (y no sobre DETALLE_VENTA): cubre ventas,
-- anulaciones, compras, perdidas y ajustes con un solo punto de
-- auditoria. DETALLE_VENTA solo es una de las causas del movimiento.
--
-- TABLA MUTANTE: ningun trigger de fila lee la tabla sobre la que esta
-- definido; solo escriben en AUDITORIA o ALERTAS_STOCK (otras tablas).
-- =====================================================================

-- a) Valida reglas de negocio en PRODUCTOS (stock nunca negativo, margen).
CREATE OR REPLACE TRIGGER trg_productos_validar
BEFORE INSERT OR UPDATE ON productos
FOR EACH ROW
BEGIN
  IF :NEW.stock < 0 THEN
    RAISE_APPLICATION_ERROR(-20050,
      'El inventario no puede quedar negativo (producto ' || :NEW.codigo_sku || ').');
  END IF;
  IF :NEW.precio_unitario <= :NEW.precio_compra THEN
    RAISE_APPLICATION_ERROR(-20051, 'El precio de venta debe ser mayor al precio de compra.');
  END IF;
END trg_productos_validar;
/

-- a) Audita creacion y cambios de producto (precio, estado, nombre).
--    Los cambios solo de stock se auditan en trg_movimientos_auditoria.
CREATE OR REPLACE TRIGGER trg_productos_auditoria
AFTER INSERT OR UPDATE ON productos
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_sesion.auditar('CAMBIO_PRODUCTO', 'PRODUCTOS', :NEW.id_producto,
      'Producto creado: ' || :NEW.codigo_sku || ' - ' || :NEW.nombre);
  ELSE
    IF :OLD.precio_unitario <> :NEW.precio_unitario OR :OLD.precio_compra <> :NEW.precio_compra THEN
      pkg_sesion.auditar('CAMBIO_PRODUCTO', 'PRODUCTOS', :NEW.id_producto,
        'Cambio de precio de ' || :OLD.codigo_sku ||
        ': venta ' || :OLD.precio_unitario || ' -> ' || :NEW.precio_unitario ||
        ', compra ' || :OLD.precio_compra || ' -> ' || :NEW.precio_compra);
    END IF;
    IF :OLD.estado <> :NEW.estado THEN
      pkg_sesion.auditar('CAMBIO_PRODUCTO', 'PRODUCTOS', :NEW.id_producto,
        'Estado de ' || :OLD.codigo_sku || ': ' || :OLD.estado || ' -> ' || :NEW.estado);
    END IF;
    IF :OLD.nombre <> :NEW.nombre OR :OLD.id_categoria <> :NEW.id_categoria
       OR :OLD.stock_minimo <> :NEW.stock_minimo THEN
      pkg_sesion.auditar('CAMBIO_PRODUCTO', 'PRODUCTOS', :NEW.id_producto,
        'Datos modificados en ' || :OLD.codigo_sku);
    END IF;
  END IF;
END trg_productos_auditoria;
/

-- d) Alerta de stock bajo (RF06): stock_actual <= stock_minimo.
--    Crea la alerta si no existe una ACTIVA; la resuelve cuando se repone.
CREATE OR REPLACE TRIGGER trg_productos_alerta_stock
AFTER INSERT OR UPDATE OF stock, stock_minimo, estado ON productos
FOR EACH ROW
DECLARE
  v_n NUMBER;
BEGIN
  IF :NEW.estado = 'ACTIVO' AND :NEW.stock <= :NEW.stock_minimo THEN
    SELECT COUNT(*) INTO v_n
      FROM alertas_stock
     WHERE id_producto = :NEW.id_producto AND estado = 'ACTIVA';
    IF v_n = 0 THEN
      INSERT INTO alertas_stock (id_alerta, id_producto, stock_registrado, stock_minimo,
                                 fecha_generacion, estado)
      VALUES (seq_alertas.NEXTVAL, :NEW.id_producto, :NEW.stock, :NEW.stock_minimo,
              SYSDATE, 'ACTIVA');
    ELSE
      UPDATE alertas_stock
         SET stock_registrado = :NEW.stock, stock_minimo = :NEW.stock_minimo
       WHERE id_producto = :NEW.id_producto AND estado = 'ACTIVA';
    END IF;
  ELSE
    UPDATE alertas_stock
       SET estado = 'RESUELTA', fecha_resolucion = SYSDATE
     WHERE id_producto = :NEW.id_producto AND estado = 'ACTIVA';
  END IF;
END trg_productos_alerta_stock;
/

-- c) Auditoria de ventas y anulaciones.
CREATE OR REPLACE TRIGGER trg_ventas_auditoria
AFTER INSERT OR UPDATE OF estado ON ventas
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    pkg_sesion.auditar('VENTA', 'VENTAS', :NEW.id_venta,
      'Venta registrada. Total ' || :NEW.total || ', metodo ' || :NEW.metodo_pago);
  ELSIF :NEW.estado = 'ANULADA' AND :OLD.estado <> 'ANULADA' THEN
    pkg_sesion.auditar('ANULACION', 'VENTAS', :NEW.id_venta,
      'Venta anulada. Total ' || :NEW.total);
  END IF;
END trg_ventas_auditoria;
/

-- b) + c) Auditoria de cada movimiento de inventario.
CREATE OR REPLACE TRIGGER trg_movimientos_auditoria
AFTER INSERT ON movimientos_inventario
FOR EACH ROW
BEGIN
  pkg_sesion.auditar('CAMBIO_INVENTARIO', 'MOVIMIENTOS_INVENTARIO', :NEW.id_movimiento,
    :NEW.tipo || '/' || :NEW.motivo || ' producto ' || :NEW.id_producto ||
    ': stock ' || :NEW.stock_anterior || ' -> ' || :NEW.stock_nuevo);
END trg_movimientos_auditoria;
/

-- =====================================================================
-- 12. DATOS DE PRUEBA
--     Todo se carga usando los procedimientos del paquete, asi los
--     triggers generan solos la auditoria, el kardex y las alertas.
--     Contrasenas de prueba (hash bcrypt real):
--       admin / Admin123*     cajero1, cajero2 / Cajero123*
--       supervisor1 / Super123*
-- =====================================================================

-- Administrador inicial: se inserta directo porque aun no existe quien autorice.
INSERT INTO empleados (id_empleado, documento, nombre_completo, rol, usuario, clave_hash, estado)
VALUES (seq_empleados.NEXTVAL, '1002003001', 'Administrador PATITAS', 'ADMINISTRADOR', 'admin',
        '$2b$12$d.2Ky4yY8oWCOtPdsTaUcOLmbw/UCG6Ds8qyxgHuCZZ805Od6m3BK', 'ACTIVO');

-- Cliente generico exigido por RF03 (siempre id 1).
INSERT INTO clientes (id_cliente, documento, nombre_completo, telefono, correo, direccion)
VALUES (seq_clientes.NEXTVAL, '0', 'Consumidor Final', NULL, 'consumidor.final@patitas.com', 'N/A');
COMMIT;

DECLARE
  v_id NUMBER;
BEGIN
  -- Usuarios (actor 1 = administrador)
  pkg_patitas.sp_crear_usuario(1, '1002003002', 'Maria Fernanda Ruiz', 'CAJERO', 'cajero1',
    '$2b$12$C0jAfrJH7dW3o8L8jARsvumfSuS76I1VKqTl08qSbzmQ16gp/c7su', v_id);
  pkg_patitas.sp_crear_usuario(1, '1002003003', 'Andres Perez', 'SUPERVISOR', 'supervisor1',
    '$2b$12$NSUDygphkP7wn8v0mAvsTOZrLN3l3lMU16EiFCxmz8tsNXLaj.jdG', v_id);
  pkg_patitas.sp_crear_usuario(1, '1002003004', 'Luis Torres', 'CAJERO', 'cajero2',
    '$2b$12$C0jAfrJH7dW3o8L8jARsvumfSuS76I1VKqTl08qSbzmQ16gp/c7su', v_id);
  -- ids: 1 admin, 2 cajero1, 3 supervisor1, 4 cajero2

  -- Categorias (ids 1..4)
  pkg_patitas.sp_crear_categoria(1, 'Alimentos', v_id);
  pkg_patitas.sp_crear_categoria(1, 'Juguetes', v_id);
  pkg_patitas.sp_crear_categoria(1, 'Accesorios', v_id);
  pkg_patitas.sp_crear_categoria(1, 'Higiene y salud', v_id);

  -- Clientes (ids 2..10; el 1 es Consumidor Final)
  pkg_patitas.sp_crear_cliente(1, '1045123456', 'Maria Gomez',      '3015551234', 'maria.gomez@email.com',      'Barranquilla', v_id);
  pkg_patitas.sp_crear_cliente(1, '1047889900', 'Juan Perez',       '3124447788', 'juan.perez@email.com',       'Soledad', v_id);
  pkg_patitas.sp_crear_cliente(1, '1050111222', 'Carlos Ramirez',   '3001234567', 'carlos.ramirez@email.com',   'Cra 43 #72', v_id);
  pkg_patitas.sp_crear_cliente(1, '1050333444', 'Laura Martinez',   '3105556677', 'laura.martinez@email.com',   'Calle 84 #50', v_id);
  pkg_patitas.sp_crear_cliente(1, '1050555666', 'Pedro Castillo',   '3157778899', 'pedro.castillo@email.com',   'Malambo', v_id);
  pkg_patitas.sp_crear_cliente(1, '1050777888', 'Sofia Herrera',    '3201112233', 'sofia.herrera@email.com',    'Puerto Colombia', v_id);
  pkg_patitas.sp_crear_cliente(1, '1050999000', 'Andres Lopez',     '3043334455', 'andres.lopez@email.com',     'Barranquilla', v_id);
  pkg_patitas.sp_crear_cliente(1, '1051222333', 'Valentina Mejia',  '3176667788', 'valentina.mejia@email.com',  'Soledad', v_id);
  pkg_patitas.sp_crear_cliente(1, '1051444555', 'Jorge Navarro',    '3118889900', 'jorge.navarro@email.com',    'Barranquilla', v_id);

  -- Mascotas
  pkg_patitas.sp_crear_mascota(1, 2,  'Luna',  'Perro',  'Criollo',   DATE '2022-05-10', v_id);
  pkg_patitas.sp_crear_mascota(1, 3,  'Michi', 'Gato',   'Criollo',   DATE '2023-02-15', v_id);
  pkg_patitas.sp_crear_mascota(1, 4,  'Max',   'Perro',  'Golden',    DATE '2021-08-01', v_id);
  pkg_patitas.sp_crear_mascota(1, 5,  'Nala',  'Gato',   'Siames',    DATE '2022-11-20', v_id);
  pkg_patitas.sp_crear_mascota(1, 6,  'Rocky', 'Perro',  'Bulldog',   DATE '2020-03-05', v_id);
  pkg_patitas.sp_crear_mascota(1, 7,  'Copito','Conejo', 'Enano',     DATE '2023-06-12', v_id);
  pkg_patitas.sp_crear_mascota(1, 8,  'Thor',  'Perro',  'Labrador',  DATE '2019-12-25', v_id);
  pkg_patitas.sp_crear_mascota(1, 9,  'Mia',   'Gato',   'Persa',     DATE '2021-04-18', v_id);
  pkg_patitas.sp_crear_mascota(1, 10, 'Nemo',  'Pez',    NULL,        DATE '2024-01-10', v_id);

  -- Productos (ids 1..15). Parametros: actor, categoria, SKU, nombre, descripcion,
  -- presentacion, precio_compra, precio_venta, stock_inicial, stock_minimo, vencimiento.
  pkg_patitas.sp_crear_producto(1, 1, 'ALI-001', 'Concentrado para perro',   'Alimento balanceado adulto', 'Bolsa de 10 kg',  75000, 98000, 30, 5,  TRUNC(SYSDATE) + 240, v_id);
  pkg_patitas.sp_crear_producto(1, 4, 'HIG-001', 'Arena para gato',          'Arena aglomerante',          'Bolsa de 5 kg',   22000, 32000, 25, 5,  NULL, v_id);
  pkg_patitas.sp_crear_producto(1, 1, 'ALI-002', 'Heno para conejos',        'Heno natural',               'Bolsa de 1 kg',    6000,  9000, 40, 8,  TRUNC(SYSDATE) + 150, v_id);
  pkg_patitas.sp_crear_producto(1, 2, 'JUG-001', 'Juguete hueso de goma',    'Resistente para morder',     'Unidad',           7000, 12000, 50, 10, NULL, v_id);
  pkg_patitas.sp_crear_producto(1, 3, 'ACC-001', 'Collar ajustable',         'Nylon ajustable',            'Unidad',           9000, 15000,  3, 5,  NULL, v_id);
  pkg_patitas.sp_crear_producto(1, 1, 'ALI-003', 'Concentrado para gato',    'Alimento para gato adulto',  'Bolsa de 3 kg',   28000, 38000, 20, 5,  TRUNC(SYSDATE) + 20, v_id);
  pkg_patitas.sp_crear_producto(1, 1, 'ALI-004', 'Snack dental para perro',  'Limpieza dental',            'Paquete x 10',     8000, 13500,  4, 6,  TRUNC(SYSDATE) + 12, v_id);
  pkg_patitas.sp_crear_producto(1, 4, 'HIG-002', 'Shampoo antipulgas',       'Para perros y gatos',        'Frasco 250 ml',   14000, 21000, 18, 5,  TRUNC(SYSDATE) + 300, v_id);
  pkg_patitas.sp_crear_producto(1, 4, 'HIG-003', 'Antipulgas en pipeta',     'Proteccion 30 dias',         'Caja x 3',        30000, 45000, 12, 4,  TRUNC(SYSDATE) + 25, v_id);
  pkg_patitas.sp_crear_producto(1, 2, 'JUG-002', 'Pelota de goma',           'Pelota con sonido',          'Unidad',           3500,  7000, 35, 10, NULL, v_id);
  pkg_patitas.sp_crear_producto(1, 2, 'JUG-003', 'Rascador para gato',       'Rascador de sisal',          'Unidad',          45000, 69000,  2, 3,  NULL, v_id);
  pkg_patitas.sp_crear_producto(1, 3, 'ACC-002', 'Correa retractil 5 m',     'Correa con freno',           'Unidad',          18000, 29000, 15, 4,  NULL, v_id);
  pkg_patitas.sp_crear_producto(1, 3, 'ACC-003', 'Cama para mascota mediana','Cama acolchada',             'Unidad',          40000, 62000,  8, 3,  NULL, v_id);
  pkg_patitas.sp_crear_producto(1, 3, 'ACC-004', 'Plato comedero de acero',  'Acero inoxidable',           'Unidad',           6000, 11000, 30, 8,  NULL, v_id);
  pkg_patitas.sp_crear_producto(1, 1, 'ALI-005', 'Alimento para peces',      'Hojuelas',                   'Frasco 100 g',     4000,  8000, 22, 6,  TRUNC(SYSDATE) + 180, v_id);
END;
/

-- Movimientos de inventario de ejemplo (compra, perdida, ajuste, devolucion).
BEGIN
  pkg_patitas.sp_registrar_entrada_inventario(1, 15, 10, 'COMPRA', 'Pedido proveedor');
  pkg_patitas.sp_ajuste_inventario(1, 10, -2, 'PERDIDA', 'Pelotas danadas');
  pkg_patitas.sp_ajuste_inventario(1, 8, 1, 'AJUSTE', 'Conteo fisico');
  pkg_patitas.sp_registrar_entrada_inventario(1, 4, 1, 'DEVOLUCION', 'Devolucion de cliente');
END;
/

-- Cajas y ventas de ejemplo (3 cajas: 2 cerradas en el pasado y 1 abierta hoy).
DECLARE
  v_caja1     NUMBER;
  v_caja2     NUMBER;
  v_caja3     NUMBER;
  v_id_venta  NUMBER;
  v_factura   VARCHAR2(20);
  v_id_fact   NUMBER;
  v_total     NUMBER;
  v_contado   NUMBER;
BEGIN
  ------------------------------------------------ Caja 1 (cajero1) - hace 35 dias
  pkg_patitas.sp_abrir_caja(2, 100000, v_caja1);
  pkg_patitas.sp_registrar_venta(3, 2, 'EFECTIVO',
      t_linea_venta_tab(t_linea_venta(1, 1), t_linea_venta(4, 1)), v_id_venta, v_factura);
  pkg_patitas.sp_registrar_venta(1, 2, 'TARJETA',
      t_linea_venta_tab(t_linea_venta(2, 2), t_linea_venta(3, 3)), v_id_venta, v_factura);
  pkg_patitas.sp_registrar_venta(5, 2, 'TRANSFERENCIA',
      t_linea_venta_tab(t_linea_venta(5, 1), t_linea_venta(10, 2)), v_id_venta, v_factura,
      p_descuento => 2000);
  -- Cierre con un faltante de 1.500 para mostrar la diferencia.
  v_contado := 100000 + pkg_patitas.fn_total_ventas_cajero_en_caja(2, v_caja1, 'EFECTIVO') - 1500;
  pkg_patitas.sp_cerrar_caja(2, v_caja1, v_contado);

  ------------------------------------------------ Caja 2 (cajero2) - hace 2 dias
  pkg_patitas.sp_abrir_caja(4, 50000, v_caja2);
  -- Venta con PAGO MIXTO: 30.000 en efectivo y el resto con tarjeta.
  v_total := pkg_patitas.fn_calcular_total_venta(38000 + 21000, 0);
  pkg_patitas.sp_registrar_venta(6, 4, 'MIXTO',
      t_linea_venta_tab(t_linea_venta(6, 1), t_linea_venta(8, 1)), v_id_venta, v_factura,
      p_pagos => t_pago_venta_tab(t_pago_venta('EFECTIVO', 30000),
                                  t_pago_venta('TARJETA', v_total - 30000)));
  -- Venta que luego se anula (queda ANULADA y el stock se repone).
  pkg_patitas.sp_registrar_venta(7, 4, 'EFECTIVO',
      t_linea_venta_tab(t_linea_venta(4, 2)), v_id_venta, v_factura);
  SELECT id_factura INTO v_id_fact FROM facturas WHERE id_venta = v_id_venta;
  pkg_patitas.sp_anular_factura(1, v_id_fact, 'Producto equivocado, el cliente solicita anulacion');
  v_contado := 50000 + pkg_patitas.fn_total_ventas_cajero_en_caja(4, v_caja2, 'EFECTIVO');
  pkg_patitas.sp_cerrar_caja(4, v_caja2, v_contado);

  ------------------------------------------------ Caja 3 (cajero1) - ABIERTA hoy
  pkg_patitas.sp_abrir_caja(2, 120000, v_caja3);
  pkg_patitas.sp_registrar_venta(8, 2, 'EFECTIVO',
      t_linea_venta_tab(t_linea_venta(13, 1), t_linea_venta(14, 2)), v_id_venta, v_factura);
  pkg_patitas.sp_registrar_venta(1, 2, 'TARJETA',
      t_linea_venta_tab(t_linea_venta(9, 1), t_linea_venta(12, 1)), v_id_venta, v_factura);
  pkg_patitas.sp_registrar_venta(9, 2, 'TRANSFERENCIA',
      t_linea_venta_tab(t_linea_venta(7, 1)), v_id_venta, v_factura);

  ------------------------------------------------ Mover fechas al pasado
  -- (para que los reportes diarios/mensuales tengan varios periodos)
  UPDATE cajas SET fecha_apertura = fecha_apertura - 35, fecha_cierre = fecha_cierre - 35
   WHERE id_caja = v_caja1;
  UPDATE ventas SET fecha_venta = fecha_venta - 35 WHERE id_caja = v_caja1;
  UPDATE facturas SET fecha_emision = fecha_emision - 35
   WHERE id_venta IN (SELECT id_venta FROM ventas WHERE id_caja = v_caja1);
  UPDATE movimientos_inventario SET fecha = fecha - 35
   WHERE id_venta IN (SELECT id_venta FROM ventas WHERE id_caja = v_caja1);

  UPDATE cajas SET fecha_apertura = fecha_apertura - 2, fecha_cierre = fecha_cierre - 2
   WHERE id_caja = v_caja2;
  UPDATE ventas SET fecha_venta = fecha_venta - 2 WHERE id_caja = v_caja2;
  UPDATE facturas SET fecha_emision = fecha_emision - 2, fecha_anulacion = fecha_anulacion - 2
   WHERE id_venta IN (SELECT id_venta FROM ventas WHERE id_caja = v_caja2);
  UPDATE movimientos_inventario SET fecha = fecha - 2
   WHERE id_venta IN (SELECT id_venta FROM ventas WHERE id_caja = v_caja2);
  COMMIT;
END;
/

-- =====================================================================
-- 13. USUARIO DE APLICACION CON PERMISOS MINIMOS (OPCIONAL)
--     Requiere un usuario DBA (SYS/SYSTEM). Descomentar y adaptar:
--
--   CREATE USER patitas_app IDENTIFIED BY "CambiarEstaClave123";
--   GRANT CREATE SESSION TO patitas_app;
--   GRANT EXECUTE ON <esquema>.pkg_patitas TO patitas_app;
--   GRANT EXECUTE ON <esquema>.t_linea_venta TO patitas_app;
--   GRANT EXECUTE ON <esquema>.t_linea_venta_tab TO patitas_app;
--   GRANT EXECUTE ON <esquema>.t_pago_venta TO patitas_app;
--   GRANT EXECUTE ON <esquema>.t_pago_venta_tab TO patitas_app;
--   GRANT SELECT ON <esquema>.vw_ventas_detalle TO patitas_app;   -- y demas vw_*
--   GRANT SELECT ON <esquema>.auditoria TO patitas_app;
--   GRANT SELECT ON <esquema>.facturas TO patitas_app;
--   GRANT SELECT ON <esquema>.cajas TO patitas_app;
--   GRANT SELECT ON <esquema>.movimientos_inventario TO patitas_app;
--   GRANT SELECT ON <esquema>.mascotas TO patitas_app;
--   -- Sin INSERT/UPDATE/DELETE directos: todo cambio pasa por el paquete.
-- =====================================================================

-- Resumen de verificacion
SELECT 'EMPLEADOS' AS tabla, COUNT(*) AS filas FROM empleados UNION ALL
SELECT 'CLIENTES', COUNT(*) FROM clientes UNION ALL
SELECT 'MASCOTAS', COUNT(*) FROM mascotas UNION ALL
SELECT 'PRODUCTOS', COUNT(*) FROM productos UNION ALL
SELECT 'CAJAS', COUNT(*) FROM cajas UNION ALL
SELECT 'VENTAS', COUNT(*) FROM ventas UNION ALL
SELECT 'DETALLE_VENTA', COUNT(*) FROM detalle_venta UNION ALL
SELECT 'PAGOS_VENTA', COUNT(*) FROM pagos_venta UNION ALL
SELECT 'FACTURAS', COUNT(*) FROM facturas UNION ALL
SELECT 'MOVIMIENTOS_INVENTARIO', COUNT(*) FROM movimientos_inventario UNION ALL
SELECT 'ALERTAS_STOCK', COUNT(*) FROM alertas_stock UNION ALL
SELECT 'AUDITORIA', COUNT(*) FROM auditoria;
