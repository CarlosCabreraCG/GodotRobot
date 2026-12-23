extends Control
## Cambia las teclas y la sensibilidad. Se superpone al menu o al HUD.
## Mientras esta abierta, el juego no recibe ninguna accion.

signal cerrada

const COLUMNA_MOVIMIENTO: Array[StringName] = [
		&"adelante", &"atras", &"izquierda", &"derecha", &"saltar", &"camara"]
const COLUMNA_ROBOT: Array[StringName] = [
		&"robot", &"cargar", &"llamar", &"golpear", &"usar", &"pausa"]

var _botones: Dictionary[StringName, Button] = {}
## Accion que espera tecla, o "" si no se espera ninguna.
var _en_espera: StringName = &""
## Tecla ya usada por otra accion, pendiente de confirmar el intercambio.
var _codigo_en_uso: String = ""

@onready var _rejilla: GridContainer = %Rejilla
@onready var _mensaje: Label = %Mensaje
@onready var _intercambiar: Button = %Intercambiar
@onready var _otra_tecla: Button = %OtraTecla
@onready var _sensibilidad: HSlider = %Sensibilidad
@onready var _valor_sensibilidad: Label = %ValorSensibilidad
@onready var _volver: Button = %Volver


func _ready() -> void:
	hide()
	set_process_input(false)
	_crear_filas()
	_sensibilidad.min_value = Controles.SENSIBILIDAD_MINIMA
	_sensibilidad.max_value = Controles.SENSIBILIDAD_MAXIMA
	_sensibilidad.value_changed.connect(_al_mover_sensibilidad)
	_intercambiar.pressed.connect(_al_pulsar_intercambiar)
	_otra_tecla.pressed.connect(func() -> void: _esperar(_en_espera))
	%Restaurar.pressed.connect(_al_pulsar_restaurar)
	_volver.pressed.connect(cerrar)
	Eventos.controles_cambiados.connect(_actualizar)


func _exit_tree() -> void:
	if visible:
		Controles.suspender(false)


func abrir() -> void:
	Controles.suspender(true)
	_terminar_espera("")
	show()
	set_process_input(true)
	_botones[Controles.NOMBRES.keys()[0]].grab_focus()


func cerrar() -> void:
	if not visible:
		return
	hide()
	set_process_input(false)
	_terminar_espera("")
	Controles.guardar()
	Controles.suspender(false)
	cerrada.emit()


func _input(evento: InputEvent) -> void:
	var esperando: bool = _en_espera != &"" and _codigo_en_uso.is_empty()
	var es_boton_o_tecla: bool = evento is InputEventKey or evento is InputEventMouseButton
	if not es_boton_o_tecla or not (esperando or _es_escape(evento)):
		return
	get_viewport().set_input_as_handled()
	if not evento.is_pressed() or evento.is_echo():
		return
	if not _es_escape(evento):
		_elegir(Controles.codigo_de(evento))
	elif _en_espera != &"":
		var accion: StringName = _en_espera
		_terminar_espera("")
		_botones[accion].grab_focus()
	else:
		cerrar()


func _es_escape(evento: InputEvent) -> bool:
	return evento is InputEventKey and (evento as InputEventKey).physical_keycode == KEY_ESCAPE


func _esperar(accion: StringName) -> void:
	_terminar_espera(tr("Pulsa la nueva tecla para «%s». Esc cancela.") % _nombre(accion))
	_en_espera = accion
	_actualizar()


