extends Control
## Dibuja una forma distinta por cada estado del robot, ademas del color.

const COLORES: Dictionary[Tipos.EstadoRobot, Color] = {
	Tipos.EstadoRobot.BOVEDA: Color(0.72, 0.75, 0.8),
	Tipos.EstadoRobot.ESPERA: Color(1.0, 1.0, 1.0),
	Tipos.EstadoRobot.SIGUIENDO: Color(0.4, 0.9, 0.5),
	Tipos.EstadoRobot.LLAMADO: Color(1.0, 0.8, 0.2),
	Tipos.EstadoRobot.APAGADO: Color(0.62, 0.68, 0.78),
	Tipos.EstadoRobot.CARGADO: Color(0.4, 0.75, 1.0),
	Tipos.EstadoRobot.CONFUNDIDO: Color(1.0, 0.5, 0.85),
}

var estado: Tipos.EstadoRobot = Tipos.EstadoRobot.ESPERA:
	set(valor):
		estado = valor
		queue_redraw()


func _draw() -> void:
	# Las formas se definen en un cuadro de -1 a 1 centrado en el control.
	var escala: float = minf(size.x, size.y) * 0.5
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * escala)
	var color: Color = COLORES[estado]
	var grosor: float = 0.16
	match estado:
		Tipos.EstadoRobot.BOVEDA: # Candado
			draw_arc(Vector2(0, -0.1), 0.42, PI, TAU, 24, color, grosor, true)
			draw_rect(Rect2(-0.65, -0.1, 1.3, 0.9), color)
			draw_circle(Vector2(0, 0.32), 0.16, Color.BLACK)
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
