-- =====================================================================
-- PATITAS - Script 02: PRUEBAS
-- Ejecutar DESPUES de 01_patitas_bd.sql, con "Ejecutar script" (F5).
-- Cada prueba imprime OK o FALLO en la pestana "Salida de script".
-- Estado inicial que se asume (lo deja el script 01):
--   empleado 1 = admin, 2 = cajero1 (caja ABIERTA), 3 = supervisor1,
--   4 = cajero2 (sin caja abierta). Clientes 1..10, productos 1..15.
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT ===== PRUEBA 1: venta exitosa (cajero1, efectivo) =====
DECLARE
  v_id_venta NUMBER;
  v_factura  VARCHAR2(20);
  v_antes    NUMBER;
  v_despues  NUMBER;
BEGIN
  v_antes := pkg_patitas.fn_stock_actual(2);
  pkg_patitas.sp_registrar_venta(1, 2, 'EFECTIVO',
      t_linea_venta_tab(t_linea_venta(2, 1)), v_id_venta, v_factura);
  v_despues := pkg_patitas.fn_stock_actual(2);
  IF v_despues = v_antes - 1 THEN
    DBMS_OUTPUT.PUT_LINE('OK - venta ' || v_id_venta || ', factura ' || v_factura ||
                         ', stock ' || v_antes || ' -> ' || v_despues);
  ELSE
    DBMS_OUTPUT.PUT_LINE('FALLO - el stock no se desconto correctamente');
  END IF;
END;
/

PROMPT ===== PRUEBA 2: venta con stock insuficiente (debe fallar) =====
DECLARE
  v_id_venta NUMBER;
  v_factura  VARCHAR2(20);
