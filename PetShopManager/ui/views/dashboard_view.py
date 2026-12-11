import flet as ft
from repositories.reportes_repo import ReportesRepository


class DashboardView(ft.Column):
    def __init__(self, session):
        super().__init__(expand=True, scroll=ft.ScrollMode.AUTO, spacing=20)
        self.session = session
        self.repo = ReportesRepository()
        self.cards_row = ft.Row(wrap=True, spacing=16)
        self.tabla_alertas = ft.DataTable(
            columns=[
                ft.DataColumn(ft.Text("SKU")),
                ft.DataColumn(ft.Text("Producto")),
                ft.DataColumn(ft.Text("Stock Actual"), numeric=True),
                ft.DataColumn(ft.Text("Stock Mínimo"), numeric=True),
                ft.DataColumn(ft.Text("Fecha Alerta")),
            ],
            rows=[],
        )
        self.controls = [
            ft.Row(
                alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
                controls=[
                    ft.Text(f"Panel Principal — Bienvenido, {session.nombre}", size=24, weight=ft.FontWeight.BOLD),
                    ft.IconButton(ft.Icons.REFRESH, tooltip="Actualizar", on_click=lambda _: self.cargar_datos(True)),
                ],
            ),
            self.cards_row,
            ft.Card(
                content=ft.Container(
                    padding=20,
                    bgcolor=ft.Colors.WHITE,
                    border_radius=10,
                    content=ft.Column(
                        controls=[
                            ft.Row(
                                controls=[
                                    ft.Icon(ft.Icons.WARNING_AMBER_ROUNDED, color=ft.Colors.ORANGE_700),
                                    ft.Text("Alertas Activas de Inventario Bajo (RF06)", size=18, weight=ft.FontWeight.BOLD),
                                ]
                            ),
                            ft.Row([self.tabla_alertas], scroll=ft.ScrollMode.AUTO),
                        ]
                    ),
                )
            ),
        ]
        self.cargar_datos(actualizar=False)

    def _kpi_card(self, titulo: str, valor: str, icono, color: str):
        return ft.Card(
            elevation=2,
            content=ft.Container(
                width=240,
                padding=20,
                bgcolor=ft.Colors.WHITE,
                border_radius=10,
                content=ft.Row(
                    alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
                    controls=[
                        ft.Column(
                            spacing=4,
                            controls=[
                                ft.Text(titulo, size=13, color="#64748B"),
                                ft.Text(valor, size=22, weight=ft.FontWeight.BOLD, color="#0F172A"),
                            ],
                        ),
                        ft.CircleAvatar(bgcolor=color, content=ft.Icon(icono, color=ft.Colors.WHITE)),
                    ],
                ),
            ),
        )

    def cargar_datos(self, actualizar: bool = True):
        res = self.repo.resumen_dashboard()
        alertas = self.repo.alertas_activas()

        self.cards_row.controls = [
            self._kpi_card("Ventas de Hoy", f"${res['ventas_hoy']:,.0f}", ft.Icons.ATTACH_MONEY, "#1E6F5C"),
            self._kpi_card("Facturas Hoy", str(res["num_ventas_hoy"]), ft.Icons.RECEIPT_LONG, "#2563EB"),
            self._kpi_card("Productos Activos", str(res["total_productos"]), ft.Icons.INVENTORY_2, "#7C3AED"),
            self._kpi_card("Alertas Stock Bajo", str(res["productos_bajo_stock"]), ft.Icons.WARNING, "#DC2626"),
        ]

        self.tabla_alertas.rows = [
            ft.DataRow(
                cells=[
                    ft.DataCell(ft.Text(a["codigo_sku"])),
                    ft.DataCell(ft.Text(a["nombre"])),
                    ft.DataCell(ft.Text(str(a["stock_actual"]), color=ft.Colors.RED_700, weight=ft.FontWeight.BOLD)),
                    ft.DataCell(ft.Text(str(a["stock_minimo"]))),
                    ft.DataCell(ft.Text(str(a["fecha_generacion"])[:16])),
                ]
            )
            for a in alertas
        ]
        if actualizar and self.page:
            self.update()