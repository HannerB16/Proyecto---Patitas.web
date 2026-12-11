from typing import Optional
import oracledb
from config.database import DatabaseConnection


class CajaRepository:
    def obtener_caja_abierta(self, id_empleado: int) -> Optional[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT id_caja, fecha_apertura, monto_inicial
                      FROM cajas
                     WHERE id_empleado = :id_e AND estado = 'ABIERTA'
                    """,
                    {"id_e": id_empleado},
                )
                row = cur.fetchone()
                if not row:
                    return None
                id_caja = int(row[0])
                cur.execute(
                    """
                    SELECT
                      pkg_patitas.fn_total_ventas_cajero_en_caja(:e, :c, NULL),
                      pkg_patitas.fn_total_ventas_cajero_en_caja(:e, :c, 'EFECTIVO'),
                      pkg_patitas.fn_total_ventas_cajero_en_caja(:e, :c, 'TARJETA'),
                      pkg_patitas.fn_total_ventas_cajero_en_caja(:e, :c, 'TRANSFERENCIA')
                    FROM dual
                    """,
                    {"e": id_empleado, "c": id_caja},
                )
                totales = cur.fetchone()
                return {
                    "id_caja": id_caja,
                    "fecha_apertura": row[1],
                    "monto_inicial": float(row[2]),
                    "total_ventas": float(totales[0]),
                    "ventas_efectivo": float(totales[1]),
                    "ventas_tarjeta": float(totales[2]),
                    "ventas_transferencia": float(totales[3]),
                    "total_esperado_efectivo": float(row[2]) + float(totales[1]),
                }

    def abrir_caja(self, id_empleado: int, monto_inicial: float) -> int:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                out_id = cur.var(oracledb.NUMBER)
                cur.callproc("pkg_patitas.sp_abrir_caja", [id_empleado, monto_inicial, out_id])
                return int(out_id.getvalue())

    def cerrar_caja(self, id_empleado: int, id_caja: int, monto_contado: float) -> None:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.callproc("pkg_patitas.sp_cerrar_caja", [id_empleado, id_caja, monto_contado])

    def historial_cajas(self) -> list[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT c.id_caja, e.nombre_completo AS cajero, c.fecha_apertura,
                           c.fecha_cierre, c.monto_inicial, c.total_ventas,
                           c.ventas_efectivo, c.ventas_tarjeta, c.ventas_transferencia,
                           c.total_esperado, c.monto_final_contado, c.diferencia, c.estado
                      FROM cajas c
                      JOIN empleados e ON e.id_empleado = c.id_empleado
                     ORDER BY c.id_caja DESC
                    """
                )
                cols = [d[0].lower() for d in cur.description]
                return [dict(zip(cols, row)) for row in cur.fetchall()]