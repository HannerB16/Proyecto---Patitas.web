import oracledb
from config.database import DatabaseConnection


class AuthRepository:
    def obtener_credenciales(self, usuario: str) -> dict:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                out_id = cur.var(oracledb.NUMBER)
                out_nombre = cur.var(oracledb.STRING)
                out_rol = cur.var(oracledb.STRING)
                out_hash = cur.var(oracledb.STRING)

                cur.callproc(
                    "pkg_patitas.sp_login",
                    [usuario, out_id, out_nombre, out_rol, out_hash],
                )
                return {
                    "id_empleado": int(out_id.getvalue()),
                    "nombre": out_nombre.getvalue(),
                    "rol": out_rol.getvalue(),
                    "clave_hash": out_hash.getvalue(),
                }

    def registrar_acceso(self, id_empleado: int) -> None:
        with DatabaseConnection.get_connection() as conn:
            with conn.cursor() as cur:
                cur.callproc("pkg_patitas.sp_registrar_acceso", [id_empleado])