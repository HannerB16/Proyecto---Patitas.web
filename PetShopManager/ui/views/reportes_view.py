import flet as ft
from repositories.reportes_repo import ReportesRepository


class ReportesView(ft.Column):
    def __init__(self, session):
        super().__init__(expand=True, scroll=ft.ScrollMode.AUTO, spacing=16)
        self.repo = ReportesRepository()

        self.dd_reporte = ft.Dropdown(
            label="Seleccione el Reporte (RF13 - RF16)",
            width=360,
            value="ventas_diarias",
            options=[
                ft.dropdown.Option("ventas_diarias", "RF13 - Ventas Diarias"),
                ft.dropdown.Option("ventas_mensuales", "RF13 - Ventas Mensuales"),
                ft.dropdown.Option("ventas_producto", "RF13 - Ventas por Producto"),
                ft.dropdown.Option("ventas_cliente", "RF13 - Ventas por Cliente"),
                ft.dropdown.Option("ventas_cajero", "RF13 - Ventas por Cajero"),
                ft.dropdown.Option("inv_actual", "RF14 - Inventario Actual Valorizado"),
                ft.dropdown.Option("bajo_stock", "RF14 - Productos con Bajo Stock"),
                ft.dropdown.Option("mas_vendidos", "RF14 - Productos Más Vendidos"),
                ft.dropdown.Option("menos_rotacion", "RF14 - Productos de Menor Rotación"),
                ft.dropdown.Option("ing_diarios", "RF15 - Ingresos y Ganancia Diaria"),
                ft.dropdown.Option("ing_mensuales", "RF15 - Ingresos y Ganancia Mensual"),
                ft.dropdown.Option("ganancia_prod", "RF15 - Ganancia por Producto"),
                ft.dropdown.Option("auditoria", "RF16 - Log de Auditoría del Sistema"),
            ],
        )
        self.dd_reporte.on_change = lambda _: self.cargar_reporte(True)

        self.contenedor_tabla = ft.Container(padding=16, bgcolor=ft.Colors.WHITE, border_radius=10)

        self.controls = [
            ft.Text("Reportes Gerenciales y Auditoría", size=24, weight=ft.FontWeight.BOLD),
            ft.Row(
                [
                    self.dd_reporte,
                    ft.Button(
                        "Ver Reporte",
                        icon=ft.Icons.SEARCH,
                        on_click=lambda _: self.cargar_reporte(True),
                    ),
                    ft.IconButton(ft.Icons.REFRESH, on_click=lambda _: self.cargar_reporte(True)),
                ]
            ),
            ft.Card(content=self.contenedor_tabla),
        ]
        self.cargar_reporte(actualizar=False)

    def cargar_reporte(self, actualizar: bool = True):
        mapa = {
            "ventas_diarias": self.repo.ventas_diarias,
            "ventas_mensuales": self.repo.ventas_mensuales,
            "ventas_producto": self.repo.ventas_por_producto,
            "ventas_cliente": self.repo.ventas_por_cliente,
            "ventas_cajero": self.repo.ventas_por_cajero,
            "inv_actual": self.repo.inventario_actual,
            "bajo_stock": self.repo.productos_bajo_stock,
            "mas_vendidos": self.repo.productos_mas_vendidos,
            "menos_rotacion": self.repo.productos_menos_rotacion,
            "ing_diarios": self.repo.ingresos_diarios,
            "ing_mensuales": self.repo.ingresos_mensuales,
            "ganancia_prod": self.repo.ganancia_por_producto,
            "auditoria": self.repo.auditoria,
        }
        datos = mapa[self.dd_reporte.value]()
        if not datos:
            self.contenedor_tabla.content = ft.Text("No hay registros para este reporte.")
        else:
            columnas = list(datos[0].keys())
            dt = ft.DataTable(
                columns=[ft.DataColumn(ft.Text(c.replace("_", " ").upper())) for c in columnas],
                rows=[
                    ft.DataRow(
                        cells=[
                            ft.DataCell(
                                ft.Text(
                                    f"{fila[c]:,.2f}"
                                    if isinstance(fila[c], float)
                                    else str(fila[c] if fila[c] is not None else "-")[:45]
                                )
                            )
                            for c in columnas
                        ]
                    )
                    for fila in datos
                ],
            )
            self.contenedor_tabla.content = ft.Row([dt], scroll=ft.ScrollMode.AUTO)

        if actualizar and self.page:
            self.update()