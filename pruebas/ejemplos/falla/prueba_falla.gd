extends "res://pruebas/caso.gd"
## Falla a proposito. Fuera del conjunto normal: la usa prueba_ejecutor.gd.

func prueba_que_falla() -> void:
	igual(1 + 1, 3, "suma mal a proposito")
