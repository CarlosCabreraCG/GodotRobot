extends RefCounted
## Controles del contrato, compartidos por el menu y la ayuda del HUD.

## Tecla y uso.
const LISTA: Array[Array] = [
	["WASD", "Moverse"],
	["Espacio", "Saltar"],
	["Ratón", "Mirar"],
	["Clic izq.", "Golpear"],
	["Q", "Reclamar o apagar el robot"],
	["E", "Cargar o soltar el robot"],
	["F", "Interruptor: llamar al robot"],
	["V", "Primera o tercera persona"],
	["Esc", "Liberar o capturar el ratón"],
]


## Rellena una rejilla de dos columnas.
static func rellenar(rejilla: GridContainer, filas: Array[Array]) -> void:
	for hijo: Node in rejilla.get_children():
		rejilla.remove_child(hijo)
		hijo.queue_free()
	for fila: Array in filas:
		var tecla: Label = Label.new()
		tecla.text = fila[0]
		tecla.modulate = Color(1.0, 0.85, 0.4)
		tecla.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var uso: Label = Label.new()
		uso.text = fila[1]
		rejilla.add_child(tecla)
		rejilla.add_child(uso)