BEGIN
  pkg_patitas.sp_registrar_venta(1, 2, 'EFECTIVO',
      t_linea_venta_tab(t_linea_venta(11, 100)), v_id_venta, v_factura);
  DBMS_OUTPUT.PUT_LINE('FALLO - la venta debio ser rechazada');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20035 THEN
      DBMS_OUTPUT.PUT_LINE('OK - rechazada: ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM);
    END IF;
END;
/

PROMPT ===== PRUEBA 2b: venta sin caja abierta (cajero2, debe fallar) =====
DECLARE
  v_id_venta NUMBER;
  v_factura  VARCHAR2(20);
BEGIN
  pkg_patitas.sp_registrar_venta(1, 4, 'EFECTIVO',
      t_linea_venta_tab(t_linea_venta(4, 1)), v_id_venta, v_factura);
  DBMS_OUTPUT.PUT_LINE('FALLO - debio exigir caja abierta');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20032 THEN
      DBMS_OUTPUT.PUT_LINE('OK - rechazada: ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM);
    END IF;
END;
/

PROMPT ===== PRUEBA 2c: pago mixto con suma incorrecta (debe fallar y no dejar rastro) =====
DECLARE
  v_id_venta NUMBER;
  v_factura  VARCHAR2(20);
  v_ventas_antes  NUMBER;
  v_ventas_despues NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_ventas_antes FROM ventas;
  pkg_patitas.sp_registrar_venta(1, 2, 'MIXTO',
      t_linea_venta_tab(t_linea_venta(4, 1)), v_id_venta, v_factura,
      p_pagos => t_pago_venta_tab(t_pago_venta('EFECTIVO', 1000), t_pago_venta('TARJETA', 1000)));
  DBMS_OUTPUT.PUT_LINE('FALLO - la suma de pagos no coincide y debio rechazarse');
EXCEPTION
  WHEN OTHERS THEN
    SELECT COUNT(*) INTO v_ventas_despues FROM ventas;
    IF SQLCODE = -20036 AND v_ventas_despues = v_ventas_antes THEN
      DBMS_OUTPUT.PUT_LINE('OK - rechazada y revertida (ROLLBACK): ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM);
    END IF;
END;
/

PROMPT ===== PRUEBA 3: anulacion de factura =====
-- 3a. Un cajero NO puede anular
DECLARE
  v_id_fact NUMBER;
BEGIN
  SELECT MAX(id_factura) INTO v_id_fact FROM facturas WHERE estado = 'EMITIDA';
  pkg_patitas.sp_anular_factura(2, v_id_fact, 'Intento de cajero');
  DBMS_OUTPUT.PUT_LINE('FALLO - un cajero no deberia poder anular');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20004 THEN
      DBMS_OUTPUT.PUT_LINE('OK - cajero rechazado: ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM);
    END IF;
END;
/
-- 3b. El administrador anula la ultima factura (la de la prueba 1) y el stock se repone
DECLARE
  v_id_fact NUMBER;
  v_antes   NUMBER;
  v_despues NUMBER;
BEGIN
  SELECT MAX(id_factura) INTO v_id_fact FROM facturas WHERE estado = 'EMITIDA';
  v_antes := pkg_patitas.fn_stock_actual(2);
  pkg_patitas.sp_anular_factura(1, v_id_fact, 'Prueba de anulacion');
  v_despues := pkg_patitas.fn_stock_actual(2);
  IF v_despues = v_antes + 1 THEN
    DBMS_OUTPUT.PUT_LINE('OK - factura ' || v_id_fact || ' anulada, stock ' || v_antes || ' -> ' || v_despues);
  ELSE
    DBMS_OUTPUT.PUT_LINE('FALLO - el stock no se repuso');
  END IF;
END;
/

PROMPT ===== PRUEBA 4: stock negativo (debe fallar de dos formas) =====
-- 4a. Desde el procedimiento de ajuste
BEGIN
  pkg_patitas.sp_ajuste_inventario(1, 11, -50, 'PERDIDA', 'Prueba stock negativo');
  DBMS_OUTPUT.PUT_LINE('FALLO - el inventario quedo negativo');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20010 THEN
      DBMS_OUTPUT.PUT_LINE('OK - procedimiento: ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM);
    END IF;
END;
/
-- 4b. Con un UPDATE directo, lo frena el trigger trg_productos_validar
BEGIN
  UPDATE productos SET stock = -1 WHERE id_producto = 1;
  DBMS_OUTPUT.PUT_LINE('FALLO - el trigger no impidio el stock negativo');
  ROLLBACK;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    IF SQLCODE = -20050 THEN
      DBMS_OUTPUT.PUT_LINE('OK - trigger: ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM);
    END IF;
END;
/

PROMPT ===== PRUEBA 5: alerta de stock bajo =====
DECLARE
  v_alertas_antes   NUMBER;
  v_alertas_durante NUMBER;
  v_alertas_final   NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_alertas_antes FROM alertas_stock
   WHERE id_producto = 14 AND estado = 'ACTIVA';
  -- Producto 14 (plato comedero): stock 28, minimo 8. Se baja a 8 (<= minimo).
  pkg_patitas.sp_ajuste_inventario(1, 14, -20, 'PERDIDA', 'Prueba de alerta');
  SELECT COUNT(*) INTO v_alertas_durante FROM alertas_stock
   WHERE id_producto = 14 AND estado = 'ACTIVA';
  -- Se repone: la alerta debe resolverse sola.
  pkg_patitas.sp_registrar_entrada_inventario(1, 14, 20, 'COMPRA', 'Reposicion');
  SELECT COUNT(*) INTO v_alertas_final FROM alertas_stock
   WHERE id_producto = 14 AND estado = 'ACTIVA';
  IF v_alertas_antes = 0 AND v_alertas_durante = 1 AND v_alertas_final = 0 THEN
    DBMS_OUTPUT.PUT_LINE('OK - alerta generada al llegar al minimo y resuelta al reponer');
  ELSE
    DBMS_OUTPUT.PUT_LINE('FALLO - alertas antes/durante/final: ' ||
                         v_alertas_antes || '/' || v_alertas_durante || '/' || v_alertas_final);
  END IF;
END;
/
SELECT * FROM vw_alertas_stock_activas;

PROMPT ===== PRUEBA 6: permisos por rol y una sola caja abierta =====
-- 6a. Un cajero no puede crear productos
DECLARE
  v_id NUMBER;
BEGIN
  pkg_patitas.sp_crear_producto(2, 1, 'TST-001', 'Producto prueba', NULL, 'Unidad',
                                1000, 2000, 5, 2, NULL, v_id);
  DBMS_OUTPUT.PUT_LINE('FALLO - un cajero creo un producto');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20004 THEN
      DBMS_OUTPUT.PUT_LINE('OK - cajero sin permiso: ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM);
    END IF;
END;
/
-- 6b. Precio de venta menor al de compra
DECLARE
  v_id NUMBER;
BEGIN
  pkg_patitas.sp_crear_producto(1, 1, 'TST-002', 'Producto prueba', NULL, 'Unidad',
                                5000, 4000, 5, 2, NULL, v_id);
  DBMS_OUTPUT.PUT_LINE('FALLO - se creo un producto con precio de venta menor al de compra');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20011 THEN
      DBMS_OUTPUT.PUT_LINE('OK - ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM);
    END IF;
END;
/
-- 6c. Un cajero no puede tener dos cajas abiertas
DECLARE
  v_id NUMBER;
BEGIN
  pkg_patitas.sp_abrir_caja(2, 50000, v_id);
  DBMS_OUTPUT.PUT_LINE('FALLO - se abrio una segunda caja');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -20020 THEN
      DBMS_OUTPUT.PUT_LINE('OK - ' || SQLERRM);
    ELSE
      DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM);
    END IF;
END;
/

PROMPT ===== PRUEBA 7: login (usuario correcto, inexistente e inactivo) =====
DECLARE
  v_id NUMBER; v_nombre VARCHAR2(100); v_rol VARCHAR2(20); v_hash VARCHAR2(255);
BEGIN
  pkg_patitas.sp_login('admin', v_id, v_nombre, v_rol, v_hash);
  pkg_patitas.sp_registrar_acceso(v_id);
  DBMS_OUTPUT.PUT_LINE('OK - login admin: ' || v_nombre || ' (' || v_rol || ')');
  -- usuario inexistente
  BEGIN
    pkg_patitas.sp_login('noexiste', v_id, v_nombre, v_rol, v_hash);
    DBMS_OUTPUT.PUT_LINE('FALLO - entro un usuario inexistente');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = -20005 THEN DBMS_OUTPUT.PUT_LINE('OK - ' || SQLERRM);
      ELSE DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM); END IF;
  END;
  -- usuario inactivo
  pkg_patitas.sp_cambiar_estado_usuario(1, 4, 'INACTIVO');
  BEGIN
    pkg_patitas.sp_login('cajero2', v_id, v_nombre, v_rol, v_hash);
    DBMS_OUTPUT.PUT_LINE('FALLO - entro un usuario inactivo');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = -20002 THEN DBMS_OUTPUT.PUT_LINE('OK - ' || SQLERRM);
      ELSE DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM); END IF;
  END;
  pkg_patitas.sp_cambiar_estado_usuario(1, 4, 'ACTIVO');   -- se deja como estaba
END;
/

PROMPT ===== PRUEBA 8: cierre de caja =====
DECLARE
  v_id_caja  NUMBER;
  v_inicial  NUMBER;
  v_efectivo NUMBER;
  v_caja     cajas%ROWTYPE;
  v_nueva    NUMBER;
BEGIN
  SELECT id_caja, monto_inicial INTO v_id_caja, v_inicial
    FROM cajas WHERE id_empleado = 2 AND estado = 'ABIERTA';
  v_efectivo := pkg_patitas.fn_total_ventas_cajero_en_caja(2, v_id_caja, 'EFECTIVO');
  -- Se cuenta justo lo esperado: la diferencia debe ser 0.
  pkg_patitas.sp_cerrar_caja(2, v_id_caja, v_inicial + v_efectivo);
  SELECT * INTO v_caja FROM cajas WHERE id_caja = v_id_caja;
  IF v_caja.estado = 'CERRADA' AND v_caja.diferencia = 0 THEN
    DBMS_OUTPUT.PUT_LINE('OK - caja ' || v_id_caja || ' cerrada. Total ventas ' || v_caja.total_ventas ||
      ', efectivo ' || v_caja.ventas_efectivo || ', tarjeta ' || v_caja.ventas_tarjeta ||
      ', esperado ' || v_caja.total_esperado || ', diferencia ' || v_caja.diferencia);
  ELSE
    DBMS_OUTPUT.PUT_LINE('FALLO - el cierre no quedo correcto');
  END IF;
  -- Cerrar de nuevo debe fallar
  BEGIN
    pkg_patitas.sp_cerrar_caja(2, v_id_caja, 0);
    DBMS_OUTPUT.PUT_LINE('FALLO - se cerro dos veces la misma caja');
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = -20022 THEN DBMS_OUTPUT.PUT_LINE('OK - ' || SQLERRM);
      ELSE DBMS_OUTPUT.PUT_LINE('ERROR inesperado: ' || SQLERRM); END IF;
  END;
  -- Se abre una caja nueva para dejar el sistema listo para vender
  pkg_patitas.sp_abrir_caja(2, 100000, v_nueva);
  DBMS_OUTPUT.PUT_LINE('Caja nueva abierta: ' || v_nueva);
END;
/

PROMPT ===== PRUEBA 9: reportes con cursor explicito y BULK COLLECT =====
BEGIN
  pkg_patitas.sp_reporte_ventas_por_cajero(SYSDATE - 60, SYSDATE);
  DBMS_OUTPUT.PUT_LINE(' ');
  pkg_patitas.sp_reporte_bajo_stock;
END;
/

PROMPT ===== PRUEBA 10: consulta de cada vista =====
PROMPT -- VW_VENTAS_DETALLE
SELECT * FROM vw_ventas_detalle ORDER BY id_venta, producto;
PROMPT -- VW_VENTAS_DIARIAS
SELECT * FROM vw_ventas_diarias ORDER BY fecha;
PROMPT -- VW_VENTAS_MENSUALES
SELECT * FROM vw_ventas_mensuales ORDER BY mes;
PROMPT -- VW_VENTAS_POR_PRODUCTO
SELECT * FROM vw_ventas_por_producto ORDER BY unidades_vendidas DESC;
PROMPT -- VW_VENTAS_POR_CLIENTE
SELECT * FROM vw_ventas_por_cliente ORDER BY total_comprado DESC;
PROMPT -- VW_VENTAS_POR_CAJERO
SELECT * FROM vw_ventas_por_cajero ORDER BY total_vendido DESC;
PROMPT -- VW_INVENTARIO_ACTUAL
SELECT * FROM vw_inventario_actual ORDER BY id_producto;
PROMPT -- VW_PRODUCTOS_BAJO_STOCK
SELECT * FROM vw_productos_bajo_stock;
PROMPT -- VW_PRODUCTOS_MAS_VENDIDOS
SELECT * FROM vw_productos_mas_vendidos ORDER BY puesto;
PROMPT -- VW_PRODUCTOS_MENOS_ROTACION
SELECT * FROM vw_productos_menos_rotacion ORDER BY puesto;
PROMPT -- VW_INGRESOS_DIARIOS
SELECT * FROM vw_ingresos_diarios ORDER BY fecha;
PROMPT -- VW_INGRESOS_MENSUALES
SELECT * FROM vw_ingresos_mensuales ORDER BY mes;
PROMPT -- VW_GANANCIA_POR_PRODUCTO
SELECT * FROM vw_ganancia_por_producto ORDER BY ganancia_total DESC;
PROMPT -- VW_HISTORIAL_COMPRAS_CLIENTE (cliente 3)
SELECT * FROM vw_historial_compras_cliente WHERE id_cliente = 3 ORDER BY fecha_venta;

PROMPT ===== PRUEBA 11: auditoria (ultimos 15 eventos) =====
SELECT * FROM (
  SELECT id_auditoria, fecha, id_empleado, evento, tabla_afectada, detalle
    FROM auditoria ORDER BY id_auditoria DESC
) WHERE ROWNUM <= 15;

PROMPT ===== PRUEBA 12: kardex del producto 2 (arena para gato) =====
SELECT id_movimiento, fecha, tipo, motivo, cantidad, stock_anterior, stock_nuevo, id_venta
  FROM movimientos_inventario WHERE id_producto = 2 ORDER BY id_movimiento;
