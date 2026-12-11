import os
from datetime import datetime
import bcrypt
from models.session import UserSession
from repositories.auth_repo import AuthRepository
from repositories.caja_repo import CajaRepository
from repositories.usuarios_repo import UsuariosRepository


class PetShopService:
    IVA_RATE = 0.19

    def __init__(self):
        self.auth_repo = AuthRepository()
        self.caja_repo = CajaRepository()
        self.usuarios_repo = UsuariosRepository()

    def autenticar(self, usuario: str, password: str) -> UserSession:
        if not usuario.strip() or not password:
            raise ValueError("Ingrese usuario y contraseña.")

        cred = self.auth_repo.obtener_credenciales(usuario.strip())
        hash_db = cred["clave_hash"].encode("utf-8")

        if not bcrypt.checkpw(password.encode("utf-8"), hash_db):
            raise ValueError("Usuario o contraseña incorrectos.")

        self.auth_repo.registrar_acceso(cred["id_empleado"])
        caja = self.caja_repo.obtener_caja_abierta(cred["id_empleado"])

        return UserSession(
            id_empleado=cred["id_empleado"],
            nombre=cred["nombre"],
            usuario=usuario.strip(),
            rol=cred["rol"],
            id_caja_activa=caja["id_caja"] if caja else None,
        )

    @staticmethod
    def hash_password(password: str) -> str:
        if len(password) < 6:
            raise ValueError("La contraseña debe tener al menos 6 caracteres.")
        return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt()).decode("utf-8")

    def calcular_totales_carrito(self, items: list[dict], descuento: float = 0.0) -> dict:
        subtotal = sum(float(i["precio_unitario"]) * int(i["cantidad"]) for i in items)
        base = max(subtotal - descuento, 0.0)
        impuestos = round(base * self.IVA_RATE, 2)
        total = round(base + impuestos, 2)
        return {
            "subtotal": round(subtotal, 2),
            "descuento": round(descuento, 2),
            "impuestos": impuestos,
            "total": total,
        }

    @staticmethod
    def generar_comprobante_txt(factura: dict, detalles: list[dict]) -> str:
        """Genera un archivo imprimible de factura (RF09) en carpeta facturas_emitidas/."""
        os.makedirs("facturas_emitidas", exist_ok=True)
        num = factura["numero_factura"]
        ruta = os.path.join("facturas_emitidas", f"{num}.txt")

        lineas = [
            "================================================",
            "               PETSHOP MANAGER                  ",
            "        Sistema de Gestion de Ventas            ",
            "================================================",
            f"Factura Nro : {num}",
            f"Fecha       : {factura['fecha_emision']}",
            f"Estado      : {factura['estado']}",
            f"Cliente     : {factura['cliente']} ({factura['documento']})",
            f"Cajero      : {factura['cajero']}",
            f"Metodo Pago : {factura['metodo_pago']}",
            "------------------------------------------------",
            f"{'Producto':<24} {'Cant':>4} {'Precio':>8} {'Subt':>9}",
            "------------------------------------------------",
        ]
        for d in detalles:
            nombre = d["producto"][:23]
            lineas.append(
                f"{nombre:<24} {d['cantidad']:>4} {d['precio_unitario']:>8,.0f} {d['subtotal_linea']:>9,.0f}"
            )
        lineas.extend(
            [
                "------------------------------------------------",
                f"{'Subtotal:':<36} ${factura['subtotal']:>10,.2f}",
                f"{'Descuento:':<36} ${factura['descuento']:>10,.2f}",
                f"{'IVA (19%):':<36} ${factura['impuestos']:>10,.2f}",
                f"{'TOTAL A PAGAR:':<36} ${factura['total']:>10,.2f}",
                "================================================",
                f"Impreso: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
            ]
        )
        with open(ruta, "w", encoding="utf-8") as f:
            f.write("\n".join(lineas))
        return os.path.abspath(ruta)