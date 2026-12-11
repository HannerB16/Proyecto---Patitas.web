import flet as ft
from config.database import parse_oracle_error
from repositories.usuarios_repo import UsuariosRepository
from services.petshop_service import PetShopService


class UsuariosView(ft.Column):
    def __init__(self, session, notify, app_page: ft.Page):
        super().__init__(expand=True, scroll=ft.ScrollMode.AUTO, spacing=16)
        self.session = session
        self.notify = notify
        self._page = app_page
        self.repo = UsuariosRepository()
        self.service = PetShopService()

        self.tabla = ft.DataTable(
            columns=[
                ft.DataColumn(ft.Text("ID")),
                ft.DataColumn(ft.Text("Documento")),
                ft.DataColumn(ft.Text("Nombre")),
                ft.DataColumn(ft.Text("Usuario")),
                ft.DataColumn(ft.Text("Rol")),
                ft.DataColumn(ft.Text("Estado")),
                ft.DataColumn(ft.Text("Último Acceso")),
                ft.DataColumn(ft.Text("Acciones")),
            ],
            rows=[],
        )

        self.controls = [
            ft.Row(
                alignment=ft.MainAxisAlignment.SPACE_BETWEEN,
                controls=[
                    ft.Text("Administración de Usuarios (RF02)", size=24, weight=ft.FontWeight.BOLD),
                    ft.Button(
                        "Nuevo Usuario",
                        icon=ft.Icons.PERSON_ADD,
                        style=ft.ButtonStyle(bgcolor="#1E6F5C", color=ft.Colors.WHITE),
                        on_click=lambda _: self._dialogo_usuario(),
                    ),
                ],
            ),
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

    def _dialogo_usuario(self, usr: dict = None):
        txt_doc = ft.TextField(label="Documento", value=usr["documento"] if usr else "", disabled=bool(usr))
        txt_nom = ft.TextField(label="Nombre Completo", value=usr["nombre_completo"] if usr else "")
        txt_usr = ft.TextField(label="Usuario", value=usr["usuario"] if usr else "", disabled=bool(usr))
        dd_rol = ft.Dropdown(
            label="Rol",
            value=usr["rol"] if usr else "CAJERO",
            options=[
                ft.dropdown.Option("ADMINISTRADOR"),
                ft.dropdown.Option("CAJERO"),
                ft.dropdown.Option("SUPERVISOR"),
            ],
        )
        txt_pwd = ft.TextField(
            label="Nueva Contraseña (opcional al editar)" if usr else "Contraseña",
            password=True,
            can_reveal_password=True,
        )

        def cerrar_dlg(_=None):
            dlg.open = False
            self._page.update()

        def guardar(e):
            try:
                if not usr:
                    pwd_hash = self.service.hash_password(txt_pwd.value)
                    self.repo.crear_usuario(
                        self.session.id_empleado,
                        txt_doc.value,
                        txt_nom.value,
                        dd_rol.value,
                        txt_usr.value,
                        pwd_hash,
                    )
                    self.notify("Usuario creado.")
                else:
                    pwd_hash = self.service.hash_password(txt_pwd.value) if txt_pwd.value else None
                    self.repo.editar_usuario(
                        self.session.id_empleado,
                        usr["id_empleado"],
                        txt_nom.value,
                        dd_rol.value,
                        pwd_hash,
                    )
                    self.notify("Usuario actualizado.")
                cerrar_dlg()
                self.cargar(True)
            except Exception as ex:
                self.notify(parse_oracle_error(ex), error=True)

        dlg = ft.AlertDialog(
            title=ft.Text("Editar Usuario" if usr else "Nuevo Usuario"),
            content=ft.Column(tight=True, controls=[txt_doc, txt_nom, txt_usr, dd_rol, txt_pwd]),
            actions=[
                ft.TextButton("Cancelar", on_click=cerrar_dlg),
                ft.Button("Guardar", on_click=guardar),
            ],
        )
        self._page.overlay.append(dlg)
        dlg.open = True
        self._page.update()

    def _toggle_estado(self, usr: dict):
        nuevo = "INACTIVO" if usr["estado"] == "ACTIVO" else "ACTIVO"
        try:
            self.repo.cambiar_estado_usuario(self.session.id_empleado, usr["id_empleado"], nuevo)
            self.notify(f"Usuario {usr['usuario']} ahora está {nuevo}.")
            self.cargar(True)
        except Exception as ex:
            self.notify(parse_oracle_error(ex), error=True)

    def cargar(self, actualizar: bool = True):
        usuarios = self.repo.listar_usuarios()
        self.tabla.rows = [
            ft.DataRow(
                cells=[
                    ft.DataCell(ft.Text(str(u["id_empleado"]))),
                    ft.DataCell(ft.Text(u["documento"])),
                    ft.DataCell(ft.Text(u["nombre_completo"])),
                    ft.DataCell(ft.Text(u["usuario"])),
                    ft.DataCell(ft.Text(u["rol"])),
                    ft.DataCell(ft.Text(u["estado"])),
                    ft.DataCell(ft.Text(str(u["ultimo_acceso"] or "Nunca")[:16])),
                    ft.DataCell(
                        ft.Row(
                            controls=[
                                ft.IconButton(ft.Icons.EDIT, on_click=lambda e, us=u: self._dialogo_usuario(us)),
                                ft.IconButton(
                                    ft.Icons.BLOCK if u["estado"] == "ACTIVO" else ft.Icons.CHECK_CIRCLE_OUTLINE,
                                    tooltip="Activar / Desactivar",
                                    on_click=lambda e, us=u: self._toggle_estado(us),
                                ),
                            ]
                        )
                    ),
                ]
            )
            for u in usuarios
        ]
        if actualizar and self.page:
            self.update()