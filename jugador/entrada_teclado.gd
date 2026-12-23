extends Node
## Teclado y raton del jugador local. Solo rellena sus ordenes y elige la camara:
## las acciones sobre el robot las pide Partida.

const _SENSIBILIDAD: float = 0.0025
const _INCLINACION_MAXIMA: float = deg_to_rad(85.0)

var jugador: Jugador

var _movimiento: Vector2 = Vector2.ZERO
var _saltar: bool = false
var _deslizar: bool = false


func _ready() -> void:
	# Antes que Jugador, para que la tecla actue en el mismo paso.
	process_physics_priority = -1
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(_delta: float) -> void:
	# Solo escribe los cambios: asi una prueba o un bot pueden dar ordenes sin teclado.
	var movimiento: Vector2 = Input.get_vector(&"izquierda", &"derecha", &"atras", &"adelante")
	if movimiento != _movimiento:
		_movimiento = movimiento
		jugador.ordenes.movimiento = movimiento
	var saltar: bool = Input.is_action_pressed(&"saltar")
	if saltar != _saltar:
		_saltar = saltar
		jugador.ordenes.saltar = saltar
	var deslizar: bool = Input.is_action_pressed(&"deslizar")
	if deslizar != _deslizar:
		_deslizar = deslizar
		jugador.ordenes.deslizar = deslizar


func _unhandled_input(evento: InputEvent) -> void:
	var capturado: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if evento is InputEventMouseMotion and capturado:
		var ordenes: OrdenesJugador = jugador.ordenes
		ordenes.giro = wrapf(ordenes.giro - evento.screen_relative.x * _SENSIBILIDAD * Controles.sensibilidad(), -PI, PI)
		ordenes.inclinacion = clampf(ordenes.inclinacion - evento.screen_relative.y * _SENSIBILIDAD * Controles.sensibilidad(),
				-_INCLINACION_MAXIMA, _INCLINACION_MAXIMA)
	elif evento.is_action_pressed(&"camara"):
		jugador.alternar_camara()
	elif evento.is_action_pressed(&"pausa"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if capturado else Input.MOUSE_MODE_CAPTURED
