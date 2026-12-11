import flet as ft
from config.database import parse_oracle_error
from services.petshop_service import PetShopService


class LoginView(ft.Container):
    def __init__(self, on_login_success):
        super().__init__(expand=True, alignment=ft.Alignment.CENTER, bgcolor="#F4F6F9")
        self.on_login_success = on_login_success
        self.service = PetShopService()

        self.txt_usuario = ft.TextField(
            label="Usuario",
            prefix_icon=ft.Icons.PERSON_OUTLINE,
            width=320,
            autofocus=True,
            on_submit=self._handle_login,
        )
        self.txt_password = ft.TextField(
            label="Contraseña",
            prefix_icon=ft.Icons.LOCK_OUTLINE,
            password=True,
            can_reveal_password=True,
            width=320,
            on_submit=self._handle_login,
        )
        self.lbl_error = ft.Text("", color=ft.Colors.RED_700, size=13)
        self.btn_ingresar = ft.Button(
            "Iniciar Sesión",
            icon=ft.Icons.LOGIN,
            width=320,
            height=45,
            style=ft.ButtonStyle(bgcolor="#1E6F5C", color=ft.Colors.WHITE),
            on_click=self._handle_login,
        )

        self.content = ft.Card(
            elevation=4,
            content=ft.Container(
                width=400,
                padding=35,
                bgcolor=ft.Colors.WHITE,
                border_radius=12,
                content=ft.Column(
                    horizontal_alignment=ft.CrossAxisAlignment.CENTER,
                    spacing=16,
                    controls=[
                        ft.Icon(ft.Icons.PETS, size=54, color="#1E6F5C"),
                        ft.Text("PetShop Manager", size=26, weight=ft.FontWeight.BOLD, color="#1E293B"),
                        ft.Text("Sistema de Gestión de Ventas e Inventario", size=13, color="#64748B"),
                        ft.Divider(height=10),
                        self.txt_usuario,
                        self.txt_password,
                        self.lbl_error,
                        self.btn_ingresar,
                        ft.Text(
                            "Usuarios prueba: admin / Admin123* | cajero1 / Cajero123*",
                            size=11,
                            color="#94A3B8",
                        ),
                    ],
                ),
            ),
        )

    def _handle_login(self, e):
        self.lbl_error.value = ""
        if self.page:
            self.update()
        try:
            session = self.service.autenticar(self.txt_usuario.value, self.txt_password.value)
            self.on_login_success(session)
        except Exception as ex:
            self.lbl_error.value = parse_oracle_error(ex)
            if self.page:
                self.update()