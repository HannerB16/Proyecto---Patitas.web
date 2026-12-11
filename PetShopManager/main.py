import flet as ft
from models.session import UserSession
from ui.views.login_view import LoginView
from ui.app_shell import AppShell


def main(page: ft.Page):
    page.title = "PetShop Manager - Sistema de Gestión de Ventas"
    page.window.width = 1320
    page.window.height = 820
    page.padding = 0
    page.theme_mode = ft.ThemeMode.LIGHT

    def mostrar_login():
        page.controls.clear()
        page.add(LoginView(on_login_success=iniciar_sesion))
        page.update()

    def iniciar_sesion(session: UserSession):
        page.controls.clear()
        page.add(AppShell(page=page, session=session, on_logout=mostrar_login))
        page.update()

    mostrar_login()


if __name__ == "__main__":
    ft.run(main)