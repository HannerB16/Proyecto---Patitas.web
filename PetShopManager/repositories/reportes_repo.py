from config.database import DatabaseConnection


class ReportesRepository:
    def _consultar_vista(self, sql: str) -> list[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.execute(sql)
                cols = [d[0].lower() for d in cur.description]
                return [dict(zip(cols, row)) for row in cur.fetchall()]

    def alertas_activas(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_alertas_stock_activas ORDER BY stock_actual ASC")

    def resumen_dashboard(self) -> dict:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT NVL(SUM(total), 0), COUNT(*)
                      FROM ventas
                     WHERE estado = 'PAGADA' AND TRUNC(fecha_venta) = TRUNC(SYSDATE)
                    """
                )
                ventas_hoy, num_hoy = cur.fetchone()
                cur.execute("SELECT COUNT(*) FROM productos WHERE estado = 'ACTIVO'")
                total_prod = cur.fetchone()[0]
                cur.execute("SELECT COUNT(*) FROM vw_productos_bajo_stock")
                bajo_stock = cur.fetchone()[0]
                cur.execute("SELECT COUNT(*) FROM clientes")
                total_clientes = cur.fetchone()[0]
                return {
                    "ventas_hoy": float(ventas_hoy),
                    "num_ventas_hoy": int(num_hoy),
                    "total_productos": int(total_prod),
                    "productos_bajo_stock": int(bajo_stock),
                    "total_clientes": int(total_clientes),
                }

    def ventas_diarias(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_ventas_diarias ORDER BY fecha DESC")

    def ventas_mensuales(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_ventas_mensuales ORDER BY mes DESC")

    def ventas_por_producto(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_ventas_por_producto ORDER BY unidades_vendidas DESC")

    def ventas_por_cliente(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_ventas_por_cliente ORDER BY total_comprado DESC")

    def ventas_por_cajero(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_ventas_por_cajero ORDER BY total_vendido DESC")

    def inventario_actual(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_inventario_actual ORDER BY nombre")

    def productos_bajo_stock(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_productos_bajo_stock ORDER BY stock ASC")

    def productos_mas_vendidos(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_productos_mas_vendidos ORDER BY puesto ASC")

    def productos_menos_rotacion(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_productos_menos_rotacion ORDER BY puesto ASC")

    def ingresos_diarios(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_ingresos_diarios ORDER BY fecha DESC")

    def ingresos_mensuales(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_ingresos_mensuales ORDER BY mes DESC")

    def ganancia_por_producto(self) -> list[dict]:
        return self._consultar_vista("SELECT * FROM vw_ganancia_por_producto ORDER BY ganancia_total DESC")

    def auditoria(self) -> list[dict]:
        return self._consultar_vista(
            """
            SELECT a.id_auditoria, a.fecha, NVL(e.usuario, 'SISTEMA') AS usuario,
                   a.evento, a.tabla_afectada, a.id_registro, a.detalle
              FROM auditoria a
              LEFT JOIN empleados e ON e.id_empleado = a.id_empleado
             ORDER BY a.id_auditoria DESC FETCH FIRST 150 ROWS ONLY
            """
        )