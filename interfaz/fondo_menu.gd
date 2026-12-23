@tool
extends Control
## Escena del menu: el robot bajo el foco, con las manos arriba, y dos ladrones al acecho.
## Los ojos siguen al raton.

const P := preload("res://interfaz/paleta.gd")
const Dibujo := preload("res://interfaz/dibujo.gd")
## La ilustracion ocupa lo que queda a la derecha de la columna del menu.
const MARGEN_IZQUIERDO: float = 560.0
const ALTO_ROBOT: float = 376.0
## Los ladrones se agarran a los extremos del pedestal.
const LADO_LADRON: float = 186.0
const PASO_MIRADA: float = 0.02

var _mirada: Vector2 = Vector2.ZERO


func _input(evento: InputEvent) -> void:
	if not evento is InputEventMouseMotion or not is_visible_in_tree():
		return
	var cara: Vector2 = Vector2(_centro_x(), size.y * 0.33)
	var nueva: Vector2 = ((get_local_mouse_position() - cara) / 400.0).limit_length(1.0)
	if nueva.distance_to(_mirada) > PASO_MIRADA:
		_mirada = nueva
		queue_redraw()


func _centro_x() -> float:
	return (MARGEN_IZQUIERDO + size.x) * 0.5


func _draw() -> void:
	var lienzo: RID = get_canvas_item()
	var suelo: float = size.y * 0.73
	_dibujar_pared(lienzo, suelo)
	_dibujar_suelo(lienzo, suelo)
	_dibujar_foco(lienzo, suelo)
	_dibujar_caja_juguetes(lienzo, Rect2(size.x - 96.0, suelo - 40.0, 170.0, 140.0))
	var pedestal: float = suelo - 6.0
	var x: float = _centro_x()
	_dibujar_ladron(Vector2(x - LADO_LADRON, pedestal - 26.0), 0.84, P.LADRON_ROJO, -0.12)
	_dibujar_ladron(Vector2(x + LADO_LADRON, pedestal - 38.0), 0.9, P.LADRON_AZUL, 0.1)
	_dibujar_pedestal(lienzo, pedestal)
	_dibujar_guantes(lienzo, Vector2(x - LADO_LADRON, pedestal), 40.0)
	_dibujar_guantes(lienzo, Vector2(x + LADO_LADRON, pedestal), 40.0)
	var escala: float = minf(1.0, (pedestal - 102.0) / ALTO_ROBOT)
	_dibujar_robot(Vector2(_centro_x(), pedestal), escala)
	draw_set_transform(Vector2.ZERO)


func _dibujar_pared(lienzo: RID, suelo: float) -> void:
	var pared: Color = P.PETROLEO.lerp(P.VERDE, 0.42)
	var junta: Color = P.PETROLEO.lerp(P.VERDE, 0.22)
	draw_rect(Rect2(0, 0, size.x, suelo), junta)
	var celda: Vector2 = Vector2(168.0, 142.0)
	for columna: int in ceili(size.x / celda.x):
		for fila: int in ceili(suelo / celda.y):
			var placa: Rect2 = Rect2(Vector2(columna, fila) * celda + Vector2(-20, 34), celda).grow(-5)
			Dibujo.caja(lienzo, placa, junta.darkened(0.25), 10)
			Dibujo.caja(lienzo, placa.grow_individual(0, 0, 0, -3), pared, 10)
			for esquina: Vector2 in [Vector2(12, 12), Vector2(placa.size.x - 12, 12),
					Vector2(12, placa.size.y - 14), placa.size - Vector2(12, 14)]:
				Dibujo.circulo(lienzo, placa.position + esquina, 3.0, P.LATON_SOMBRA)
	# Engranajes tras la columna del menu y junto al borde derecho.
	Dibujo.engranaje(lienzo, Vector2(24, suelo * 0.62), 96, 12, P.LATON_SOMBRA, junta)
	Dibujo.engranaje(lienzo, Vector2(size.x - 40, suelo * 0.42), 62, 10, P.LATON_SOMBRA, junta)
	Dibujo.engranaje(lienzo, Vector2(size.x - 134, suelo * 0.3), 38, 8,
			P.LATON.lerp(P.LATON_SOMBRA, 0.5), junta)
	# Tuberia
	draw_rect(Rect2(0, 8, size.x, 30), P.TINTA)
	draw_rect(Rect2(0, 11, size.x, 24), P.VERDE_HONDO)
	draw_rect(Rect2(0, 14, size.x, 5), P.VERDE)
	for x: float in range(90, int(size.x), 230):
		Dibujo.caja(lienzo, Rect2(x, 3, 22, 40), P.TINTA, 5)
		Dibujo.caja(lienzo, Rect2(x + 3, 6, 16, 34), P.LATON, 3)


