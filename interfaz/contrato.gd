extends Control
## El pacto como un papel con las dos chapas. Al romperse se rasga por la mitad.

const P := preload("res://interfaz/paleta.gd")
const Dibujo := preload("res://interfaz/dibujo.gd")
const PAPEL: Vector2 = Vector2(250, 84)
const DIENTES: int = 6

var indices: Vector2i = Vector2i.ZERO
## 0 entero, 1 rasgado del todo.
var rotura: float = 0.0:
	set(valor):
		rotura = valor
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(PAPEL.x + 90.0, PAPEL.y + 20.0)


func _draw() -> void:
	for lado: int in [-1, 1]:
		draw_set_transform(size * 0.5 + Vector2(lado * rotura * 30.0, 0), lado * rotura * 0.13)
		_dibujar_mitad(lado)
	draw_set_transform(Vector2.ZERO)


func _dibujar_mitad(lado: int) -> void:
	var lienzo: RID = get_canvas_item()
	var medio: Vector2 = PAPEL * 0.5
	var borde: PackedVector2Array = [Vector2(lado * medio.x, medio.y), Vector2(lado * medio.x, -medio.y)]
	for i: int in DIENTES + 1:
		var x: float = 0.0 if rotura == 0.0 else (7.0 if i % 2 == 0 else -7.0)
		borde.append(Vector2(x, lerpf(-medio.y, medio.y, float(i) / DIENTES)))
	var sombra: PackedVector2Array = []
	for punto: Vector2 in borde:
		sombra.append(punto + Vector2(0, 5))
	Dibujo.poligono(lienzo, sombra, P.TINTA)
	Dibujo.poligono(lienzo, borde, P.CREMA_CLARA)
	# Contorno; por el corte solo cuando esta rasgado.
	var linea: PackedVector2Array = borde.duplicate()
	if rotura == 0.0:
		linea = [borde[-1], borde[0], borde[1], borde[2]]
	else:
		linea.append(borde[0])
	Dibujo.linea(lienzo, linea, P.TINTA, 3.0)
	for i: int in 3:
		var y: float = -22.0 + i * 13.0
		Dibujo.linea(lienzo, [Vector2(lado * 14.0, y), Vector2(lado * (50.0 - i * 6.0), y)], P.LATON_SOMBRA, 3.0)
	# Firma
	Dibujo.linea(lienzo, [Vector2(lado * 14.0, 26), Vector2(lado * 24.0, 20), Vector2(lado * 32.0, 28),
			Vector2(lado * 44.0, 21)], P.TINTA, 2.5)
	Dibujo.ficha(lienzo, indices.x if lado < 0 else indices.y, Vector2(lado * 86.0, 0), 31.0)
