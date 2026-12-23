extends PanelContainer
## Cuenta atras del escape, para todos. Ademas enciende un marco de peligro en la pantalla.

const P := preload("res://interfaz/paleta.gd")
const Dibujo := preload("res://interfaz/dibujo.gd")
const Jugadores := preload("res://interfaz/jugadores.gd")
const FichaJugador := preload("res://interfaz/ficha_jugador.gd")
const MiPacto := preload("res://interfaz/mi_pacto.gd")
const GROSOR_MARCO: float = 12.0

## Control a pantalla completa sobre el que se dibuja el marco.
@export var marco: Control

var _restante: float = 0.0
## Lo que duraria la barra entera al ritmo actual.
var _duracion: float = 1.0
var _jugador_id: int = Tipos.NADIE
var _numero: int = 0

@onready var _ficha: FichaJugador = $Fila/Ficha
@onready var _titulo: Label = $Fila/Columna/Titulo
@onready var _detalle: Label = $Fila/Columna/Detalle
@onready var _cuenta: Label = $Fila/Cuenta
@onready var _barra: ProgressBar = $Fila/Columna/Barra


func _ready() -> void:
	Eventos.escape_iniciado.connect(_al_iniciar)
	Eventos.escape_cancelado.connect(_terminar)
	Eventos.ronda_terminada.connect(
			func(_fin: Tipos.FinRonda, _id: int, _ganados: Dictionary, _totales: Dictionary) -> void: _terminar())
	Eventos.fase_cambio.connect(_al_cambiar_fase)
	Eventos.pacto_hecho.connect(func(_id: int) -> void: _actualizar_detalle())
	Eventos.pacto_terminado.connect(
			func(_id: int, _fin: Tipos.FinPacto, _autor: int) -> void: _actualizar_detalle())
	marco.draw.connect(_dibujar_marco)
	_terminar()


func en_marcha() -> bool:
	return visible


func _process(delta: float) -> void:
	if not visible:
		return
	_restante = maxf(0.0, _restante - delta)
	_cuenta.text = str(ceili(_restante))
	_barra.value = _restante / _duracion


func _al_iniciar(jugador_id: int, numero: int, duracion: float) -> void:
	var continua: bool = visible and jugador_id == _jugador_id and numero == _numero
	_jugador_id = jugador_id
	_numero = numero
	_restante = maxf(duracion, 0.01)
	# La misma cuenta con otro ritmo: la barra sigue desde donde estaba.
	_duracion = _restante / maxf(_barra.value, 0.05) if continua else _restante
	if continua:
		return
	_ficha.indice = Jugadores.indice(jugador_id)
	if jugador_id == Red.id_local():
		_titulo.text = tr("¡ESTÁS ESCAPANDO!")
	else:
		_titulo.text = tr("¡%s ESCAPA!") % Jugadores.nombre(jugador_id).to_upper()
	_actualizar_detalle()
	show()
	marco.show()
	marco.queue_redraw()
	modulate = Color(1.8, 1.8, 1.8)
	create_tween().tween_property(self, ^"modulate", Color.WHITE, 0.25)


## Cambia si durante la cuenta se hace o se rompe mi pacto con quien escapa.
func _actualizar_detalle() -> void:
	if _jugador_id == Red.id_local():
		_detalle.text = tr("Quédate en la salida con el robot")
	elif MiPacto.es_companero(_jugador_id):
		_detalle.text = tr("Acompáñalo en la salida %d") % _numero
	else:
		_detalle.text = tr("Quítale el robot en la salida %d") % _numero


func _al_cambiar_fase(fase: Tipos.FaseRonda, _ronda: int) -> void:
	# La emergencia puede llegar con una cuenta en marcha: sigue valiendo.
	if fase not in [Tipos.FaseRonda.PERSECUCION, Tipos.FaseRonda.EMERGENCIA]:
		_terminar()


func _terminar() -> void:
	hide()
	marco.hide()


func _dibujar_marco() -> void:
	var lienzo: RID = marco.get_canvas_item()
	var todo: Vector2 = marco.size
	for borde: Rect2 in [Rect2(0, 0, todo.x, GROSOR_MARCO),
			Rect2(0, todo.y - GROSOR_MARCO, todo.x, GROSOR_MARCO),
			Rect2(0, 0, GROSOR_MARCO, todo.y), Rect2(todo.x - GROSOR_MARCO, 0, GROSOR_MARCO, todo.y)]:
		marco.draw_rect(borde, P.NARANJA)
	Dibujo.franjas(lienzo, Rect2(0, 0, todo.x, GROSOR_MARCO), P.TINTA)
	Dibujo.franjas(lienzo, Rect2(0, todo.y - GROSOR_MARCO, todo.x, GROSOR_MARCO), P.TINTA)
	for x: float in [0.0, todo.x - GROSOR_MARCO]:
		var y: float = 0.0
		while y < todo.y:
			Dibujo.poligono(lienzo, [Vector2(x, y + GROSOR_MARCO), Vector2(x + GROSOR_MARCO, y),
					Vector2(x + GROSOR_MARCO, y + 14), Vector2(x, y + GROSOR_MARCO + 14)], P.TINTA)
			y += 28.0
