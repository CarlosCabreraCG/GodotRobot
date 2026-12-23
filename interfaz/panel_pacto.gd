extends VBoxContainer
## Propuestas de pacto con su tiempo, y aviso al hacerse o romperse.
## Solo recibe senales si el jugador local es uno de los dos.

const Jugadores := preload("res://interfaz/jugadores.gd")
const MiPacto := preload("res://interfaz/mi_pacto.gd")
const FichaJugador := preload("res://interfaz/ficha_jugador.gd")
const Contrato := preload("res://interfaz/contrato.gd")

const DURACION_ANUNCIO: float = 3.5

## "de>a" -> {"fila": Control, "barra": ProgressBar, "recibida": bool}.
var _propuestas: Dictionary[String, Dictionary] = {}
var _anuncio_restante: float = 0.0

@onready var _lista: VBoxContainer = $Propuestas
@onready var _anuncio: VBoxContainer = $Anuncio
@onready var _contrato: Contrato = $Anuncio/Contrato
@onready var _placa: PanelContainer = $Anuncio/Placa
@onready var _titulo: Label = $Anuncio/Placa/Textos/Titulo
@onready var _detalle: Label = $Anuncio/Placa/Textos/Detalle


func _ready() -> void:
	_anuncio.hide()
	Eventos.pacto_propuesto.connect(_al_proponer)
	Eventos.pacto_propuesta_cerrada.connect(_quitar)
	Eventos.pacto_hecho.connect(_al_hacerse)
	Eventos.pacto_terminado.connect(_al_terminar)
	Eventos.fase_cambio.connect(_al_cambiar_fase)
	Eventos.controles_cambiados.connect(_actualizar_teclas)


func anunciando() -> bool:
	return _anuncio.visible


func hay_propuesta_recibida() -> bool:
	return _propuestas.values().any(func(propuesta: Dictionary) -> bool: return propuesta["recibida"])


func _process(delta: float) -> void:
	for clave: String in _propuestas.keys():
		var barra: ProgressBar = _propuestas[clave]["barra"]
		barra.value -= delta
		if barra.value <= 0.0:
			_borrar(clave)
	if _anuncio.visible:
		_anuncio_restante -= delta
		_anuncio.visible = _anuncio_restante > 0.0


func _al_proponer(de_id: int, a_id: int, duracion: float) -> void:
	_quitar(de_id, a_id)
	var recibida: bool = a_id == Red.id_local()
	var otro_id: int = de_id if recibida else a_id
	var fila: PanelContainer = _nodo(PanelContainer.new(), &"PanelHud")
	fila.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var contenido: HBoxContainer = _nodo(HBoxContainer.new(), &"FilaSeparada")
	fila.add_child(contenido)
	var ficha: FichaJugador = FichaJugador.new()
	ficha.indice = Jugadores.indice(otro_id)
	ficha.custom_minimum_size = Vector2(44, 44) if recibida else Vector2(30, 30)
	ficha.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	contenido.add_child(ficha)
	var textos: VBoxContainer = _nodo(VBoxContainer.new(), &"")
	textos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	contenido.add_child(textos)
	var texto: Label = _nodo(Label.new(), &"Objetivo" if recibida else &"UsoTecla")
	texto.text = (tr("%s te propone un pacto") if recibida else tr("Esperas la respuesta de %s")) \
			% Jugadores.nombre(otro_id)
	textos.add_child(texto)
	var barra: ProgressBar = _nodo(ProgressBar.new(), &"BarraApagado")
	barra.show_percentage = false
	barra.step = 0.001
	barra.max_value = maxf(duracion, 0.01)
	barra.value = duracion
	barra.custom_minimum_size.y = 8.0
	textos.add_child(barra)
	if recibida:
		var tecla: Label = _nodo(Label.new(), &"Tecla")
		tecla.name = "Tecla"
		tecla.text = Controles.texto(&"pactar")
		tecla.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		contenido.add_child(tecla)
		var aceptar: Label = _nodo(Label.new(), &"TextoDestacado")
		aceptar.text = tr("Aceptar de cerca")
		contenido.add_child(aceptar)
	_lista.add_child(fila)
	_propuestas[_clave(de_id, a_id)] = {"fila": fila, "barra": barra, "recibida": recibida}


func _quitar(de_id: int, a_id: int) -> void:
	_borrar(_clave(de_id, a_id))


func _borrar(clave: String) -> void:
	if not _propuestas.has(clave):
		return
	var fila: Control = _propuestas[clave]["fila"]
	_propuestas.erase(clave)
	_lista.remove_child(fila)
	fila.queue_free()


func _al_hacerse(companero_id: int) -> void:
	_vaciar()
	_contrato.rotura = 0.0
	_anunciar(companero_id, &"PanelError", tr("¡Pacto con %s!") % Jugadores.nombre(companero_id),
			tr("No os golpeáis. Juntos en la salida, escapáis en %d s") % roundi(Valores.DURACION_ESCAPE_PACTO))


func _al_terminar(companero_id: int, fin: Tipos.FinPacto, autor_id: int) -> void:
	_vaciar()
	var nombre: String = Jugadores.nombre(companero_id)
	match fin:
		Tipos.FinPacto.ROTO:
			var fui_yo: bool = autor_id == Red.id_local()
			_anunciar(companero_id, &"PanelAlarma",
					tr("¡Has traicionado a %s!") % nombre if fui_yo
					else tr("¡%s TE HA TRAICIONADO!") % nombre.to_upper(),
					tr("Ya puede golpearte: ¡corre!") if fui_yo else tr("Vuelve a ser tu rival: ¡a por él!"))
			_rasgar()
		Tipos.FinPacto.BAJA:
			_anunciar(companero_id, &"PanelError", tr("Te quedas sin pacto"),
					tr("Se ha ido un jugador de la partida"))
			_rasgar()
		Tipos.FinPacto.FIN_RONDA:
			_anuncio.hide()


func _anunciar(companero_id: int, placa: StringName, titulo: String, detalle: String) -> void:
	_contrato.indices = Vector2i(Jugadores.indice(Red.id_local()), Jugadores.indice(companero_id))
	_placa.theme_type_variation = placa
	_titulo.text = titulo
	_detalle.text = detalle
	_anuncio_restante = DURACION_ANUNCIO
	_anuncio.show()
	_anuncio.modulate = Color(1.8, 1.8, 1.8)
	create_tween().tween_property(_anuncio, ^"modulate", Color.WHITE, 0.25)


func _rasgar() -> void:
	_contrato.rotura = 0.0
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
			.tween_property(_contrato, ^"rotura", 1.0, 0.25)


func _al_cambiar_fase(fase: Tipos.FaseRonda, _ronda: int) -> void:
	if fase in [Tipos.FaseRonda.PERSECUCION, Tipos.FaseRonda.EMERGENCIA]:
		return
	_vaciar()
	_anuncio.hide()


func _vaciar() -> void:
	for clave: String in _propuestas.keys():
		_borrar(clave)


func _actualizar_teclas() -> void:
	for tecla: Node in _lista.find_children("Tecla", "Label", true, false):
		(tecla as Label).text = Controles.texto(&"pactar")


func _clave(de_id: int, a_id: int) -> String:
	return "%d>%d" % [de_id, a_id]


func _nodo(nodo: Control, variante: StringName) -> Control:
	nodo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nodo.theme_type_variation = variante
	return nodo
