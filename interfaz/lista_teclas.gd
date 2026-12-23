extends GridContainer
## Rejilla de dos columnas: tecla y uso.


## Cada fila es [texto de la tecla, uso].
func mostrar(filas: Array[PackedStringArray]) -> void:
	for hijo: Node in get_children():
		remove_child(hijo)
		hijo.queue_free()
	for fila: PackedStringArray in filas:
		add_child(_crear_texto(fila[0], &"Tecla"))
		add_child(_crear_texto(fila[1], &"UsoTecla"))


func _crear_texto(texto: String, variante: StringName) -> Label:
	var etiqueta: Label = Label.new()
	etiqueta.text = texto
	etiqueta.theme_type_variation = variante
	if variante == &"Tecla":
		# Cada tecla se ajusta a su texto, pegada a su uso.
		etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		etiqueta.size_flags_horizontal = Control.SIZE_SHRINK_END
		etiqueta.custom_minimum_size.x = 32.0
	return etiqueta
