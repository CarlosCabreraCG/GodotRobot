extends VBoxContainer
## Una fila por jugador: puesto, chapa, nombre, detalle y puntos.

const FichaJugador := preload("res://interfaz/ficha_jugador.gd")
const Jugadores := preload("res://interfaz/jugadores.gd")

## Sobre placa crema en vez de oscura, y mas grande.
@export var en_papel: bool = false


func vaciar() -> void:
	for hijo: Node in get_children():
		remove_child(hijo)
		hijo.queue_free()


## "puesto", "detalle" y "puntos" pueden ir vacios.
func anadir(id: int, puesto: String, detalle: String, puntos: String) -> void:
	var fila: HBoxContainer = HBoxContainer.new()
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.theme_type_variation = &"FilaMedidor"
	if not puesto.is_empty():
		var orden: Label = _crear_texto(puesto, true)
		orden.custom_minimum_size.x = 40.0
		fila.add_child(orden)
	var ficha: FichaJugador = FichaJugador.new()
	ficha.indice = Jugadores.indice(id)
	ficha.custom_minimum_size = Vector2.ONE * (42.0 if en_papel else 28.0)
	fila.add_child(ficha)
	var es_local: bool = id == Red.id_local()
	var nombre: String = Jugadores.nombre_propio(id)
	var etiqueta: Label = _crear_texto(tr("%s (tú)") % nombre if es_local else nombre, es_local)
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(etiqueta)
	if not detalle.is_empty():
		fila.add_child(_crear_texto(detalle, false))
	if not puntos.is_empty():
		var total: Label = _crear_texto(puntos, true)
		total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		total.custom_minimum_size.x = 64.0 if en_papel else 24.0
		fila.add_child(total)
	add_child(fila)


func _crear_texto(texto: String, destacado: bool) -> Label:
	var etiqueta: Label = Label.new()
	etiqueta.text = texto
	if en_papel:
		etiqueta.theme_type_variation = &"FilaPapelDestacada" if destacado else &"FilaPapel"
	else:
		etiqueta.theme_type_variation = &"TituloMedidor" if destacado else &"UsoTecla"
	return etiqueta
