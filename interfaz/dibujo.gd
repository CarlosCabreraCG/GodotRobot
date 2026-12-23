@tool
extends RefCounted
## Formas comunes de la interfaz, dibujadas sobre un lienzo (get_canvas_item()).

const P := preload("res://interfaz/paleta.gd")


static func caja(lienzo: RID, rect: Rect2, color: Color, radio: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = color
	estilo.set_corner_radius_all(maxi(0, roundi(radio)))
	estilo.corner_detail = 8
	estilo.draw(lienzo, rect)


static func marco(lienzo: RID, rect: Rect2, color: Color, grosor: float, radio: float) -> void:
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.draw_center = false
	estilo.border_color = color
	estilo.set_border_width_all(roundi(grosor))
	estilo.set_corner_radius_all(maxi(0, roundi(radio)))
	estilo.draw(lienzo, rect)


static func circulo(lienzo: RID, centro: Vector2, radio: float, color: Color) -> void:
	RenderingServer.canvas_item_add_circle(lienzo, centro, radio, color, true)


static func remache(lienzo: RID, centro: Vector2, radio: float, color: Color) -> void:
	circulo(lienzo, centro + Vector2(0.0, radio * 0.3), radio * 1.1, Color(0, 0, 0, 0.35))
	circulo(lienzo, centro, radio, color)
	circulo(lienzo, centro - Vector2.ONE * radio * 0.25, radio * 0.4, color.lightened(0.45))


## Franjas diagonales de peligro, recortadas al rectangulo.
static func franjas(lienzo: RID, rect: Rect2, color: Color) -> void:
	var limite: PackedVector2Array = [rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)]
	var ancho: float = 14.0
	var x: float = rect.position.x - rect.size.y
	while x < rect.end.x:
		var franja: PackedVector2Array = [Vector2(x + rect.size.y, rect.position.y),
				Vector2(x + rect.size.y + ancho, rect.position.y),
				Vector2(x + ancho, rect.end.y), Vector2(x, rect.end.y)]
		for trozo: PackedVector2Array in Geometry2D.intersect_polygons(franja, limite):
			poligono(lienzo, trozo, color)
		x += ancho * 2.0


static func poligono(lienzo: RID, puntos: PackedVector2Array, color: Color) -> void:
	var colores: PackedColorArray = []
	colores.resize(puntos.size())
	colores.fill(color)
	RenderingServer.canvas_item_add_polygon(lienzo, puntos, colores)


static func linea(lienzo: RID, puntos: PackedVector2Array, color: Color, grosor: float) -> void:
	RenderingServer.canvas_item_add_polyline(lienzo, puntos, PackedColorArray([color]), grosor, true)


static func arco(lienzo: RID, centro: Vector2, radio: float, desde: float, hasta: float,
		color: Color, grosor: float) -> void:
	var puntos: PackedVector2Array = []
	for i: int in 33:
		puntos.append(centro + Vector2.from_angle(lerpf(desde, hasta, i / 32.0)) * radio)
	linea(lienzo, puntos, color, grosor)


static func engranaje(lienzo: RID, centro: Vector2, radio: float, dientes: int,
		color: Color, hueco: Color) -> void:
	for i: int in dientes:
		var eje: Vector2 = Vector2.from_angle(TAU * i / dientes)
		var lado: Vector2 = eje.orthogonal() * radio * 0.17
		poligono(lienzo, [centro + eje * radio * 0.8 - lado * 1.3, centro + eje * radio * 1.2 - lado,
				centro + eje * radio * 1.2 + lado, centro + eje * radio * 0.8 + lado * 1.3], color)
	circulo(lienzo, centro, radio, color)
	circulo(lienzo, centro, radio * 0.68, hueco)
	for i: int in 5:
		var fin: Vector2 = Vector2.from_angle(TAU * i / 5.0 + 0.3) * radio * 0.75
		linea(lienzo, [centro, centro + fin], color, radio * 0.17)
	circulo(lienzo, centro, radio * 0.25, color)
	circulo(lienzo, centro, radio * 0.1, hueco)


## Chapa de jugador: aro de su color y simbolo claro sobre fondo oscuro, como en su saco.
static func ficha(lienzo: RID, indice: int, centro: Vector2, radio: float) -> void:
	circulo(lienzo, centro, radio, P.TINTA)
	circulo(lienzo, centro, radio * 0.93, P.CREMA_CLARA)
	circulo(lienzo, centro, radio * 0.87, color_jugador(indice))
	circulo(lienzo, centro, radio * 0.66, P.TINTA)
	simbolo(lienzo, indice, centro, radio * 0.5, P.CREMA_CLARA)


static func color_jugador(indice: int) -> Color:
	return P.VERDE if indice < 0 else P.JUGADORES[indice % P.JUGADORES.size()]


## Estrella, rayo, trebol o corona. Cualquier otro indice es un punto.
static func simbolo(lienzo: RID, indice: int, centro: Vector2, radio: float, color: Color) -> void:
	var puntos: PackedVector2Array = []
	match indice:
		0:
			for i: int in 10:
				puntos.append(Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * (1.1 if i % 2 == 0 else 0.5))
		1:
			puntos = [Vector2(0.35, -1.1), Vector2(-0.65, 0.2), Vector2(-0.08, 0.2), Vector2(-0.35, 1.1),
					Vector2(0.65, -0.25), Vector2(0.1, -0.25)]
		2:
			for hoja: Vector2 in [Vector2(0, -0.5), Vector2(-0.5, 0.12), Vector2(0.5, 0.12)]:
				circulo(lienzo, centro + hoja * radio, radio * 0.48, color)
			puntos = [Vector2(-0.1, -0.1), Vector2(0.1, -0.1), Vector2(0.3, 1.0), Vector2(-0.3, 1.0)]
		3:
			puntos = [Vector2(-0.95, 0.7), Vector2(-0.95, -0.55), Vector2(-0.45, 0.0), Vector2(0, -0.85),
					Vector2(0.45, 0.0), Vector2(0.95, -0.55), Vector2(0.95, 0.7)]
		_:
			circulo(lienzo, centro, radio * 0.5, color)
			return
	for i: int in puntos.size():
		puntos[i] = centro + puntos[i] * radio
	poligono(lienzo, puntos, color)
