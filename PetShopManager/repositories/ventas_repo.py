from typing import Optional
import oracledb
from config.database import DatabaseConnection


class VentasRepository:
    def registrar_venta(
        self,
        id_cliente: int,
        id_empleado: int,
        metodo_pago: str,
        items: list[dict],
        descuento: float = 0.0,
        pagos_mixtos: Optional[list[dict]] = None,
    ) -> dict:
        """
        items: [{"id_producto": int, "cantidad": int}, ...]
        pagos_mixtos: [{"metodo": str, "monto": float}, ...]
        """
        with DatabaseConnection.get_connection() as conn:
            tipo_linea = conn.gettype("T_LINEA_VENTA")
            tipo_linea_tab = conn.gettype("T_LINEA_VENTA_TAB")
            detalle_obj = tipo_linea_tab.newobject()

            for it in items:
                linea = tipo_linea.newobject()
                linea.ID_PRODUCTO = int(it["id_producto"])
                linea.CANTIDAD = int(it["cantidad"])
                detalle_obj.append(linea)

            # Siempre se envia una coleccion tipada (vacia si no es MIXTO):
            # oracledb no puede enviar None a un parametro de tipo coleccion.
            tipo_pago = conn.gettype("T_PAGO_VENTA")
            tipo_pago_tab = conn.gettype("T_PAGO_VENTA_TAB")
            pagos_obj = tipo_pago_tab.newobject()
            if metodo_pago == "MIXTO" and pagos_mixtos:
                for pg in pagos_mixtos:
                    p_item = tipo_pago.newobject()
                    p_item.METODO = pg["metodo"]
                    p_item.MONTO = float(pg["monto"])
                    pagos_obj.append(p_item)

            with conn.cursor() as cur:
                out_id_venta = cur.var(oracledb.NUMBER)
                out_num_factura = cur.var(oracledb.STRING)
                cur.callproc(
                    "pkg_patitas.sp_registrar_venta",
                    [
                        id_cliente,
                        id_empleado,
                        metodo_pago,
                        detalle_obj,
                        out_id_venta,
                        out_num_factura,
                        descuento,
                        pagos_obj,
                    ],
                )
                return {
                    "id_venta": int(out_id_venta.getvalue()),
                    "numero_factura": out_num_factura.getvalue(),
                }

    def listar_facturas(self) -> list[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT f.id_factura, f.numero_factura, f.fecha_emision, f.estado,
                           v.id_venta, c.nombre_completo AS cliente, c.documento,
                           e.nombre_completo AS cajero, v.metodo_pago,
                           v.subtotal, v.descuento, v.impuestos, v.total,
                           f.motivo_anulacion
                      FROM facturas f
                      JOIN ventas v ON v.id_venta = f.id_venta
                      JOIN clientes c ON c.id_cliente = v.id_cliente
                      JOIN empleados e ON e.id_empleado = v.id_empleado
                     ORDER BY f.id_factura DESC
                    """
                )
                cols = [d[0].lower() for d in cur.description]
                return [dict(zip(cols, row)) for row in cur.fetchall()]

    def obtener_detalle_factura(self, id_venta: int) -> list[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT producto, cantidad, precio_unitario, subtotal_linea
                      FROM vw_ventas_detalle
                     WHERE id_venta = :id_v
                    """,
                    {"id_v": id_venta},
                )
                cols = [d[0].lower() for d in cur.description]
                return [dict(zip(cols, row)) for row in cur.fetchall()]

    def anular_factura(self, id_actor: int, id_factura: int, motivo: str) -> None:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.callproc("pkg_patitas.sp_anular_factura", [id_actor, id_factura, motivo])