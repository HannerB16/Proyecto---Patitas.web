import flet as ft
from config.database import parse_oracle_error
from repositories.clientes_repo import ClientesRepository


class ClientesView(ft.Column):
    def __init__(self, session, notify, app_page: ft.Page):
        super().__init__(expand=True, scroll=ft.ScrollMode.AUTO, spacing=16)
        self.session = session
        self.notify = notify
        self._page = app_page
        self.repo = ClientesRepository()

        self.txt_buscar = ft.TextField(
            label="Buscar cliente por documento o nombre",
            prefix_icon=ft.Icons.SEARCH,
            width=340,
            on_change=lambda _: self.cargar(True),
        )
        self.tabla = ft.DataTable(
            columns=[
                ft.DataColumn(ft.Text("Documento")),
                ft.DataColumn(ft.Text("Nombre Completo")),
                ft.DataColumn(ft.Text("Teléfono")),
                ft.DataColumn(ft.Text("Correo")),
                ft.DataColumn(ft.Text("Dirección")),
                ft.DataColumn(ft.Text("Acciones")),
            ],
            rows=[],
        )

        self.controls = [
            ft.Row(
                alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
                controls=[
                    ft.Text("Gestión de Clientes y Mascotas (RF03)", size=24, weight=ft.FontWeight.BOLD),
                    ft.Button(
                        "Nuevo Cliente",
                        icon=ft.Icons.PERSON_ADD,
                        style=ft.ButtonStyle(bgcolor="#1E6F5C", color=ft.Colors.WHITE),
                        on_click=lambda _: self._dialogo_cliente(),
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

    def _dialogo_cliente(self, cli: dict = None):
        txt_doc = ft.TextField(label="Documento", value=cli["documento"] if cli else "", disabled=bool(cli))
        txt_nom = ft.TextField(label="Nombre Completo", value=cli["nombre_completo"] if cli else "")
        txt_tel = ft.TextField(label="Teléfono", value=(cli["telefono"] or "") if cli else "")
        txt_cor = ft.TextField(label="Correo", value=cli["correo"] if cli else "")
        txt_dir = ft.TextField(label="Dirección", value=(cli["direccion"] or "") if cli else "")

        def cerrar_dlg(_=None):
            dlg.open = False
            self._page.update()

        def guardar(e):
            try:
                if not cli:
                    self.repo.crear_cliente(
                        self.session.id_empleado,
                        txt_doc.value,
                        txt_nom.value,
                        txt_tel.value,
                        txt_cor.value,
                        txt_dir.value,
                    )
                    self.notify("Cliente registrado.")
                else:
                    self.repo.editar_cliente(
                        self.session.id_empleado,
                        cli["id_cliente"],
                        txt_nom.value,
                        txt_tel.value,
                        txt_cor.value,
                        txt_dir.value,
                    )
                    self.notify("Cliente actualizado.")
                cerrar_dlg()
                self.cargar(True)
            except Exception as ex:
                self.notify(parse_oracle_error(ex), error=True)

        dlg = ft.AlertDialog(
            title=ft.Text("Editar Cliente" if cli else "Nuevo Cliente"),
            content=ft.Column(tight=True, controls=[txt_doc, txt_nom, txt_tel, txt_cor, txt_dir]),
            actions=[
                ft.TextButton("Cancelar", on_click=cerrar_dlg),
                ft.Button("Guardar", on_click=guardar),
            ],
        )
        self._page.overlay.append(dlg)
        dlg.open = True
        self._page.update()

    def _ver_historial_y_mascotas(self, cli: dict):
        mascotas = self.repo.listar_mascotas_cliente(cli["id_cliente"])
        compras = self.repo.obtener_historial_compras(cli["id_cliente"])

        txt_m_nom = ft.TextField(label="Nombre Mascota", width=150)
        txt_m_esp = ft.TextField(label="Especie (Perro/Gato...)", width=150)
        txt_m_raz = ft.TextField(label="Raza", width=140)
        col_mascotas = ft.Column(
            controls=[ft.Text(f"• {m['nombre']} ({m['especie']} - {m['raza'] or 'N/A'})") for m in mascotas]
        )

        def cerrar_dlg(_=None):
            dlg.open = False
            self._page.update()

        def agregar_mascota(e):
            try:
                self.repo.crear_mascota(
                    self.session.id_empleado,
                    cli["id_cliente"],
                    txt_m_nom.value,
                    txt_m_esp.value,
                    txt_m_raz.value,
                )
                self.notify("Mascota registrada.")
                cerrar_dlg()
            except Exception as ex:
                self.notify(parse_oracle_error(ex), error=True)

        col_compras = ft.Column(
            height=220,
            scroll=ft.ScrollMode.AUTO,
            controls=[
                ft.Text(
                    f"{str(c['fecha_venta'])[:10]} | {c['numero_factura']} | {c['producto']} x{c['cantidad']} = ${c['subtotal_linea']:,.0f} ({c['estado']})"
                )
                for c in compras
            ]
            or [ft.Text("Sin compras registradas.")],
        )

        dlg = ft.AlertDialog(
            title=ft.Text(f"Ficha de {cli['nombre_completo']}"),
            content=ft.Container(
                width=550,
                content=ft.Column(
                    tight=True,
                    controls=[
                        ft.Text("Mascotas Registradas:", weight=ft.FontWeight.BOLD),
                        col_mascotas,
                        ft.Row([txt_m_nom, txt_m_esp, txt_m_raz, ft.IconButton(ft.Icons.ADD, on_click=agregar_mascota)]),
                        ft.Divider(),
                        ft.Text("Historial de Compras:", weight=ft.FontWeight.BOLD),
                        col_compras,
                    ],
                ),
            ),
            actions=[ft.TextButton("Cerrar", on_click=cerrar_dlg)],
        )
        self._page.overlay.append(dlg)
        dlg.open = True
        self._page.update()

    def cargar(self, actualizar: bool = True):
        clientes = self.repo.buscar_clientes(self.txt_buscar.value or "")
        self.tabla.rows = [
            ft.DataRow(
                cells=[
                    ft.DataCell(ft.Text(c["documento"])),
                    ft.DataCell(ft.Text(c["nombre_completo"])),
                    ft.DataCell(ft.Text(c["telefono"] or "-")),
                    ft.DataCell(ft.Text(c["correo"])),
                    ft.DataCell(ft.Text(c["direccion"] or "-")),
                    ft.DataCell(
                        ft.Row(
                            controls=[
                                ft.IconButton(ft.Icons.EDIT, on_click=lambda e, cl=c: self._dialogo_cliente(cl)),
                                ft.IconButton(
                                    ft.Icons.HISTORY,
                                    tooltip="Historial de Compras y Mascotas",
                                    on_click=lambda e, cl=c: self._ver_historial_y_mascotas(cl),
                                ),
                            ]
                        )
                    ),
                ]
            )
            for c in clientes
        ]
        if actualizar and self.page:
            self.update()