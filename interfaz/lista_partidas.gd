extends VBoxContainer
## Partidas de la red local. Un clic pide entrar en la elegida.

signal partida_elegida(direccion: String, puerto: int)

var _partidas: Array[Dictionary] = []
var _activa: bool = true
var _texto_vacio: String = ""


func _ready() -> void:
	_reconstruir()


func mostrar(partidas: Array[Dictionary]) -> void:
	_partidas = partidas
	_reconstruir()


## Texto que se ve mientras no hay partidas.
func poner_texto_vacio(texto: String) -> void:
	_texto_vacio = texto
	_reconstruir()


func activar(activa: bool) -> void:
	_activa = activa
	_reconstruir()


func _reconstruir() -> void:
	if not is_node_ready():
		return
	var con_foco: String = ""
	for hijo: Node in get_children():
		if hijo is Button and (hijo as Button).has_focus():
			con_foco = hijo.get_meta(&"destino")
		remove_child(hijo)
		hijo.queue_free()
	if _partidas.is_empty():
		var vacio: Label = Label.new()
		vacio.text = _texto_vacio
		vacio.theme_type_variation = &"UsoTecla"
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(vacio)
	for partida: Dictionary in _partidas:
		var boton: Button = _crear_boton(partida)
		add_child(boton)
		if boton.get_meta(&"destino") == con_foco and not boton.disabled:
			boton.grab_focus()


func _crear_boton(partida: Dictionary) -> Button:
	var motivo: String = _motivo_bloqueo(partida)
	var boton: Button = Button.new()
	boton.theme_type_variation = &"BotonPartida"
	boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	boton.text = tr("%s   %d/%d jugadores") % [
			partida["direccion"], partida["jugadores"], partida["maximo"]]
	if not motivo.is_empty():
		boton.text += "   " + motivo
	boton.disabled = not _activa or not motivo.is_empty()
	boton.set_meta(&"destino", "%s:%d" % [partida["direccion"], partida["puerto"]])
	boton.pressed.connect(func() -> void:
		partida_elegida.emit(partida["direccion"], partida["puerto"]))
	return boton


func _motivo_bloqueo(partida: Dictionary) -> String:
	if not partida["compatible"]:
		return tr("Otra versión")
	if partida["jugadores"] >= partida["maximo"]:
		return tr("Llena")
	return ""