func _dibujar_suelo(lienzo: RID, suelo: float) -> void:
	draw_rect(Rect2(0, suelo, size.x, size.y - suelo), P.PETROLEO.lerp(P.VERDE, 0.1))
	draw_rect(Rect2(0, suelo - 16, size.x, 16), P.TINTA)
	var fuga: Vector2 = Vector2(_centro_x(), suelo - 300)
	for i: int in range(-9, 10):
		var abajo: Vector2 = Vector2(_centro_x() + i * 170.0, size.y)
		var arriba: Vector2 = fuga.lerp(abajo, (suelo - fuga.y) / (abajo.y - fuga.y))
		Dibujo.linea(lienzo, [arriba, abajo], P.TINTA, 2.0)


func _dibujar_foco(lienzo: RID, suelo: float) -> void:
	var x: float = _centro_x()
	var luz: Color = Color(P.CREMA_CLARA, 0.5)
	var fin: Color = Color(P.CREMA_CLARA, 0.06)
	for ancho: float in [0.72, 1.0]:
		draw_polygon([Vector2(x - 34, 66), Vector2(x + 34, 66),
				Vector2(x + 235 * ancho, suelo + 50), Vector2(x - 235 * ancho, suelo + 50)],
				[Color(luz, 0.3), Color(luz, 0.3), fin, fin])
	draw_rect(Rect2(x - 4, 30, 8, 18), P.TINTA)
	draw_colored_polygon([Vector2(x - 20, 42), Vector2(x + 20, 42), Vector2(x + 50, 74),
			Vector2(x - 50, 74)], P.TINTA)
	draw_colored_polygon([Vector2(x - 17, 45), Vector2(x + 17, 45), Vector2(x + 43, 70),
			Vector2(x - 43, 70)], P.LATON)
	Dibujo.caja(lienzo, Rect2(x - 40, 68, 80, 8), P.CREMA_CLARA, 4)


## Su frente llega hasta abajo: encima va la placa con las teclas.
func _dibujar_pedestal(lienzo: RID, arriba: float) -> void:
	var x: float = _centro_x()
	Dibujo.caja(lienzo, Rect2(x - 224, arriba + 10, 448, size.y), P.TINTA, 0)
	Dibujo.caja(lienzo, Rect2(x - 220, arriba + 10, 440, size.y), P.VERDE_HONDO, 0)
	Dibujo.caja(lienzo, Rect2(x - 220, arriba + 10, 440, 24), P.VERDE_SOMBRA, 0)
	Dibujo.caja(lienzo, Rect2(x - 244, arriba - 4, 488, 32), P.TINTA, 10)
	Dibujo.caja(lienzo, Rect2(x - 240, arriba, 480, 24), P.LATON_SOMBRA, 7)
	Dibujo.caja(lienzo, Rect2(x - 240, arriba, 480, 17), P.LATON, 7)
	for lado: float in [-205.0, 205.0]:
		Dibujo.remache(lienzo, Vector2(x + lado, arriba + 46), 5, P.LATON)


func _dibujar_caja_juguetes(lienzo: RID, rect: Rect2) -> void:
	Dibujo.caja(lienzo, rect.grow(4), P.TINTA, 10)
	Dibujo.caja(lienzo, rect, P.VERDE_HONDO, 7)
	var tapa: Rect2 = Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.32))
	Dibujo.caja(lienzo, tapa, P.LATON.lerp(P.NARANJA_SOMBRA, 0.45), 7)
	draw_rect(Rect2(tapa.position.x, tapa.end.y - 2, tapa.size.x, 4), P.TINTA)
	for lado: float in [0.16, 0.76]:
		draw_rect(Rect2(rect.position.x + rect.size.x * lado, rect.position.y, 12, rect.size.y), P.LATON)
	var centro: Vector2 = rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.68)
	var estrella: PackedVector2Array = []
	for i: int in 10:
		var radio: float = 17.0 if i % 2 == 0 else 7.5
		estrella.append(centro + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * radio)
	draw_colored_polygon(estrella, P.CREMA)


