from dataclasses import dataclass
from typing import Optional


@dataclass
class UserSession:
    id_empleado: int
    nombre: str
    usuario: str
    rol: str  # ADMINISTRADOR, CAJERO, SUPERVISOR
    id_caja_activa: Optional[int] = None