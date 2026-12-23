extends VBoxContainer
## Recarga de una herramienta: anillo que se llena, tecla y texto.

const COLOR_LISTO: Color = Color(0.4, 0.9, 0.5)
const COLOR_RECARGA: Color = Color(1.0, 0.8, 0.2)
const COLOR_BLOQUEADO: Color = Color(0.7, 0.72, 0.78)

@export var titulo: String = ""
## Accion cuya tecla se muestra.
@export var accion: StringName = &""

## La herramienta no se puede usar ahora, con independencia de su recarga.
var bloqueado: bool = false:
	set(valor):
		bloqueado = valor
		_actualizar()

var _duracion: float = 0.0
var _restante: float = 0.0

@onready var _anillo: Control = $Anillo
@onready var _tecla: Label = $Anillo/Tecla
@onready var _titulo: Label = $Titulo
@onready var _estado: Label = $Estado


func _ready() -> void:
	_titulo.text = titulo
	_actualizar_tecla()
	Eventos.controles_cambiados.connect(_actualizar_tecla)
	_anillo.draw.connect(_dibujar_anillo)
	_actualizar()


func _actualizar_tecla() -> void:
	_tecla.text = Controles.texto(accion)
	# Los nombres largos, como "Rueda arriba", van en letra pequena y varias lineas.
	_tecla.theme_type_variation = &"TeclaAnillo" if _tecla.text.length() <= 3 else &"TeclaAnilloLarga"


func iniciar(duracion: float) -> void:
	_duracion = duracion
	_restante = duracion
	_actualizar()


func _process(delta: float) -> void:
	if _restante > 0.0:
		_restante = maxf(0.0, _restante - delta)
		_actualizar()


func _actualizar() -> void:
	if not is_node_ready():
		return
	if _restante > 0.0:
		var segundos: String = str(ceili(_restante))
		if _duracion < 10.0:
			segundos = ("%.1f" % _restante).replace(".", tr(","))
		_estado.text = tr("%s s") % segundos
	else:
		_estado.text = tr("Bloqueado") if bloqueado else tr("Listo")
	_estado.modulate = _color()
	_anillo.queue_redraw()


func _color() -> Color:
	if _restante > 0.0:
		return COLOR_RECARGA
	return COLOR_BLOQUEADO if bloqueado else COLOR_LISTO


func _dibujar_anillo() -> void:
	var centro: Vector2 = _anillo.size * 0.5
	var radio: float = minf(centro.x, centro.y) - 4.0
	_anillo.draw_circle(centro, radio, Color(0.06, 0.07, 0.1, 0.85))
	_anillo.draw_arc(centro, radio, 0.0, TAU, 48, Color(1, 1, 1, 0.2), 6.0, true)
	var avance: float = 1.0
	if _restante > 0.0:
		avance = 1.0 - _restante / _duracion
	if avance > 0.0:
		_anillo.draw_arc(centro, radio, -PI * 0.5, -PI * 0.5 + TAU * avance, 48, _color(), 6.0, true)
	if bloqueado:
		var diagonal: Vector2 = Vector2.ONE.normalized() * radio
		_anillo.draw_line(centro - diagonal, centro + diagonal, _color(), 4.0, true)
