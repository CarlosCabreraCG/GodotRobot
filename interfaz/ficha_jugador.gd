@tool
extends Control
## Chapa con el simbolo y el color de un jugador.

const Dibujo := preload("res://interfaz/dibujo.gd")

@export var indice: int = 0:
	set(valor):
		indice = valor
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	Dibujo.ficha(get_canvas_item(), indice, size * 0.5, minf(size.x, size.y) * 0.5)
