import os
import flet as ft
from config.database import parse_oracle_error
from repositories.productos_repo import ProductosRepository
from repositories.clientes_repo import ClientesRepository
from repositories.ventas_repo import VentasRepository
from services.petshop_service import PetShopService


class PosView(ft.Column):
    def __init__(self, session, notify, app_page: ft.Page):
        super().__init__(expand=True, scroll=ft.ScrollMode.AUTO, spacing=16)
        self.session = session
        self.notify = notify
        self._page = app_page
        self.prod_repo = ProductosRepository()
        self.cli_repo = ClientesRepository()
        self.ventas_repo = VentasRepository()
        self.service = PetShopService()

        self.carrito: dict[int, dict] = {}

        self.txt_buscar = ft.TextField(
            label="Buscar producto por SKU o nombre...",
            prefix_icon=ft.Icons.SEARCH,
            expand=True,
            on_change=lambda _: self._filtrar_productos(True),
        )
        self.lista_productos = ft.ListView(height=230, spacing=6)

        self.dd_cliente = ft.Dropdown(label="Cliente", width=300)
        self.dd_metodo = ft.Dropdown(
            label="Método de Pago",
            width=190,
            value="EFECTIVO",
            options=[
                ft.dropdown.Option("EFECTIVO"),
                ft.dropdown.Option("TARJETA"),
                ft.dropdown.Option("TRANSFERENCIA"),
                ft.dropdown.Option("MIXTO"),
            ],
        )
        self.dd_metodo.on_change = self._toggle_pago_mixto

        self.txt_descuento = ft.TextField(
            label="Descuento ($)",
            value="0",
            width=140,
            on_change=lambda _: self._refrescar_carrito(True),
        )

        self.txt_mixto_efectivo = ft.TextField(label="Monto Efectivo", value="0", width=150)
        self.txt_mixto_tarjeta = ft.TextField(label="Monto Tarjeta", value="0", width=150)
        self.txt_mixto_transf = ft.TextField(label="Monto Transferencia", value="0", width=160)
        self.row_mixto = ft.Row(
            visible=False,
            controls=[self.txt_mixto_efectivo, self.txt_mixto_tarjeta, self.txt_mixto_transf],
        )

        self.tabla_carrito = ft.DataTable(
            columns=[
                ft.DataColumn(ft.Text("Producto")),
                ft.DataColumn(ft.Text("Precio"), numeric=True),
                ft.DataColumn(ft.Text("Cant."), numeric=True),
                ft.DataColumn(ft.Text("Subtotal"), numeric=True),
                ft.DataColumn(ft.Text("Quitar")),
            ],
            rows=[],
        )
        self.lbl_totales = ft.Text(
            "Subtotal: $0 | IVA (19%): $0 | Total: $0",
            size=16,
            weight=ft.FontWeight.BOLD,
        )

        self.tabla_facturas = ft.DataTable(
            columns=[
                ft.DataColumn(ft.Text("Factura")),
                ft.DataColumn(ft.Text("Fecha")),
                ft.DataColumn(ft.Text("Cliente")),
                ft.DataColumn(ft.Text("Método")),
                ft.DataColumn(ft.Text("Total"), numeric=True),
                ft.DataColumn(ft.Text("Estado")),
                ft.DataColumn(ft.Text("Acciones")),
            ],
            rows=[],
        )

        self.controls = [
            ft.Text("Punto de Venta (POS) y Facturación (RF07 - RF10)", size=24, weight=ft.FontWeight.BOLD),
            ft.ResponsiveRow(
                controls=[
                    ft.Card(
                        col={"md": 5},
                        content=ft.Container(
                            padding=16,
                            bgcolor=ft.Colors.WHITE,
                            border_radius=10,
                            content=ft.Column(
                                controls=[
                                    ft.Text("1. Catálogo Rápido", size=16, weight=ft.FontWeight.BOLD),
                                    self.txt_buscar,
                                    self.lista_productos,
                                ]
                            ),
                        ),
                    ),
                    ft.Card(
                        col={"md": 7},
                        content=ft.Container(
                            padding=16,
                            bgcolor=ft.Colors.WHITE,
                            border_radius=10,
                            content=ft.Column(
                                spacing=12,
                                controls=[
                                    ft.Text("2. Carrito de Venta", size=16, weight=ft.FontWeight.BOLD),
                                    ft.Row(wrap=True, controls=[self.dd_cliente, self.dd_metodo, self.txt_descuento]),
                                    self.row_mixto,
                                    ft.Row([self.tabla_carrito], scroll=ft.ScrollMode.AUTO),
                                    self.lbl_totales,
                                    ft.Button(
                                        "Confirmar Venta y Generar Factura",
                                        icon=ft.Icons.CHECK_CIRCLE,
                                        style=ft.ButtonStyle(bgcolor="#1E6F5C", color=ft.Colors.WHITE),
                                        on_click=self._confirmar_venta,
                                    ),
                                ],
                            ),
                        ),
                    ),
                ]
            ),
            ft.Card(
                content=ft.Container(
                    padding=16,
                    bgcolor=ft.Colors.WHITE,
                    border_radius=10,
                    content=ft.Column(
                        controls=[
                            ft.Text("Facturas Emitidas (Imprimir / Anular)", size=18, weight=ft.FontWeight.BOLD),
                            ft.Row([self.tabla_facturas], scroll=ft.ScrollMode.AUTO),
                        ]
                    ),
                )
            ),
        ]
        self._cargar_inicial()

    def _cargar_inicial(self):
        clientes = self.cli_repo.buscar_clientes("")
        self.dd_cliente.options = [
            ft.dropdown.Option(str(c["id_cliente"]), f"{c['documento']} - {c['nombre_completo']}")
            for c in clientes
        ]
        if clientes:
            self.dd_cliente.value = str(clientes[0]["id_cliente"])
        self._filtrar_productos(actualizar=False)
        self._cargar_facturas(actualizar=False)

    def _toggle_pago_mixto(self, e):
        self.row_mixto.visible = self.dd_metodo.value == "MIXTO"
        if self.page:
            self.update()

    def _filtrar_productos(self, actualizar: bool = True):
        prods = self.prod_repo.listar_productos(self.txt_buscar.value or "", solo_activos=True)
        self.lista_productos.controls = [
            ft.ListTile(
                title=ft.Text(f"{p['codigo_sku']} - {p['nombre']}"),
                subtitle=ft.Text(f"Precio: ${p['precio_unitario']:,.0f} | Stock: {p['stock']}"),
                trailing=ft.IconButton(
                    ft.Icons.ADD_SHOPPING_CART,
                    icon_color="#1E6F5C",
                    disabled=p["stock"] <= 0,
                    on_click=lambda e, prod=p: self._agregar_al_carrito(prod),
                ),
            )
            for p in prods
        ]
        if actualizar and self.page:
            self.update()

    def _agregar_al_carrito(self, prod: dict):
        pid = prod["id_producto"]
        actual = self.carrito.get(pid, {"cantidad": 0})["cantidad"]
        if actual + 1 > prod["stock"]:
            self.notify(f"Stock máximo disponible para {prod['nombre']}: {prod['stock']}", error=True)
            return
        self.carrito[pid] = {
            "id_producto": pid,
            "nombre": prod["nombre"],
            "precio_unitario": float(prod["precio_unitario"]),
            "cantidad": actual + 1,
        }
        self._refrescar_carrito(True)

    def _quitar_del_carrito(self, pid: int):
        self.carrito.pop(pid, None)
        self._refrescar_carrito(True)

    def _refrescar_carrito(self, actualizar: bool = True):
        items = list(self.carrito.values())
        self.tabla_carrito.rows = [
            ft.DataRow(
                cells=[
                    ft.DataCell(ft.Text(it["nombre"])),
                    ft.DataCell(ft.Text(f"${it['precio_unitario']:,.0f}")),
                    ft.DataCell(ft.Text(str(it["cantidad"]))),
                    ft.DataCell(ft.Text(f"${it['precio_unitario'] * it['cantidad']:,.0f}")),
                    ft.DataCell(
                        ft.IconButton(
                            ft.Icons.DELETE_OUTLINE,
                            icon_color=ft.Colors.RED_600,
                            on_click=lambda e, pid=it["id_producto"]: self._quitar_del_carrito(pid),
                        )
                    ),
                ]
            )
            for it in items
        ]
        try:
            desc = float(self.txt_descuento.value or 0)
        except ValueError:
            desc = 0.0
        tot = self.service.calcular_totales_carrito(items, desc)
        self.lbl_totales.value = (
            f"Subtotal: ${tot['subtotal']:,.0f} | Descuento: ${tot['descuento']:,.0f} | "
            f"IVA (19%): ${tot['impuestos']:,.0f} | TOTAL: ${tot['total']:,.0f}"
        )
        if actualizar and self.page:
            self.update()

    def _confirmar_venta(self, e):
        if not self.carrito:
            self.notify("Agrega al menos un producto al carrito.", error=True)
            return
        try:
            desc = float(self.txt_descuento.value or 0)
            metodo = self.dd_metodo.value
            pagos_mixtos = None
            if metodo == "MIXTO":
                pagos_mixtos = []
                for m, campo in [
                    ("EFECTIVO", self.txt_mixto_efectivo),
                    ("TARJETA", self.txt_mixto_tarjeta),
                    ("TRANSFERENCIA", self.txt_mixto_transf),
                ]:
                    val = float(campo.value or 0)
                    if val > 0:
                        pagos_mixtos.append({"metodo": m, "monto": val})

            res = self.ventas_repo.registrar_venta(
                id_cliente=int(self.dd_cliente.value),
                id_empleado=self.session.id_empleado,
                metodo_pago=metodo,
                items=list(self.carrito.values()),
                descuento=desc,
                pagos_mixtos=pagos_mixtos,
            )
            self.carrito.clear()
            self.txt_descuento.value = "0"
            self._refrescar_carrito(True)
            self._filtrar_productos(True)
            self._cargar_facturas(True)
            self.notify(f"Venta #{res['id_venta']} registrada. Factura: {res['numero_factura']}")
        except Exception as ex:
            self.notify(parse_oracle_error(ex), error=True)

    def _imprimir_factura(self, factura: dict):
        detalles = self.ventas_repo.obtener_detalle_factura(factura["id_venta"])
        ruta = self.service.generar_comprobante_txt(factura, detalles)
        self.notify(f"Factura exportada lista para imprimir en: {ruta}")
        if os.name == "nt":
            os.startfile(ruta)

    def _dialogo_anular(self, factura: dict):
        txt_motivo = ft.TextField(label="Motivo de anulación", autofocus=True)

        def cerrar_dlg(_=None):
            dlg.open = False
            self._page.update()

        def confirmar(e):
            try:
                self.ventas_repo.anular_factura(
                    self.session.id_empleado, factura["id_factura"], txt_motivo.value or ""
                )
                cerrar_dlg()
                self._filtrar_productos(True)
                self._cargar_facturas(True)
                self.notify(f"Factura {factura['numero_factura']} anulada y stock repuesto.")
            except Exception as ex:
                self.notify(parse_oracle_error(ex), error=True)

        dlg = ft.AlertDialog(
            title=ft.Text(f"Anular {factura['numero_factura']}"),
            content=txt_motivo,
            actions=[
                ft.TextButton("Cancelar", on_click=cerrar_dlg),
                ft.Button("Confirmar Anulación", on_click=confirmar),
            ],
        )
        self._page.overlay.append(dlg)
        dlg.open = True
        self._page.update()

    def _cargar_facturas(self, actualizar: bool = True):
        facturas = self.ventas_repo.listar_facturas()
        self.tabla_facturas.rows = [
            ft.DataRow(
                cells=[
                    ft.DataCell(ft.Text(f["numero_factura"])),
                    ft.DataCell(ft.Text(str(f["fecha_emision"])[:16])),
                    ft.DataCell(ft.Text(f["cliente"])),
                    ft.DataCell(ft.Text(f["metodo_pago"])),
                    ft.DataCell(ft.Text(f"${f['total']:,.0f}")),
                    ft.DataCell(
                        ft.Text(
                            f["estado"],
                            color=ft.Colors.GREEN_700 if f["estado"] == "EMITIDA" else ft.Colors.RED_700,
                            weight=ft.FontWeight.BOLD,
                        )
                    ),
                    ft.DataCell(
                        ft.Row(
                            controls=[
                                ft.IconButton(
                                    ft.Icons.PRINT,
                                    tooltip="Imprimir Factura",
                                    on_click=lambda e, fac=f: self._imprimir_factura(fac),
                                ),
                                ft.IconButton(
                                    ft.Icons.CANCEL_OUTLINED,
                                    tooltip="Anular Factura (Admin)",
                                    icon_color=ft.Colors.RED_600,
                                    visible=self.session.rol == "ADMINISTRADOR" and f["estado"] == "EMITIDA",
                                    on_click=lambda e, fac=f: self._dialogo_anular(fac),
                                ),
                            ]
                        )
                    ),
                ]
            )
            for f in facturas
        ]
        if actualizar and self.page:
            self.update()