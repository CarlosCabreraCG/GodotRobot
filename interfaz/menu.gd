extends Control
## Menu principal: crear partida, unirse desde la lista o por IP, controles y salir.

const ListaPartidas := preload("res://interfaz/lista_partidas.gd")
const ListaTeclas := preload("res://interfaz/lista_teclas.gd")
const PantallaControles := preload("res://interfaz/pantalla_controles.gd")
const ESCENA_PARTIDA: String = "res://partida/partida.tscn"

var _libre: bool = false

@onready var _crear: Button = %Crear
@onready var _partidas: ListaPartidas = %Partidas
@onready var _teclas: ListaTeclas = %Teclas
@onready var _pantalla_controles: PantallaControles = %PantallaControles
@onready var _cambiar_controles: Button = %CambiarControles
@onready var _ip: LineEdit = %Ip
@onready var _unirse: Button = %Unirse
@onready var _cancelar: Button = %Cancelar
@onready var _salir: Button = %Salir
@onready var _estado: Label = %Estado
@onready var _error: Label = %Error
@onready var _panel_ocupado: PanelContainer = %Ocupado
@onready var _panel_error: PanelContainer = %PanelError


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Controles.aplicar_guardados()
	_mostrar_teclas()
	Eventos.controles_cambiados.connect(_mostrar_teclas)
	Red.partida_iniciada.connect(_al_iniciar_partida)
	Red.conexion_fallida.connect(_mostrar_error)
	Red.partidas_encontradas.connect(_partidas.mostrar)
	_partidas.partida_elegida.connect(_conectar)
	_cambiar_controles.pressed.connect(_pantalla_controles.abrir)
	_pantalla_controles.cerrada.connect(_cambiar_controles.grab_focus)
	_crear.pressed.connect(_al_pulsar_crear)
	_unirse.pressed.connect(_al_pulsar_unirse)
	_ip.text_submitted.connect(func(_texto: String) -> void: _al_pulsar_unirse())
	_cancelar.pressed.connect(_al_pulsar_cancelar)
	_salir.pressed.connect(func() -> void: get_tree().quit())
	_mostrar_error(Red.ultimo_motivo)
	_crear.grab_focus()


func _exit_tree() -> void:
	Red.detener_busqueda()


## Busca partidas mientras el menu este libre. Red deja de buscar al crear una o unirse.
func _buscar() -> void:
	if not is_inside_tree() or not _libre:
		return
	if Red.buscar_partidas() == OK:
		_partidas.poner_texto_vacio("Buscando partidas…")
	else:
		_partidas.poner_texto_vacio("No se puede buscar en esta red. Entra con la IP.")


func _mostrar_teclas() -> void:
	var filas: Array[PackedStringArray] = [
		PackedStringArray([Controles.texto_movimiento(), "Moverse"])]
	for accion: StringName in [&"saltar", &"golpear", &"robot", &"cargar", &"llamar"]:
		filas.append(PackedStringArray([Controles.texto(accion), Controles.NOMBRES[accion]]))
	_teclas.mostrar(filas)


func _al_pulsar_crear() -> void:
	_mostrar_ocupado("Creando partida…", false)
	_comprobar(Red.crear_partida(), "No se pudo crear la partida.")


func _al_pulsar_unirse() -> void:
	var direccion: String = _ip.text.strip_edges()
	if direccion.is_empty():
		_mostrar_error("Escribe la IP del anfitrión.")
		return
	_conectar(direccion, Valores.PUERTO)


func _conectar(direccion: String, puerto: int) -> void:
	_mostrar_ocupado("Conectando…", true)
	_comprobar(Red.unirse(direccion, puerto), "No se pudo iniciar la conexión.")


func _al_pulsar_cancelar() -> void:
	Red.salir()
	_mostrar_error("")


## Muestra un error generico si Red no ha dado ya un motivo concreto.
func _comprobar(resultado: Error, texto: String) -> void:
	if resultado != OK and _error.text.is_empty():
		_mostrar_error(texto)


func _al_iniciar_partida() -> void:
	var resultado: Error = get_tree().change_scene_to_file(ESCENA_PARTIDA)
	if resultado != OK:
		Red.salir()
		_mostrar_error("No se pudo cargar la partida.")


func _mostrar_ocupado(texto: String, cancelable: bool) -> void:
	_estado.text = texto
	_error.text = ""
	_panel_ocupado.show()
	_panel_error.hide()
	_activar(false)
	_cancelar.visible = cancelable
	if cancelable:
		_cancelar.grab_focus()


## Vuelve al menu utilizable; un texto vacio no muestra error.
func _mostrar_error(texto: String) -> void:
	_estado.text = ""
	_error.text = "" if texto.is_empty() else "⚠ " + tr(texto)
	_panel_ocupado.hide()
	_panel_error.visible = not texto.is_empty()
	_activar(true)
	_cancelar.hide()


func _activar(activo: bool) -> void:
	var estaba_libre: bool = _libre
	_libre = activo
	_partidas.activar(activo)
	_cambiar_controles.disabled = not activo
	_crear.disabled = not activo
	_unirse.disabled = not activo
	_ip.editable = activo
	if activo and not estaba_libre:
		# Red puede estar aun cerrando la conexion que ha fallado.
		_buscar.call_deferred()
