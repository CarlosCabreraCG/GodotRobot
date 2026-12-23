extends Control
## Mira central con contorno oscuro para leerse sobre cualquier fondo.


func _draw() -> void:
	var centro: Vector2 = size * 0.5
	for capa: Array in [[Color(0, 0, 0, 0.7), 5.0, 1.5], [Color.WHITE, 2.0, 0.0]]:
		var extra: float = capa[2]
		for direccion: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(centro + direccion * (5.0 - extra), centro + direccion * (12.0 + extra),
					capa[0], capa[1])
		draw_circle(centro, 1.5 + extra, capa[0])
