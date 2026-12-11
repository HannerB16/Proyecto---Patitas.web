import flet as ft
from config.database import parse_oracle_error
from repositories.productos_repo import ProductosRepository


class InventarioView(ft.Column):
    def __init__(self, session, notify):
        super().__init__(expand=True, scroll=ft.ScrollMode.AUTO, spacing=16)
        self.session = session
        self.notify = notify
        self.repo = ProductosRepository()

        self.dd_producto = ft.Dropdown(label="Producto", width=320)
        self.dd_operacion = ft.Dropdown(
            label="Tipo de Movimiento",
            width=220,
            value="ENTRADA_COMPRA",
            options=[
                ft.dropdown.Option("ENTRADA_COMPRA", "Entrada - Compra"),
                ft.dropdown.Option("ENTRADA_DEVOLUCION", "Entrada - Devolución"),
                ft.dropdown.Option("SALIDA_PERDIDA", "Salida - Pérdida"),
                ft.dropdown.Option("AJUSTE", "Ajuste Manual (+/-)"),
            ],
        )
        self.txt_cantidad = ft.TextField(label="Cantidad (use - para restar en Ajuste)", width=230)
        self.txt_obs = ft.TextField(label="Observación", width=260)

        self.tabla_kardex = ft.DataTable(
            columns=[
                ft.DataColumn(ft.Text("ID")),
                ft.DataColumn(ft.Text("Fecha")),
                ft.DataColumn(ft.Text("SKU")),
                ft.DataColumn(ft.Text("Producto")),
                ft.DataColumn(ft.Text("Tipo")),
                ft.DataColumn(ft.Text("Motivo")),
                ft.DataColumn(ft.Text("Cant."), numeric=True),
                ft.DataColumn(ft.Text("Anterior"), numeric=True),
                ft.DataColumn(ft.Text("Nuevo"), numeric=True),
                ft.DataColumn(ft.Text("Responsable")),
                ft.DataColumn(ft.Text("Observación")),
            ],
            rows=[],
        )

        self.controls = [
            ft.Text("Control de Inventario y Kardex (RF05)", size=24, weight=ft.FontWeight.BOLD),
            ft.Card(
                visible=session.rol == "ADMINISTRADOR",
                content=ft.Container(
                    padding=16,
                    bgcolor=ft.Colors.WHITE,
                    border_radius=10,
                    content=ft.Column(
                        spacing=12,
                        controls=[
                            ft.Text("Registrar Movimiento de Inventario", size=16, weight=ft.FontWeight.BOLD),
                            ft.Row(
                                wrap=True,
                                controls=[
                                    self.dd_producto,
                                    self.dd_operacion,
                                    self.txt_cantidad,
                                    self.txt_obs,
                                    ft.Button(
                                        "Aplicar Movimiento",
                                        icon=ft.Icons.SAVE,
                                        style=ft.ButtonStyle(bgcolor="#1E6F5C", color=ft.Colors.WHITE),
                                        on_click=self._registrar_movimiento,
                                    ),
                                ],
                            ),
                        ],
                    ),
                ),
            ),
            ft.Card(
                content=ft.Container(
                    padding=16,
                    bgcolor=ft.Colors.WHITE,
                    border_radius=10,
                    content=ft.Column(
                        controls=[
                            ft.Text("Historial de Movimientos (Kardex)", size=18, weight=ft.FontWeight.BOLD),
                            ft.Row([self.tabla_kardex], scroll=ft.ScrollMode.AUTO),
                        ]
                    ),
                )
            ),
        ]
        self.cargar(actualizar=False)

    def _registrar_movimiento(self, e):
        try:
            id_prod = int(self.dd_producto.value)
            cant = int(self.txt_cantidad.value)
            op = self.dd_operacion.value
            obs = self.txt_obs.value or ""

            if op == "ENTRADA_COMPRA":
                self.repo.registrar_entrada_inventario(self.session.id_empleado, id_prod, cant, "COMPRA", obs)
            elif op == "ENTRADA_DEVOLUCION":
                self.repo.registrar_entrada_inventario(self.session.id_empleado, id_prod, cant, "DEVOLUCION", obs)
            elif op == "SALIDA_PERDIDA":
                self.repo.ajuste_inventario(self.session.id_empleado, id_prod, -abs(cant), "PERDIDA", obs)
            elif op == "AJUSTE":
                self.repo.ajuste_inventario(self.session.id_empleado, id_prod, cant, "AJUSTE", obs)

            self.txt_cantidad.value = ""
            self.txt_obs.value = ""
            self.notify("Movimiento de inventario registrado.")
            self.cargar(True)
        except Exception as ex:
            self.notify(parse_oracle_error(ex), error=True)

    def cargar(self, actualizar: bool = True):
        prods = self.repo.listar_productos("", solo_activos=True)
        self.dd_producto.options = [
            ft.dropdown.Option(str(p["id_producto"]), f"{p['codigo_sku']} - {p['nombre']} (Stock: {p['stock']})")
            for p in prods
        ]
        if prods and not self.dd_producto.value:
            self.dd_producto.value = str(prods[0]["id_producto"])

        movs = self.repo.obtener_kardex()
        self.tabla_kardex.rows = [
            ft.DataRow(
                cells=[
                    ft.DataCell(ft.Text(str(m["id_movimiento"]))),
                    ft.DataCell(ft.Text(str(m["fecha"])[:16])),
                    ft.DataCell(ft.Text(m["codigo_sku"])),
                    ft.DataCell(ft.Text(m["producto"])),
                    ft.DataCell(ft.Text(m["tipo"])),
                    ft.DataCell(ft.Text(m["motivo"])),
                    ft.DataCell(ft.Text(str(m["cantidad"]))),
                    ft.DataCell(ft.Text(str(m["stock_anterior"]))),
                    ft.DataCell(ft.Text(str(m["stock_nuevo"]))),
                    ft.DataCell(ft.Text(m["empleado"])),
                    ft.DataCell(ft.Text(m["observacion"] or "-")),
                ]
            )
            for m in movs
        ]
        if actualizar and self.page:
            self.update()