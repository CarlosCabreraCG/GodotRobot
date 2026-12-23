extends PanelContainer
## Recarga de una herramienta: esfera que se llena con su icono o los segundos,
## y al lado el nombre, el estado y la tecla.

const P := preload("res://interfaz/paleta.gd")
const Dibujo := preload("res://interfaz/dibujo.gd")

@export var titulo: String = ""
## Accion cuya tecla se muestra; tambien decide el icono.
@export var accion: StringName = &""

## La herramienta no se puede usar ahora, con independencia de su recarga.
var bloqueado: bool = false:
	set(valor):
		bloqueado = valor
		_actualizar()

var _duracion: float = 0.0
var _restante: float = 0.0

@onready var _esfera: Control = %Esfera
@onready var _tecla: Label = %Tecla
@onready var _titulo: Label = %Titulo
@onready var _estado: Label = %Estado


func _ready() -> void:
	_titulo.text = titulo
	_actualizar_tecla()
	Eventos.controles_cambiados.connect(_actualizar_tecla)
	_esfera.draw.connect(_dibujar_esfera)
	_actualizar()


func _actualizar_tecla() -> void:
	_tecla.text = Controles.texto(accion)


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
	if bloqueado:
		_estado.text = tr("Bloqueado")
	else:
		_estado.text = tr("Recargando") if _restante > 0.0 else tr("Listo")
	_estado.modulate = _color()
	_esfera.queue_redraw()


func _color() -> Color:
	if bloqueado:
		return P.CREMA_APAGADA
	return P.AMBAR if _restante > 0.0 else P.LISTO


func _dibujar_esfera() -> void:
	var lienzo: RID = _esfera.get_canvas_item()
	var centro: Vector2 = _esfera.size * 0.5
	var radio: float = minf(centro.x, centro.y)
	Dibujo.circulo(lienzo, centro, radio, P.LATON_SOMBRA)
	Dibujo.circulo(lienzo, centro - Vector2(0, 1), radio - 1.0, P.LATON)
	Dibujo.circulo(lienzo, centro, radio - 4.0, P.TINTA)
	var avance: float = 0.0 if bloqueado else 1.0
	if _restante > 0.0:
		avance = 1.0 - _restante / _duracion
	if avance > 0.0:
		Dibujo.arco(lienzo, centro, radio - 9.0, -PI * 0.5, -PI * 0.5 + TAU * avance, _color(), 7.0)
	if _restante > 0.0:
		_dibujar_segundos(centro)
		return
	var tinte: Color = P.TEXTO_APAGADO if bloqueado else P.CREMA_CLARA
	if accion == &"golpear":
		_dibujar_puno(lienzo, centro, tinte)
	elif accion == &"escanear":
		_dibujar_radar(lienzo, centro, tinte)
	else:
		_dibujar_interruptor(lienzo, centro, tinte)
	if bloqueado:
		var diagonal: Vector2 = Vector2.ONE.normalized() * (radio - 12.0)
		Dibujo.linea(lienzo, [centro - diagonal, centro + diagonal], P.TINTA, 11.0)
		Dibujo.linea(lienzo, [centro - diagonal, centro + diagonal], P.CREMA_CLARA, 5.0)


func _dibujar_segundos(centro: Vector2) -> void:
	var texto: String = str(ceili(_restante))
	if _duracion < 10.0:
		texto = ("%.1f" % _restante).replace(".", tr(","))
	var fuente: Font = _titulo.get_theme_font(&"font")
	var medida: Vector2 = fuente.get_string_size(texto, 0, -1, 26)
	_esfera.draw_string(fuente, centro + Vector2(-medida.x * 0.5, 9.0), texto, 0, -1, 26, P.CREMA_CLARA)


func _dibujar_puno(lienzo: RID, centro: Vector2, color: Color) -> void:
	for i: int in 4:
		Dibujo.caja(lienzo, Rect2(centro + Vector2(-17.0 + i * 8.7, -15.0), Vector2(7.8, 18.0)), color, 4)
	Dibujo.caja(lienzo, Rect2(centro + Vector2(-17, -3), Vector2(34, 15)), color, 6)
	Dibujo.caja(lienzo, Rect2(centro + Vector2(-19, -2), Vector2(23, 9)), P.TINTA, 4)
	Dibujo.caja(lienzo, Rect2(centro + Vector2(-19, 0), Vector2(21, 6)), color, 3)


## Ojo dentro de una mira.
func _dibujar_radar(lienzo: RID, centro: Vector2, color: Color) -> void:
	for i: int in 4:
		var inicio: float = TAU * i / 4.0
		Dibujo.arco(lienzo, centro, 16.0, inicio + 0.35, inicio + PI * 0.5 - 0.35, color, 3.0)
	var ojo: PackedVector2Array = []
	for i: int in 16:
		var angulo: float = TAU * i / 16.0
		ojo.append(centro + Vector2(cos(angulo) * 12.0, sin(angulo) * 7.0 * absf(sin(angulo)) ** 0.3))
	Dibujo.poligono(lienzo, ojo, color)
	Dibujo.circulo(lienzo, centro, 4.5, P.NARANJA)


## Mando con antena y ondas.
func _dibujar_interruptor(lienzo: RID, centro: Vector2, color: Color) -> void:
	Dibujo.caja(lienzo, Rect2(centro + Vector2(-9, -3), Vector2(18, 22)), color, 4)
	Dibujo.circulo(lienzo, centro + Vector2(0, 5), 4.5, P.NARANJA)
	Dibujo.linea(lienzo, [centro + Vector2(0, -2), centro + Vector2(0, -11)], color, 3.0)
	for radio: float in [7.0, 13.0]:
		for lado: float in [0.0, PI]:
			Dibujo.arco(lienzo, centro + Vector2(0, -11), radio, lado - 0.7, lado + 0.7, color, 3.0)
	Dibujo.circulo(lienzo, centro + Vector2(0, -11), 3.0, color)
