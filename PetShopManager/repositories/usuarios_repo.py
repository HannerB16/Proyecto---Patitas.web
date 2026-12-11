from typing import Optional
import oracledb
from config.database import DatabaseConnection


class UsuariosRepository:
    def listar_usuarios(self) -> list[dict]:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT id_empleado, documento, nombre_completo, rol,
                           usuario, estado, fecha_creacion, ultimo_acceso
                      FROM empleados
                     ORDER BY id_empleado
                    """
                )
                cols = [d[0].lower() for d in cur.description]
                return [dict(zip(cols, row)) for row in cur.fetchall()]

    def crear_usuario(
        self,
        id_actor: int,
        documento: str,
        nombre: str,
        rol: str,
        usuario: str,
        clave_hash: str,
    ) -> int:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                out_id = cur.var(oracledb.NUMBER)
                cur.callproc(
                    "pkg_patitas.sp_crear_usuario",
                    [id_actor, documento, nombre, rol, usuario, clave_hash, out_id],
                )
                return int(out_id.getvalue())

    def editar_usuario(
        self,
        id_actor: int,
        id_empleado: int,
        nombre: str,
        rol: str,
        clave_hash: Optional[str] = None,
    ) -> None:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.callproc(
                    "pkg_patitas.sp_editar_usuario",
                    [id_actor, id_empleado, nombre, rol, clave_hash],
                )

    def cambiar_estado_usuario(self, id_actor: int, id_empleado: int, estado: str) -> None:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.callproc(
                    "pkg_patitas.sp_cambiar_estado_usuario",
                    [id_actor, id_empleado, estado],
                )