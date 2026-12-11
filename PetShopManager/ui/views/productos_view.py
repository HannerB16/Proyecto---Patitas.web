import flet as ft
from config.database import parse_oracle_error
from repositories.productos_repo import ProductosRepository


class ProductosView(ft.Column):
    def __init__(self, session, notify, app_page: ft.Page):
        super().__init__(expand=True, scroll=ft.ScrollMode.AUTO, spacing=16)
        self.session = session
        self.notify = notify
        self._page = app_page
        self.repo = ProductosRepository()

        self.txt_buscar = ft.TextField(
            label="Buscar por SKU o nombre",
            prefix_icon=ft.Icons.SEARCH,
            width=320,
            on_change=lambda _: self.cargar(True),
        )
        self.tabla = ft.DataTable(
            columns=[
                ft.DataColumn(ft.Text("SKU")),
                ft.DataColumn(ft.Text("Producto")),
                ft.DataColumn(ft.Text("Categoría")),
                ft.DataColumn(ft.Text("Compra"), numeric=True),
                ft.DataColumn(ft.Text("Venta"), numeric=True),
                ft.DataColumn(ft.Text("Stock"), numeric=True),
                ft.DataColumn(ft.Text("Mínimo"), numeric=True),
                ft.DataColumn(ft.Text("Estado")),
                ft.DataColumn(ft.Text("Acciones")),
            ],
            rows=[],
        )

        self.controls = [
            ft.Row(
                alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
                controls=[
                    ft.Text("Gestión de Productos (RF04)", size=24, weight=ft.FontWeight.BOLD),
                    ft.Row(
                        controls=[
                            ft.Button(
                                "Nueva Categoría",
                                icon=ft.Icons.CATEGORY,
                                visible=session.rol == "ADMINISTRADOR",
                                on_click=lambda _: self._dialogo_categoria(),
                            ),
                            ft.Button(
                                "Nuevo Producto",
                                icon=ft.Icons.ADD,
                                style=ft.ButtonStyle(bgcolor="#1E6F5C", color=ft.Colors.WHITE),
                                visible=session.rol == "ADMINISTRADOR",
                                on_click=lambda _: self._dialogo_producto(),
                            ),
                        ]
                    ),
                ],
            ),
            self.txt_buscar,
            ft.Card(
                content=ft.Container(
                    padding=16,
                    bgcolor=ft.Colors.WHITE,
                    border_radius=10,
                    content=ft.Row([self.tabla], scroll=ft.ScrollMode.AUTO),
                )
            ),
        ]
        self.cargar(actualizar=False)

    def _dialogo_categoria(self):
        txt_cat = ft.TextField(label="Nombre de Categoría", autofocus=True)

        def cerrar_dlg(_=None):
            dlg.open = False
            self._page.update()

        def guardar(e):
            try:
                self.repo.crear_categoria(self.session.id_empleado, txt_cat.value)
                cerrar_dlg()
                self.notify("Categoría creada.")
            except Exception as ex:
                self.notify(parse_oracle_error(ex), error=True)

        dlg = ft.AlertDialog(
            title=ft.Text("Nueva Categoría"),
            content=txt_cat,
            actions=[
                ft.TextButton("Cancelar", on_click=cerrar_dlg),
                ft.Button("Guardar", on_click=guardar),
            ],
        )
        self._page.overlay.append(dlg)
        dlg.open = True
        self._page.update()

    def _dialogo_producto(self, prod: dict = None):
        cats = self.repo.listar_categorias()
        dd_cat = ft.Dropdown(
            label="Categoría",
            value=str(prod["id_categoria"]) if prod else (str(cats[0]["id_categoria"]) if cats else None),
            options=[ft.dropdown.Option(str(c["id_categoria"]), c["nombre"]) for c in cats],
        )
        txt_sku = ft.TextField(label="Código SKU", value=prod["codigo_sku"] if prod else "", disabled=bool(prod))
        txt_nom = ft.TextField(label="Nombre", value=prod["nombre"] if prod else "")
        txt_desc = ft.TextField(label="Descripción", value=(prod["descripcion"] or "") if prod else "")
        txt_pres = ft.TextField(label="Presentación", value=prod["presentacion"] if prod else "Unidad")
        txt_comp = ft.TextField(label="Precio Compra", value=str(prod["precio_compra"]) if prod else "")
        txt_vent = ft.TextField(label="Precio Venta", value=str(prod["precio_unitario"]) if prod else "")
        txt_st_ini = ft.TextField(label="Stock Inicial", value="0", visible=not bool(prod))
        txt_st_min = ft.TextField(label="Stock Mínimo", value=str(prod["stock_minimo"]) if prod else "5")

        def cerrar_dlg(_=None):
            dlg.open = False
            self._page.update()

        def guardar(e):
            try:
                if not prod:
                    self.repo.crear_producto(
                        self.session.id_empleado,
                        int(dd_cat.value),
                        txt_sku.value,
                        txt_nom.value,
                        txt_desc.value,
                        txt_pres.value,
                        float(txt_comp.value),
                        float(txt_vent.value),
                        int(txt_st_ini.value),
                        int(txt_st_min.value),
                    )
                    self.notify("Producto creado correctamente.")
                else:
                    self.repo.editar_producto(
                        self.session.id_empleado,
                        prod["id_producto"],
                        int(dd_cat.value),
                        txt_nom.value,
                        txt_desc.value,
                        txt_pres.value,
                        float(txt_comp.value),
                        float(txt_vent.value),
                        int(txt_st_min.value),
                    )
                    self.notify("Producto actualizado.")
                cerrar_dlg()
                self.cargar(True)
            except Exception as ex:
                self.notify(parse_oracle_error(ex), error=True)

        dlg = ft.AlertDialog(
            title=ft.Text("Editar Producto" if prod else "Nuevo Producto"),
            content=ft.Container(
                width=420,
                content=ft.Column(
                    tight=True,
                    scroll=ft.ScrollMode.AUTO,
                    controls=[dd_cat, txt_sku, txt_nom, txt_desc, txt_pres, txt_comp, txt_vent, txt_st_ini, txt_st_min],
                ),
            ),
            actions=[
                ft.TextButton("Cancelar", on_click=cerrar_dlg),
                ft.Button("Guardar", on_click=guardar),
            ],
        )
        self._page.overlay.append(dlg)
        dlg.open = True
        self._page.update()

    def _toggle_estado(self, prod: dict):
        nuevo = "INACTIVO" if prod["estado"] == "ACTIVO" else "ACTIVO"
        try:
            self.repo.cambiar_estado_producto(self.session.id_empleado, prod["id_producto"], nuevo)
            self.notify(f"Estado cambiado a {nuevo}.")
            self.cargar(True)
        except Exception as ex:
            self.notify(parse_oracle_error(ex), error=True)

    def cargar(self, actualizar: bool = True):
        prods = self.repo.listar_productos(self.txt_buscar.value or "", solo_activos=False)
        es_admin = self.session.rol == "ADMINISTRADOR"
        self.tabla.rows = [
            ft.DataRow(
                cells=[
                    ft.DataCell(ft.Text(p["codigo_sku"])),
                    ft.DataCell(ft.Text(p["nombre"])),
                    ft.DataCell(ft.Text(p["categoria"])),
                    ft.DataCell(ft.Text(f"${p['precio_compra']:,.0f}")),
                    ft.DataCell(ft.Text(f"${p['precio_unitario']:,.0f}")),
                    ft.DataCell(
                        ft.Text(
                            str(p["stock"]),
                            color=ft.Colors.RED_700 if p["stock"] <= p["stock_minimo"] else ft.Colors.BLACK,
                            weight=ft.FontWeight.BOLD,
                        )
                    ),
                    ft.DataCell(ft.Text(str(p["stock_minimo"]))),
                    ft.DataCell(ft.Text(p["estado"])),
                    ft.DataCell(
                        ft.Row(
                            visible=es_admin,
                            controls=[
                                ft.IconButton(ft.Icons.EDIT, on_click=lambda e, pr=p: self._dialogo_producto(pr)),
                                ft.IconButton(
                                    ft.Icons.DELETE if p["estado"] == "ACTIVO" else ft.Icons.RESTORE,
                                    tooltip="Activar / Desactivar (Eliminación lógica)",
                                    on_click=lambda e, pr=p: self._toggle_estado(pr),
                                ),
                            ],
                        )
                    ),
                ]
            )
            for p in prods
        ]
        if actualizar and self.page:
            self.update()