## Cabeza y manos asomando; el origen es la barbilla.
func _dibujar_ladron(pos: Vector2, escala: float, color: Color, giro: float) -> void:
	draw_set_transform(pos, giro, Vector2.ONE * escala)
	var lienzo: RID = get_canvas_item()
	Dibujo.caja(lienzo, Rect2(-70, -8, 140, 52), P.TINTA, 30)
	Dibujo.caja(lienzo, Rect2(-65, -3, 130, 46), color, 26)
	Dibujo.caja(lienzo, Rect2(-65, 20, 130, 20), P.CREMA, 0)
	Dibujo.caja(lienzo, Rect2(-63, -118, 126, 128), P.TINTA, 52)
	Dibujo.caja(lienzo, Rect2(-58, -113, 116, 118), P.PIEL, 48)
	Dibujo.caja(lienzo, Rect2(-64, -152, 128, 84), P.TINTA, 42)
	Dibujo.caja(lienzo, Rect2(-59, -147, 118, 76), color, 38)
	Dibujo.caja(lienzo, Rect2(-70, -94, 140, 32), P.TINTA, 14)
	Dibujo.caja(lienzo, Rect2(-65, -89, 130, 22), color.darkened(0.18), 10)
	Dibujo.caja(lienzo, Rect2(-60, -62, 120, 34), P.TINTA, 14)
	var hacia: float = signf(_centro_x() - pos.x)
	for lado: float in [-25.0, 25.0]:
		Dibujo.circulo(lienzo, Vector2(lado, -45), 14, P.CREMA_CLARA)
		Dibujo.circulo(lienzo, Vector2(lado + hacia * 6.0, -47), 6.5, P.TINTA)
	Dibujo.circulo(lienzo, Vector2(hacia * 4.0, -22), 11, P.PIEL.darkened(0.14))
	Dibujo.arco(lienzo, Vector2(hacia * 6.0, -14), 16, 0.35, PI - 0.7, P.TINTA, 4.0)
	draw_set_transform(Vector2.ZERO)


## Dos manos agarradas al borde de una caja.
func _dibujar_guantes(lienzo: RID, centro: Vector2, separacion: float) -> void:
	for lado: float in [-separacion, separacion]:
		for dedo: int in 4:
			Dibujo.caja(lienzo, Rect2(centro + Vector2(lado - 22 + dedo * 11.0, -8), Vector2(12, 24)),
					P.CREMA_SOMBRA, 6)
			Dibujo.caja(lienzo, Rect2(centro + Vector2(lado - 20.5 + dedo * 11.0, -6.5), Vector2(9, 21)),
					P.TINTA, 4)


