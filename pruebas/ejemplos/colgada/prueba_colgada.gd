extends "res://pruebas/caso.gd"
## No termina a proposito.

signal nunca

func _init() -> void:
	limite_segundos = 0.5

func prueba_que_no_termina() -> void:
	comprobar(true, "")
	await nunca
