extends Control
## Menu principal: crear partida, unirse por IP y salir.

const Controles := preload("res://interfaz/controles.gd")
const ESCENA_PARTIDA: String = "res://partida/partida.tscn"

@onready var _crear: Button = %Crear
@onready var _ip: LineEdit = %Ip
@onready var _unirse: Button = %Unirse
@onready var _cancelar: Button = %Cancelar
@onready var _salir: Button = %Salir
@onready var _estado: Label = %Estado
@onready var _error: Label = %Error


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Controles.rellenar(%Controles, Controles.LISTA)
	Red.partida_iniciada.connect(_al_iniciar_partida)
	Red.conexion_fallida.connect(_mostrar_error)
	_crear.pressed.connect(_al_pulsar_crear)
	_unirse.pressed.connect(_al_pulsar_unirse)
	_ip.text_submitted.connect(func(_texto: String) -> void: _al_pulsar_unirse())
	_cancelar.pressed.connect(_al_pulsar_cancelar)
	_salir.pressed.connect(func() -> void: get_tree().quit())
	_mostrar_error(Red.ultimo_motivo)
	_crear.grab_focus()


func _al_pulsar_crear() -> void:
	_mostrar_ocupado("Creando partida…", false)
	_comprobar(Red.crear_partida(), "No se pudo crear la partida.")


func _al_pulsar_unirse() -> void:
	var direccion: String = _ip.text.strip_edges()
	if direccion.is_empty():
		_mostrar_error("Escribe la IP del anfitrión.")
		return
	_mostrar_ocupado("Conectando…", true)
	_comprobar(Red.unirse(direccion), "No se pudo iniciar la conexión.")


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
	_activar(false)
	_cancelar.visible = cancelable
	if cancelable:
		_cancelar.grab_focus()


## Vuelve al menu utilizable; un texto vacio no muestra error.
func _mostrar_error(texto: String) -> void:
	_estado.text = ""
	_error.text = "" if texto.is_empty() else "⚠ " + tr(texto)
	_activar(true)
	_cancelar.hide()


func _activar(activo: bool) -> void:
	_crear.disabled = not activo
	_unirse.disabled = not activo
	_ip.editable = activo
