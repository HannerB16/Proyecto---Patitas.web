import flet as ft
from models.session import UserSession
from ui.views.dashboard_view import DashboardView
from ui.views.pos_view import PosView
from ui.views.productos_view import ProductosView
from ui.views.clientes_view import ClientesView
from ui.views.inventario_view import InventarioView
from ui.views.reportes_view import ReportesView
from ui.views.usuarios_view import UsuariosView
from ui.views.caja_view import CajaView


class AppShell(ft.Row):
    def __init__(self, page: ft.Page, session: UserSession, on_logout):
        super().__init__(expand=True, spacing=0)
        self._page = page
        self.session = session
        self.on_logout = on_logout

        # Definición de módulos disponibles según el rol (RNF04)
        self.menu_items = self._build_menu_for_role(session.rol)
        self.content_area = ft.Container(expand=True, padding=24, bgcolor="#F4F6F9")

        self.rail = ft.NavigationRail(
            selected_index=0,
            label_type=ft.NavigationRailLabelType.ALL,
            min_width=105,
            bgcolor="#1E293B",
            indicator_color="#1E6F5C",
            selected_label_text_style=ft.TextStyle(color=ft.Colors.WHITE, weight=ft.FontWeight.BOLD),
            unselected_label_text_style=ft.TextStyle(color="#94A3B8"),
            leading=ft.Container(
                padding=15,
                content=ft.Column(
                    horizontal_alignment=ft.CrossAxisAlignment.CENTER,
                    controls=[
                        ft.Icon(ft.Icons.PETS, color="#34D399", size=34),
                        ft.Text("PetShop", color=ft.Colors.WHITE, weight=ft.FontWeight.BOLD, size=13),
                        ft.Text(session.rol, color="#34D399", size=10),
                    ],
                ),
            ),
            trailing=ft.IconButton(
                icon=ft.Icons.LOGOUT,
                icon_color=ft.Colors.RED_300,
                tooltip="Cerrar Sesión",
                on_click=lambda _: self.on_logout(),
            ),
            destinations=[
                ft.NavigationRailDestination(
                    icon=ft.Icon(item["icon"], color="#94A3B8"),
                    selected_icon=ft.Icon(item["icon"], color=ft.Colors.WHITE),
                    label=item["label"],
                )
                for item in self.menu_items
            ],
            on_change=self._on_nav_change,
        )

        self.controls = [self.rail, self.content_area]
        self._load_view(0)

    def notify(self, mensaje: str, error: bool = False):
        snack = ft.SnackBar(
            content=ft.Text(mensaje, color=ft.Colors.WHITE),
            bgcolor=ft.Colors.RED_700 if error else "#1E6F5C",
            open=True,
        )
        self._page.overlay.append(snack)
        self._page.update()

    def _build_menu_for_role(self, rol: str) -> list[dict]:
        todos = [
            {"key": "dashboard", "label": "Dashboard", "icon": ft.Icons.DASHBOARD, "roles": ["ADMINISTRADOR", "CAJERO", "SUPERVISOR"]},
            {"key": "pos", "label": "Punto Venta", "icon": ft.Icons.POINT_OF_SALE, "roles": ["ADMINISTRADOR", "CAJERO"]},
            {"key": "caja", "label": "Caja", "icon": ft.Icons.ACCOUNT_BALANCE_WALLET, "roles": ["ADMINISTRADOR", "CAJERO"]},
            {"key": "productos", "label": "Productos", "icon": ft.Icons.INVENTORY_2, "roles": ["ADMINISTRADOR", "SUPERVISOR"]},
            {"key": "clientes", "label": "Clientes", "icon": ft.Icons.PEOPLE, "roles": ["ADMINISTRADOR", "CAJERO"]},
            {"key": "inventario", "label": "Inventario", "icon": ft.Icons.SWAP_VERT, "roles": ["ADMINISTRADOR", "SUPERVISOR"]},
            {"key": "reportes", "label": "Reportes", "icon": ft.Icons.BAR_CHART, "roles": ["ADMINISTRADOR", "SUPERVISOR"]},
            {"key": "usuarios", "label": "Usuarios", "icon": ft.Icons.ADMIN_PANEL_SETTINGS, "roles": ["ADMINISTRADOR"]},
        ]
        return [m for m in todos if rol in m["roles"]]

    def _on_nav_change(self, e):
        self._load_view(e.control.selected_index)

    def _load_view(self, idx: int):
        key = self.menu_items[idx]["key"]
        views = {
            "dashboard": lambda: DashboardView(self.session),
            "pos": lambda: PosView(self.session, self.notify, self._page),
            "caja": lambda: CajaView(self.session, self.notify),
            "productos": lambda: ProductosView(self.session, self.notify, self._page),
            "clientes": lambda: ClientesView(self.session, self.notify, self._page),
            "inventario": lambda: InventarioView(self.session, self.notify),
            "reportes": lambda: ReportesView(self.session),
            "usuarios": lambda: UsuariosView(self.session, self.notify, self._page),
        }
        self.content_area.content = views[key]()
        if self._page:
            self._page.update()