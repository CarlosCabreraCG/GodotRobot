@tool
extends Control
## Rotulo luminoso con el nombre del juego. Las "O" de ROBOT son los ojos del robot.

const P := preload("res://interfaz/paleta.gd")
const Dibujo := preload("res://interfaz/dibujo.gd")
const NOMBRE: String = "ROBOT HEIST"
const SUBTITULO: String = "BETRAYAL PROTOCOL"
const TAMANO_NOMBRE: int = 68
const TAMANO_SUBTITULO: int = 22


func _ready() -> void:
	item_rect_changed.connect(queue_redraw)


func _draw() -> void:
	var lienzo: RID = get_canvas_item()
	var placa: Rect2 = Rect2(0, 0, size.x, size.y - 22.0)
	# Las cadenas suben hasta la tuberia, cualquiera que sea el alto de la pantalla.
	var tuberia: float = 32.0 - global_position.y
	for x: float in [size.x * 0.16, size.x * 0.84]:
		Dibujo.linea(lienzo, [Vector2(x, tuberia), Vector2(x, 6)], P.TINTA, 9.0)
		Dibujo.linea(lienzo, [Vector2(x, tuberia), Vector2(x, 6)], P.LATON_SOMBRA, 4.0)
	Dibujo.caja(lienzo, Rect2(placa.position + Vector2(5, 9), placa.size), Color(0, 0, 0, 0.35), 18)
	Dibujo.caja(lienzo, placa, P.TINTA, 18)
	Dibujo.caja(lienzo, placa.grow(-4), P.LATON_SOMBRA, 15)
	Dibujo.caja(lienzo, placa.grow_individual(-4, -4, -4, -8), P.LATON, 15)
	Dibujo.caja(lienzo, placa.grow(-19), P.TINTA, 8)
	Dibujo.caja(lienzo, placa.grow_individual(-19, -23, -19, -19), P.PETROLEO, 8)
	_dibujar_bombillas(lienzo, placa.grow(-11.5))
	_dibujar_nombre(lienzo, placa)
	_dibujar_subtitulo(lienzo, placa)


func _dibujar_bombillas(lienzo: RID, marco: Rect2) -> void:
	var columnas: int = roundi(marco.size.x / 27.0)
	var filas: int = roundi(marco.size.y / 27.0)
	var puntos: PackedVector2Array = []
	for i: int in columnas + 1:
		var x: float = marco.position.x + marco.size.x * i / columnas
		puntos.append(Vector2(x, marco.position.y))
		puntos.append(Vector2(x, marco.end.y - 2))
	for i: int in range(1, filas):
		var y: float = marco.position.y + marco.size.y * i / filas
		puntos.append(Vector2(marco.position.x, y))
		puntos.append(Vector2(marco.end.x, y))
	for punto: Vector2 in puntos:
		Dibujo.circulo(lienzo, punto, 8.0, Color(P.AMBAR, 0.35))
		Dibujo.circulo(lienzo, punto, 5.5, P.LATON_SOMBRA)
		Dibujo.circulo(lienzo, punto, 4.2, P.CREMA_CLARA)


func _dibujar_nombre(lienzo: RID, placa: Rect2) -> void:
	var fuente: Font = get_theme_font(&"font", &"TituloAviso")
	var anchos: PackedFloat32Array = []
	var total: float = 0.0
	for letra: String in NOMBRE:
		anchos.append(fuente.get_string_size(letra, 0, -1, TAMANO_NOMBRE).x)
		total += anchos[-1]
	var x: float = (size.x - total) * 0.5
	var base: float = placa.get_center().y + TAMANO_NOMBRE * 0.32
	for i: int in NOMBRE.length():
		if NOMBRE[i] == "O":
			_dibujar_ojo(lienzo, Vector2(x + anchos[i] * 0.5, base - TAMANO_NOMBRE * 0.355))
		else:
			for salto: int in range(6, 0, -1):
				draw_char_outline(fuente, Vector2(x, base + salto), NOMBRE[i], TAMANO_NOMBRE, 8, P.TINTA)
			for salto: int in range(5, 0, -1):
				draw_char(fuente, Vector2(x, base + salto), NOMBRE[i], TAMANO_NOMBRE, P.NARANJA_SOMBRA)
			draw_char(fuente, Vector2(x, base), NOMBRE[i], TAMANO_NOMBRE, P.CREMA_CLARA)
		x += anchos[i]


func _dibujar_ojo(lienzo: RID, centro: Vector2) -> void:
	var radio: float = TAMANO_NOMBRE * 0.375
	Dibujo.circulo(lienzo, centro + Vector2(0, 4), radio + 3, P.TINTA)
	Dibujo.circulo(lienzo, centro + Vector2(0, 4), radio, P.LATON_SOMBRA)
	Dibujo.circulo(lienzo, centro, radio, P.LATON)
	Dibujo.circulo(lienzo, centro, radio * 0.76, P.TINTA)
	Dibujo.circulo(lienzo, centro, radio * 0.64, P.LUZ_ROBOT)
	Dibujo.circulo(lienzo, centro + Vector2(3, 2), radio * 0.3, P.TINTA)
	Dibujo.circulo(lienzo, centro + Vector2(-5, -6), radio * 0.16, P.CREMA_CLARA)


func _dibujar_subtitulo(lienzo: RID, placa: Rect2) -> void:
	var fuente: Font = get_theme_font(&"font", &"TituloAviso")
	var ancho: float = 0.0
	var separacion: float = 3.0
	for letra: String in SUBTITULO:
		ancho += fuente.get_string_size(letra, 0, -1, TAMANO_SUBTITULO).x + separacion
	var cinta: Rect2 = Rect2((size.x - ancho) * 0.5 - 22, placa.end.y - 18, ancho + 44, 38)
	Dibujo.caja(lienzo, cinta, P.TINTA, 8)
	Dibujo.caja(lienzo, cinta.grow(-3), P.CREMA_SOMBRA, 6)
	Dibujo.caja(lienzo, cinta.grow_individual(-3, -3, -3, -6), P.CREMA, 6)
	var x: float = cinta.position.x + 22
	for letra: String in SUBTITULO:
		draw_char(fuente, Vector2(x, cinta.position.y + 26), letra, TAMANO_SUBTITULO, P.TINTA)
		x += fuente.get_string_size(letra, 0, -1, TAMANO_SUBTITULO).x + separacion
	Dibujo.remache(lienzo, cinta.position + Vector2(11, 17), 3.5, P.LATON_SOMBRA)
	Dibujo.remache(lienzo, cinta.position + Vector2(cinta.size.x - 11, 17), 3.5, P.LATON_SOMBRA)
