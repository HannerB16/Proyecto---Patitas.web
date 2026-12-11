from datetime import date
from typing import Optional
import oracledb
from config.database import DatabaseConnection


class ProductosRepository:
    def listar_categorias(self) -> list[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT id_categoria, nombre FROM categorias ORDER BY nombre")
                return [{"id_categoria": r[0], "nombre": r[1]} for r in cur.fetchall()]

    def crear_categoria(self, id_actor: int, nombre: str) -> int:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                out_id = cur.var(oracledb.NUMBER)
                cur.callproc("pkg_patitas.sp_crear_categoria", [id_actor, nombre, out_id])
                return int(out_id.getvalue())

    def listar_productos(self, texto: str = "", solo_activos: bool = False) -> list[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                sql = """
                    SELECT p.id_producto, p.id_categoria, c.nombre AS categoria,
                           p.codigo_sku, p.nombre, p.descripcion, p.presentacion,
                           p.precio_compra, p.precio_unitario, p.stock, p.stock_minimo,
                           p.fecha_vencimiento, p.estado
                      FROM productos p
                      JOIN categorias c ON c.id_categoria = p.id_categoria
                     WHERE (UPPER(p.codigo_sku) LIKE :q OR UPPER(p.nombre) LIKE :q)
                """
                if solo_activos:
                    sql += " AND p.estado = 'ACTIVO'"
                sql += " ORDER BY p.nombre"
                cur.execute(sql, {"q": f"%{texto.upper()}%"})
                cols = [d[0].lower() for d in cur.description]
                return [dict(zip(cols, row)) for row in cur.fetchall()]

    def crear_producto(
        self,
        id_actor: int,
        id_categoria: int,
        codigo_sku: str,
        nombre: str,
        descripcion: str,
        presentacion: str,
        precio_compra: float,
        precio_unitario: float,
        stock_inicial: int,
        stock_minimo: int,
        fecha_vencimiento: Optional[date] = None,
    ) -> int:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                out_id = cur.var(oracledb.NUMBER)
                cur.callproc(
                    "pkg_patitas.sp_crear_producto",
                    [
                        id_actor,
                        id_categoria,
                        codigo_sku,
                        nombre,
                        descripcion,
                        presentacion,
                        precio_compra,
                        precio_unitario,
                        stock_inicial,
                        stock_minimo,
                        fecha_vencimiento,
                        out_id,
                    ],
                )
                return int(out_id.getvalue())

    def editar_producto(
        self,
        id_actor: int,
        id_producto: int,
        id_categoria: int,
        nombre: str,
        descripcion: str,
        presentacion: str,
        precio_compra: float,
        precio_unitario: float,
        stock_minimo: int,
        fecha_vencimiento: Optional[date] = None,
    ) -> None:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.callproc(
                    "pkg_patitas.sp_editar_producto",
                    [
                        id_actor,
                        id_producto,
                        id_categoria,
                        nombre,
                        descripcion,
                        presentacion,
                        precio_compra,
                        precio_unitario,
                        stock_minimo,
                        fecha_vencimiento,
                    ],
                )

    def cambiar_estado_producto(self, id_actor: int, id_producto: int, estado: str) -> None:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.callproc(
                    "pkg_patitas.sp_cambiar_estado_producto",
                    [id_actor, id_producto, estado],
                )

    def registrar_entrada_inventario(
        self, id_actor: int, id_producto: int, cantidad: int, motivo: str, observacion: str
    ) -> None:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.callproc(
                    "pkg_patitas.sp_registrar_entrada_inventario",
                    [id_actor, id_producto, cantidad, motivo, observacion],
                )

    def ajuste_inventario(
        self, id_actor: int, id_producto: int, delta: int, motivo: str, observacion: str
    ) -> None:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.callproc(
                    "pkg_patitas.sp_ajuste_inventario",
                    [id_actor, id_producto, delta, motivo, observacion],
                )

    def obtener_kardex(self, id_producto: Optional[int] = None) -> list[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                sql = """
                    SELECT m.id_movimiento, m.fecha, p.codigo_sku, p.nombre AS producto,
                           m.tipo, m.motivo, m.cantidad, m.stock_anterior, m.stock_nuevo,
                           e.nombre_completo AS empleado, m.id_venta, m.observacion
                      FROM movimientos_inventario m
                      JOIN productos p ON p.id_producto = m.id_producto
                      JOIN empleados e ON e.id_empleado = m.id_empleado
                """
                params = {}
                if id_producto:
                    sql += " WHERE m.id_producto = :id_prod"
                    params["id_prod"] = id_producto
                sql += " ORDER BY m.id_movimiento DESC FETCH FIRST 100 ROWS ONLY"
                cur.execute(sql, params)
                cols = [d[0].lower() for d in cur.description]
                return [dict(zip(cols, row)) for row in cur.fetchall()]