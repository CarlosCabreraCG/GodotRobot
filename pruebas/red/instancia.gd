extends Node
## Escena inicial de las instancias de prueba. Hace el papel del menu: deja que Red procese
## sus argumentos y entra en Partida. El piloto cuelga de la raiz para sobrevivir al cambio.

const Piloto = preload("res://pruebas/red/piloto.gd")

func _ready() -> void:
	get_tree().root.add_child.call_deferred(Piloto.new())
