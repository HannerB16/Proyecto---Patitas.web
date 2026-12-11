import flet as ft
from config.database import parse_oracle_error
from repositories.caja_repo import CajaRepository


class CajaView(ft.Column):
    def __init__(self, session, notify):
        super().__init__(expand=True, scroll=ft.ScrollMode.AUTO, spacing=18)
        self.session = session
        self.notify = notify
        self.repo = CajaRepository()

        self.panel_estado = ft.Container(padding=20, bgcolor=ft.Colors.WHITE, border_radius=10)
        self.tabla_historial = ft.DataTable(
            columns=[
                ft.DataColumn(ft.Text("ID")),
                ft.DataColumn(ft.Text("Cajero")),
                ft.DataColumn(ft.Text("Apertura")),
                ft.DataColumn(ft.Text("Cierre")),
                ft.DataColumn(ft.Text("Inicial"), numeric=True),
                ft.DataColumn(ft.Text("Ventas"), numeric=True),
                ft.DataColumn(ft.Text("Esperado Efect."), numeric=True),
                ft.DataColumn(ft.Text("Contado"), numeric=True),
                ft.DataColumn(ft.Text("Diferencia"), numeric=True),
                ft.DataColumn(ft.Text("Estado")),
            ],
            rows=[],
        )

        self.controls = [
            ft.Text("Control de Caja (RF11 / RF12)", size=24, weight=ft.FontWeight.BOLD),
            self.panel_estado,
            ft.Card(
                content=ft.Container(
                    padding=20,
                    bgcolor=ft.Colors.WHITE,
                    border_radius=10,
                    content=ft.Column(
                        controls=[
                            ft.Text("Historial de Turnos de Caja", size=18, weight=ft.FontWeight.BOLD),
                            ft.Row([self.tabla_historial], scroll=ft.ScrollMode.AUTO),
                        ]
                    ),
                )
            ),
        ]
        self.cargar(actualizar=False)

    def cargar(self, actualizar: bool = True):
        caja = self.repo.obtener_caja_abierta(self.session.id_empleado)
        self.session.id_caja_activa = caja["id_caja"] if caja else None

        if not caja:
            txt_inicial = ft.TextField(label="Monto Inicial ($)", value="100000", width=220)

            def abrir(e):
                try:
                    monto = float(txt_inicial.value)
                    id_c = self.repo.abrir_caja(self.session.id_empleado, monto)
                    self.session.id_caja_activa = id_c
                    self.notify(f"Caja #{id_c} abierta correctamente.")
                    self.cargar(True)
                except Exception as ex:
                    self.notify(parse_oracle_error(ex), error=True)

            self.panel_estado.content = ft.Column(
                spacing=12,
                controls=[
                    ft.Text("No tienes una caja abierta en este turno.", size=16, color=ft.Colors.ORANGE_800),
                    ft.Row(
                        [
                            txt_inicial,
                            ft.Button(
                                "Abrir Caja",
                                icon=ft.Icons.LOCK_OPEN,
                                style=ft.ButtonStyle(bgcolor="#1E6F5C", color=ft.Colors.WHITE),
                                on_click=abrir,
                            ),
                        ]
                    ),
                ],
            )
        else:
            txt_contado = ft.TextField(
                label="Efectivo Contado al Cierre ($)",
                value=str(int(caja["total_esperado_efectivo"])),
                width=240,
            )

            def cerrar(e):
                try:
                    contado = float(txt_contado.value)
                    self.repo.cerrar_caja(self.session.id_empleado, caja["id_caja"], contado)
                    self.session.id_caja_activa = None
                    self.notify(f"Caja #{caja['id_caja']} cerrada correctamente.")
                    self.cargar(True)
                except Exception as ex:
                    self.notify(parse_oracle_error(ex), error=True)

            self.panel_estado.content = ft.Column(
                spacing=10,
                controls=[
                    ft.Text(
                        f"Caja Activa #{caja['id_caja']} (Abierta: {str(caja['fecha_apertura'])[:16]})",
                        size=18,
                        weight=ft.FontWeight.BOLD,
                        color="#1E6F5C",
                    ),
                    ft.Row(
                        wrap=True,
                        spacing=25,
                        controls=[
                            ft.Text(f"Monto Inicial: ${caja['monto_inicial']:,.0f}"),
                            ft.Text(f"Ventas Efectivo: ${caja['ventas_efectivo']:,.0f}"),
                            ft.Text(f"Ventas Tarjeta: ${caja['ventas_tarjeta']:,.0f}"),
                            ft.Text(f"Ventas Transferencia: ${caja['ventas_transferencia']:,.0f}"),
                            ft.Text(f"Total Ventas: ${caja['total_ventas']:,.0f}", weight=ft.FontWeight.BOLD),
                            ft.Text(
                                f"Efectivo Esperado en Caja: ${caja['total_esperado_efectivo']:,.0f}",
                                weight=ft.FontWeight.BOLD,
                                color="#1D4ED8",
                            ),
                        ],
                    ),
                    ft.Row(
                        [
                            txt_contado,
                            ft.Button(
                                "Cerrar Caja y Arqueo",
                                icon=ft.Icons.POINT_OF_SALE,
                                style=ft.ButtonStyle(bgcolor="#DC2626", color=ft.Colors.WHITE),
                                on_click=cerrar,
                            ),
                        ]
                    ),
                ],
            )

        historial = self.repo.historial_cajas()
        self.tabla_historial.rows = [
            ft.DataRow(
                cells=[
                    ft.DataCell(ft.Text(str(h["id_caja"]))),
                    ft.DataCell(ft.Text(h["cajero"])),
                    ft.DataCell(ft.Text(str(h["fecha_apertura"])[:16])),
                    ft.DataCell(ft.Text(str(h["fecha_cierre"] or "-")[:16])),
                    ft.DataCell(ft.Text(f"${h['monto_inicial']:,.0f}")),
                    ft.DataCell(ft.Text(f"${(h['total_ventas'] or 0):,.0f}")),
                    ft.DataCell(ft.Text(f"${(h['total_esperado'] or 0):,.0f}")),
                    ft.DataCell(ft.Text(f"${(h['monto_final_contado'] or 0):,.0f}")),
                    ft.DataCell(ft.Text(f"${(h['diferencia'] or 0):,.0f}")),
                    ft.DataCell(ft.Text(h["estado"])),
                ]
            )
            for h in historial
        ]
        if actualizar and self.page:
            self.update()