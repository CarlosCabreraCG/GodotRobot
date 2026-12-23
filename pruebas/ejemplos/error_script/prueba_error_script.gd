extends "res://pruebas/caso.gd"
## Error de script a proposito, antes y despues de una espera.

func prueba_error_inmediato() -> void:
	comprobar(true, "")
	var nada: Variant = null
	nada.metodo_inexistente()

func prueba_error_tras_esperar() -> void:
	comprobar(true, "")
	await arbol.process_frame
	var nada: Variant = null
	nada.metodo_inexistente()
