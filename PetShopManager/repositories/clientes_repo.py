from datetime import date
from typing import Optional
import oracledb
from config.database import DatabaseConnection


class ClientesRepository:
    def buscar_clientes(self, texto: str = "") -> list[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                out_cur = cur.var(oracledb.CURSOR)
                cur.callproc("pkg_patitas.sp_buscar_clientes", [texto, out_cur])
                ref = out_cur.getvalue()
                cols = [d[0].lower() for d in ref.description]
                return [dict(zip(cols, row)) for row in ref.fetchall()]

    def crear_cliente(
        self,
        id_actor: int,
        documento: str,
        nombre: str,
        telefono: str,
        correo: str,
        direccion: str,
    ) -> int:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                out_id = cur.var(oracledb.NUMBER)
                cur.callproc(
                    "pkg_patitas.sp_crear_cliente",
                    [id_actor, documento, nombre, telefono, correo, direccion, out_id],
                )
                return int(out_id.getvalue())

    def editar_cliente(
        self,
        id_actor: int,
        id_cliente: int,
        nombre: str,
        telefono: str,
        correo: str,
        direccion: str,
    ) -> None:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.callproc(
                    "pkg_patitas.sp_editar_cliente",
                    [id_actor, id_cliente, nombre, telefono, correo, direccion],
                )

    def listar_mascotas_cliente(self, id_cliente: int) -> list[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT id_mascota, nombre, especie, raza, fecha_nacimiento
                      FROM mascotas
                     WHERE id_cliente = :id_c
                     ORDER BY nombre
                    """,
                    {"id_c": id_cliente},
                )
                cols = [d[0].lower() for d in cur.description]
                return [dict(zip(cols, row)) for row in cur.fetchall()]

    def crear_mascota(
        self,
        id_actor: int,
        id_cliente: int,
        nombre: str,
        especie: str,
        raza: str,
        fecha_nacimiento: Optional[date] = None,
    ) -> int:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                out_id = cur.var(oracledb.NUMBER)
                cur.callproc(
                    "pkg_patitas.sp_crear_mascota",
                    [id_actor, id_cliente, nombre, especie, raza, fecha_nacimiento, out_id],
                )
                return int(out_id.getvalue())

    def obtener_historial_compras(self, id_cliente: int) -> list[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT id_venta, numero_factura, fecha_venta, producto,
                           cantidad, subtotal_linea, total, estado
                      FROM vw_historial_compras_cliente
                     WHERE id_cliente = :id_c
                     ORDER BY fecha_venta DESC
                    """,
                    {"id_c": id_cliente},
                )
                cols = [d[0].lower() for d in cur.description]
                return [dict(zip(cols, row)) for row in cur.fetchall()]