func _elegir(codigo: String) -> void:
	var accion: StringName = _en_espera
	if codigo.is_empty():
		_mensaje.text = tr("Esa tecla no se puede usar. Prueba con otra.")
		return
	if not Controles.admite(accion, codigo):
		_mensaje.text = tr("La rueda no sirve para «%s». Prueba con otra tecla.") % _nombre(accion)
		return
	var otra: StringName = Controles.accion_que_usa(codigo, accion)
	if otra == &"":
		Controles.asignar(accion, codigo)
		_terminar_espera(tr("«%s» cambiado.") % _nombre(accion))
		_botones[accion].grab_focus()
		return
	var aviso: String = tr("%s ya se usa para «%s».") % [Controles.texto_codigo(codigo), _nombre(otra)]
	if not Controles.puede_intercambiar(accion, codigo):
		_mensaje.text = aviso + " " + tr("Prueba con otra tecla.")
		return
	_codigo_en_uso = codigo
	_mensaje.text = aviso
	_intercambiar.show()
	_otra_tecla.show()
	_intercambiar.grab_focus()
	_actualizar()


func _al_pulsar_intercambiar() -> void:
	var accion: StringName = _en_espera
	var otra: StringName = Controles.accion_que_usa(_codigo_en_uso, accion)
	Controles.asignar(accion, _codigo_en_uso)
	_terminar_espera(tr("«%s» y «%s» intercambiados.") % [_nombre(accion), _nombre(otra)])
	_botones[accion].grab_focus()


func _al_pulsar_restaurar() -> void:
	Controles.restaurar()
	_terminar_espera(tr("Controles restaurados."))


func _terminar_espera(mensaje: String) -> void:
	_en_espera = &""
	_codigo_en_uso = ""
	_mensaje.text = mensaje
	_intercambiar.hide()
	_otra_tecla.hide()
	_actualizar()


func _al_mover_sensibilidad(valor: float) -> void:
	Controles.cambiar_sensibilidad(valor)
	_mostrar_sensibilidad()


func _actualizar() -> void:
	for accion: StringName in _botones:
		var boton: Button = _botones[accion]
		if accion != _en_espera:
			boton.text = Controles.texto(accion)
		elif _codigo_en_uso.is_empty():
			boton.text = tr("Pulsa…")
		else:
			boton.text = Controles.texto_codigo(_codigo_en_uso)
		boton.theme_type_variation = &"BotonActivo" if accion == _en_espera else &"BotonTecla"
	_sensibilidad.set_value_no_signal(Controles.sensibilidad())
	_mostrar_sensibilidad()


func _mostrar_sensibilidad() -> void:
	_valor_sensibilidad.text = "%d %%" % roundi(Controles.sensibilidad() * 100.0)


## Dos columnas con titulo, separadas por un hueco.
func _crear_filas() -> void:
	_crear_titulo("MOVIMIENTO")
	_rejilla.add_child(_crear_hueco())
	_crear_titulo("ROBOT Y GOLPES")
	for i: int in COLUMNA_MOVIMIENTO.size():
		_crear_fila(COLUMNA_MOVIMIENTO[i])
		_rejilla.add_child(_crear_hueco())
		if i < COLUMNA_ROBOT.size():
			_crear_fila(COLUMNA_ROBOT[i])


func _crear_titulo(texto: String) -> void:
	var etiqueta: Label = Label.new()
	etiqueta.text = texto
	etiqueta.theme_type_variation = &"SeccionPapel"
	_rejilla.add_child(etiqueta)
	_rejilla.add_child(Control.new())


func _crear_hueco() -> Control:
	var hueco: Control = Control.new()
	hueco.custom_minimum_size.x = 24.0
	return hueco


func _crear_fila(accion: StringName) -> void:
	var etiqueta: Label = Label.new()
	etiqueta.text = Controles.NOMBRES[accion]
	etiqueta.theme_type_variation = &"TextoPapel"
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var boton: Button = Button.new()
	boton.name = String(accion).capitalize()
	boton.custom_minimum_size = Vector2(142, 40)
	boton.pressed.connect(_esperar.bind(accion))
	_rejilla.add_child(etiqueta)
	_rejilla.add_child(boton)
	_botones[accion] = boton


func _nombre(accion: StringName) -> String:
	return tr(Controles.NOMBRES[accion])
