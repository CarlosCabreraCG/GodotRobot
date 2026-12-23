extends Control
## Ficha con el color del estado del robot y una forma distinta para cada uno.

const P := preload("res://interfaz/paleta.gd")
const Dibujo := preload("res://interfaz/dibujo.gd")
const COLORES := P.ESTADOS

var estado: Tipos.EstadoRobot = Tipos.EstadoRobot.ESPERA:
	set(valor):
		if estado != valor and is_inside_tree():
			_pulsar()
		estado = valor
		queue_redraw()

## Agranda la ficha un instante al cambiar de estado.
var _pulso: float = 1.0:
	set(valor):
		_pulso = valor
		queue_redraw()


func _pulsar() -> void:
	_pulso = 1.3
	create_tween().tween_property(self, ^"_pulso", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var lado: float = minf(size.x, size.y) * _pulso
	var ficha: Rect2 = Rect2((size - Vector2.ONE * lado) * 0.5, Vector2.ONE * lado)
	Dibujo.caja(get_canvas_item(), ficha, P.TINTA, 12)
	Dibujo.caja(get_canvas_item(), ficha.grow(-3), COLORES[estado].darkened(0.4), 10)
	Dibujo.caja(get_canvas_item(), ficha.grow_individual(-3, -3, -3, -7), COLORES[estado], 10)
	# Las formas se definen en un cuadro de -1 a 1 centrado en la ficha.
	var escala: float = lado * 0.31
	draw_set_transform(size * 0.5 - Vector2(0, 2), 0.0, Vector2.ONE * escala)
	var color: Color = P.TINTA
	var grosor: float = 0.2
	match estado:
		Tipos.EstadoRobot.BOVEDA: # Candado
			draw_arc(Vector2(0, -0.1), 0.42, PI, TAU, 24, color, grosor, true)
			draw_rect(Rect2(-0.65, -0.1, 1.3, 0.9), color)
			draw_circle(Vector2(0, 0.32), 0.16, COLORES[estado])
		Tipos.EstadoRobot.ESPERA: # Pausa
			draw_arc(Vector2.ZERO, 0.8, 0.0, TAU, 40, color, grosor, true)
			draw_rect(Rect2(-0.34, -0.38, 0.22, 0.76), color)
			draw_rect(Rect2(0.12, -0.38, 0.22, 0.76), color)
		Tipos.EstadoRobot.SIGUIENDO: # Doble flecha
			for x: float in [-0.65, 0.05]:
				draw_polyline([Vector2(x, -0.6), Vector2(x + 0.6, 0), Vector2(x, 0.6)],
						color, 0.24, true)
		Tipos.EstadoRobot.LLAMADO: # Ondas de llamada
			draw_circle(Vector2(0, 0.6), 0.18, color)
			for radio: float in [0.5, 0.88, 1.26]:
				draw_arc(Vector2(0, 0.6), radio, -PI * 0.78, -PI * 0.22, 24, color, grosor, true)
		Tipos.EstadoRobot.APAGADO: # Boton de encendido
			draw_arc(Vector2(0, 0.08), 0.7, -PI * 0.3, PI * 1.3, 40, color, grosor, true)
			draw_line(Vector2(0, -0.85), Vector2(0, 0.05), color, grosor, true)
		Tipos.EstadoRobot.CARGADO: # Caja levantada
			draw_colored_polygon([Vector2(0, -0.95), Vector2(0.5, -0.4), Vector2(-0.5, -0.4)], color)
			draw_rect(Rect2(-0.45, -0.2, 0.9, 0.6), color)
			draw_polyline([Vector2(-0.8, 0.2), Vector2(-0.8, 0.75), Vector2(0.8, 0.75),
					Vector2(0.8, 0.2)], color, grosor, true)
		Tipos.EstadoRobot.CONFUNDIDO: # Espiral
			var puntos: PackedVector2Array = []
			for i: int in 61:
				var avance: float = i / 60.0
				puntos.append(Vector2.from_angle(avance * TAU * 2.5) * avance * 0.88)
			draw_polyline(puntos, color, grosor, true)