## Origen entre los pies.
func _dibujar_robot(pos: Vector2, escala: float) -> void:
	draw_set_transform(pos, 0.0, Vector2.ONE * escala)
	var lienzo: RID = get_canvas_item()
	var blanco: Color = Color("fbfbf6")
	var sombra: Color = Color("c3cfd2")
	# Cuerda en la espalda
	Dibujo.linea(lienzo, [Vector2(70, -128), Vector2(100, -128)], P.LATON_SOMBRA, 9)
	for y: float in [-145.0, -111.0]:
		Dibujo.arco(lienzo, Vector2(112, y), 14, 0, TAU, P.TINTA, 13)
		Dibujo.arco(lienzo, Vector2(112, y), 14, 0, TAU, P.LATON, 7)
	# Piernas y pies
	for lado: float in [-35.0, 35.0]:
		Dibujo.caja(lienzo, Rect2(lado - 13, -76, 26, 44), P.TINTA, 4)
		Dibujo.caja(lienzo, Rect2(lado - 34, -48, 68, 48), P.TINTA, 18)
		Dibujo.caja(lienzo, Rect2(lado - 30, -44, 60, 34), blanco, 15)
		Dibujo.caja(lienzo, Rect2(lado - 16, -56, 32, 10), P.LATON, 4)
	Dibujo.caja(lienzo, Rect2(-62, -98, 124, 34), P.TINTA, 12)
	# Brazos arriba
	for lado: float in [-1.0, 1.0]:
		var brazo: PackedVector2Array = [Vector2(76 * lado, -172), Vector2(116 * lado, -166),
				Vector2(136 * lado, -206)]
		Dibujo.linea(lienzo, brazo, P.TINTA, 22)
		Dibujo.circulo(lienzo, brazo[1], 11, P.TINTA)
		Dibujo.caja(lienzo, Rect2(brazo[2] - Vector2(20, 8), Vector2(40, 16)), P.TINTA, 6)
		Dibujo.caja(lienzo, Rect2(brazo[2] - Vector2(17, 5), Vector2(34, 10)), P.LATON, 4)
		for dedo: Vector2 in [Vector2(-12, -34), Vector2(0, -40), Vector2(12, -34), Vector2(-20 * lado, -20)]:
			Dibujo.circulo(lienzo, brazo[2] + dedo, 11, P.TINTA)
		Dibujo.circulo(lienzo, brazo[2] + Vector2(0, -20), 21, P.TINTA)
		for dedo: Vector2 in [Vector2(-12, -34), Vector2(0, -40), Vector2(12, -34), Vector2(-20 * lado, -20)]:
			Dibujo.circulo(lienzo, brazo[2] + dedo, 7.5, blanco)
		Dibujo.circulo(lienzo, brazo[2] + Vector2(0, -20), 17, blanco)
	# Torso
	Dibujo.caja(lienzo, Rect2(-82, -198, 164, 118), P.TINTA, 30)
	Dibujo.caja(lienzo, Rect2(-77, -193, 154, 108), sombra, 26)
	Dibujo.caja(lienzo, Rect2(-77, -193, 154, 96), blanco, 26)
	for lado: float in [-78.0, 78.0]:
		Dibujo.circulo(lienzo, Vector2(lado, -172), 19, P.TINTA)
		Dibujo.circulo(lienzo, Vector2(lado, -172), 15, P.LATON)
	Dibujo.caja(lienzo, Rect2(-48, -170, 96, 60), P.CREMA_SOMBRA, 10)
	Dibujo.caja(lienzo, Rect2(-48, -170, 96, 57), P.CREMA, 10)
	Dibujo.circulo(lienzo, Vector2(-28, -154), 7, P.NARANJA)
	Dibujo.circulo(lienzo, Vector2(-28, -130), 7, P.LATON)
	Dibujo.circulo(lienzo, Vector2(16, -142), 23, P.LATON)
	Dibujo.circulo(lienzo, Vector2(16, -142), 17, P.TINTA)
	Dibujo.linea(lienzo, [Vector2(20, -136), Vector2(8, -152)], P.NARANJA, 5)
	Dibujo.caja(lienzo, Rect2(-54, -212, 108, 22), P.TINTA, 9)
	Dibujo.caja(lienzo, Rect2(-50, -208, 100, 14), P.LATON, 6)
	_dibujar_cabeza(lienzo, blanco, sombra)


func _dibujar_cabeza(lienzo: RID, blanco: Color, sombra: Color) -> void:
	Dibujo.circulo(lienzo, Vector2(0, -362), 34, Color(P.LUZ_ROBOT, 0.18))
	Dibujo.circulo(lienzo, Vector2(0, -362), 19, P.TINTA)
	Dibujo.circulo(lienzo, Vector2(0, -362), 15, P.LUZ_ROBOT)
	Dibujo.circulo(lienzo, Vector2(-5, -367), 4, Color.WHITE)
	Dibujo.caja(lienzo, Rect2(-24, -350, 48, 18), P.TINTA, 6)
	Dibujo.caja(lienzo, Rect2(-20, -346, 40, 12), P.LATON, 4)
	for lado: float in [-108.0, 108.0]:
		Dibujo.circulo(lienzo, Vector2(lado, -268), 24, P.TINTA)
		Dibujo.circulo(lienzo, Vector2(lado, -268), 20, P.LATON)
	Dibujo.caja(lienzo, Rect2(-112, -340, 224, 138), P.TINTA, 50)
	Dibujo.caja(lienzo, Rect2(-107, -335, 214, 128), sombra, 46)
	Dibujo.caja(lienzo, Rect2(-107, -335, 214, 117), blanco, 46)
	Dibujo.caja(lienzo, Rect2(-84, -318, 168, 98), P.TINTA, 32)
	for lado: float in [-40.0, 40.0]:
		var ojo: Vector2 = Vector2(lado, -274)
		Dibujo.circulo(lienzo, ojo, 33, P.LATON)
		Dibujo.circulo(lienzo, ojo, 28, P.LUZ_ROBOT)
		Dibujo.circulo(lienzo, ojo + _mirada * 13.0, 12, P.TINTA)
		Dibujo.circulo(lienzo, ojo + _mirada * 13.0 + Vector2(-5, -5), 4.5, Color.WHITE)
		Dibujo.circulo(lienzo, Vector2(lado * 1.7, -238), 8, P.NARANJA)
	# Boca de apuro
	Dibujo.arco(lienzo, Vector2(0, -226), 10, PI + 0.3, TAU - 0.3, P.CREMA_CLARA, 4.0)
