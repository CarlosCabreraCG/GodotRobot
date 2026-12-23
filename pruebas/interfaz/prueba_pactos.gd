extends "res://pruebas/caso.gd"
## Pactos, escaneo, mecanismos y pistas en la interfaz, con senales simuladas.

const TEMPORAL: String = "user://controles_prueba_pactos.cfg"
const Jugadores := preload("res://interfaz/jugadores.gd")
const MiPacto := preload("res://interfaz/mi_pacto.gd")
const PanelPistas := preload("res://interfaz/panel_pistas.gd")
const RAYO: int = 734512
const TREBOL: int = 99120

var _hud: Node
var _yo: int


func antes() -> void:
	Controles.cargar(TEMPORAL)
	PanelPistas.olvidar()
	_yo = Red.id_local()
	_hud = load("res://interfaz/hud.tscn").instantiate()
	arbol.root.add_child(_hud)


func despues() -> void:
	_hud.free()
	PanelPistas.olvidar()
	Controles.restaurar()
	if FileAccess.file_exists(TEMPORAL):
		DirAccess.remove_absolute(TEMPORAL)


func prueba_propuestas() -> void:
	_empezar(3)
	Eventos.pacto_propuesto.emit(RAYO, _yo, 8.0)
	var textos: String = _textos(_propuestas())
	comprobar(textos.contains("Rayo te propone") and textos.contains("G"), "recibida: " + textos)
	comprobar(not _ayuda().contains("Proponer"), "no ofrece proponer con una pendiente")
	Controles.asignar(&"pactar", "tecla:75")
	comprobar(_textos(_propuestas()).contains("K"), "sigue a la tecla")
	Eventos.pacto_propuesto.emit(_yo, TREBOL, 8.0)
	igual(_propuestas().get_child_count(), 2, "una fila por propuesta")
	comprobar(_textos(_propuestas().get_child(1)).contains("Esperas la respuesta de Trébol"), "enviada")
	Eventos.pacto_propuesta_cerrada.emit(RAYO, _yo)
	igual(_propuestas().get_child_count(), 1, "cerrada")
	comprobar(_ayuda().contains("Proponer"), "vuelve a ofrecerlo")
	Eventos.pacto_propuesto.emit(RAYO, _yo, 0.03)
	await esperar(0.2)
	igual(_propuestas().get_child_count(), 1, "caduca aunque no llegue el cierre")


func prueba_pacto_hecho_y_traicion() -> void:
	_empezar(3)
	Eventos.robot_cambio.emit(Tipos.EstadoRobot.SIGUIENDO, RAYO)
	Eventos.pacto_propuesto.emit(RAYO, _yo, 8.0)
	Eventos.pacto_hecho.emit(RAYO)
	igual(_propuestas().get_child_count(), 0, "sin propuestas")
	comprobar(_anuncio().visible and _titulo().contains("Pacto con Rayo"), "anuncio")
	comprobar(_tabla().contains("tu pacto"), "siempre a la vista: " + _tabla())
	comprobar(_ayuda().contains("Romper"), "tecla para romperlo")
	comprobar(_hud.get_node("%Texto").text.contains("Acompaña a Rayo"), "objetivo de complice")
	comprobar(_sonando("PactoHecho"), "sonido del pacto")
	Eventos.pacto_terminado.emit(RAYO, Tipos.FinPacto.ROTO, RAYO)
	Eventos.pacto_bloqueado.emit(RAYO, 60.0)
	comprobar(_titulo().contains("RAYO TE HA TRAICIONADO"), _titulo())
	comprobar(_sonando("Traicion"), "sonido de traicion")
	comprobar(_hud.get_node("%Texto").text.contains("Quítaselo"), "vuelve a ser rival")
	await arbol.process_frame
	comprobar(_tabla().contains("pacto en 60 s"), "espera: " + _tabla())
	Eventos.pacto_bloqueado.emit(TREBOL, 60.0)
	Eventos.robot_cambio.emit(Tipos.EstadoRobot.ESPERA, Tipos.NADIE)
	comprobar(not _ayuda().contains("pacto"), "sin nadie con quien pactar")
	Eventos.fase_cambio.emit(Tipos.FaseRonda.RESULTADO, 1)
	comprobar(not _anuncio().visible, "no queda sobre el resultado")


func prueba_traicionar_yo() -> void:
	_empezar(3)
	Eventos.pacto_hecho.emit(RAYO)
	Eventos.pacto_terminado.emit(RAYO, Tipos.FinPacto.ROTO, _yo)
	comprobar(_titulo().contains("Has traicionado a Rayo"), _titulo())


func prueba_fin_de_ronda_sin_traicion() -> void:
	_empezar(3)
	Eventos.pacto_hecho.emit(RAYO)
	Eventos.pacto_terminado.emit(RAYO, Tipos.FinPacto.FIN_RONDA, Tipos.NADIE)
	comprobar(not _anuncio().visible and not _sonando("Traicion"), "termina en silencio")
	igual(MiPacto.companero(), Tipos.NADIE, "sin pacto")


func prueba_baja_sin_culpables() -> void:
	_empezar(3)
	Eventos.pacto_hecho.emit(RAYO)
	Eventos.pacto_terminado.emit(RAYO, Tipos.FinPacto.BAJA, Tipos.NADIE)
	comprobar(_titulo().contains("sin pacto") and not _sonando("Traicion"), _titulo())
	comprobar(not _tabla().contains("tu pacto"), "deja de mostrarse")


func prueba_terceros_y_dos_jugadores_no_ven_nada() -> void:
	_empezar(3)
	Eventos.escape_iniciado.emit(RAYO, 2, 5.0)
	var antes_de_cambiar: String = _textos(_hud.get_node("%AlarmaEscape"))
	Eventos.escape_iniciado.emit(RAYO, 2, 2.0)
	igual(_textos(_hud.get_node("%AlarmaEscape")), antes_de_cambiar, "el tercero no ve el motivo")
	igual(_propuestas().get_child_count(), 0, "sin propuestas")
	comprobar(not _tabla().contains("pacto"), "sin pactos ajenos")
	_empezar(2)
	comprobar(not _ayuda().contains("pacto"), "con dos no se ofrece")


func prueba_escape_con_otro_ritmo() -> void:
	_empezar(3)
	var barra: ProgressBar = _hud.get_node("%AlarmaEscape/Fila/Columna/Barra")
	Eventos.escape_iniciado.emit(RAYO, 2, 5.0)
	await esperar(0.3)
	var antes_del_cambio: float = barra.value
	Eventos.escape_iniciado.emit(RAYO, 2, 2.0)
	await arbol.process_frame
	comprobar(absf(barra.value - antes_del_cambio) < 0.05, "sin salto: %.2f y %.2f" % [antes_del_cambio, barra.value])
	await esperar(0.4)
	comprobar(antes_del_cambio - barra.value > 0.12, "va mas rapida")
	Eventos.escape_cancelado.emit()
	Eventos.escape_iniciado.emit(RAYO, 2, 5.0)
	await arbol.process_frame
	comprobar(barra.value > 0.95, "tras cancelarse empieza entera")


func prueba_traicion_durante_el_escape() -> void:
	_empezar(3)
	Eventos.pacto_hecho.emit(RAYO)
	Eventos.escape_iniciado.emit(RAYO, 2, 3.0)
	comprobar(_textos(_hud.get_node("%AlarmaEscape")).contains("Acompáñalo"), "complice")
	Eventos.pacto_terminado.emit(RAYO, Tipos.FinPacto.ROTO, RAYO)
	comprobar(_textos(_hud.get_node("%AlarmaEscape")).contains("Quítale el robot"), "rival otra vez")


func prueba_resultado_con_complice() -> void:
	_empezar(3)
	var resultado: Node = _hud.get_node("%PantallaResultado")
	var totales: Dictionary = {_yo: 0, RAYO: 3, TREBOL: 2}
	Eventos.ronda_terminada.emit(Tipos.FinRonda.ESCAPE, RAYO, {_yo: 0, RAYO: 3, TREBOL: 2}, totales)
	igual(resultado.get_node("%Titulo").text, "¡Rayo y Trébol escapan juntos!", "visto desde fuera")
	var tabla: String = _textos(resultado.get_node("%Tabla"))
	comprobar(tabla.contains("con el robot  +3") and tabla.contains("cómplice  +2"), tabla)
	Eventos.ronda_terminada.emit(Tipos.FinRonda.ESCAPE, RAYO, {_yo: 2, RAYO: 3}, totales)
	igual(resultado.get_node("%Titulo").text, "¡Has escapado con Rayo!", "complice")
	Eventos.ronda_terminada.emit(Tipos.FinRonda.ESCAPE, RAYO, {_yo: 0, RAYO: 4}, totales)
	igual(resultado.get_node("%Titulo").text, "¡Rayo escapa con el robot!", "solo")


func prueba_escaneo() -> void:
	_empezar(2)
	var medidor: Node = _hud.get_node("%Escaneo")
	igual(medidor.get_node("%Tecla").text, "C", "tecla")
	Eventos.recarga_iniciada.emit(Tipos.Accion.ESCANEAR, 25.0)
	igual(medidor.get_node("%Estado").text, "Recargando", "medidor")
	Eventos.escaneo_iniciado.emit(RAYO, 4.0)
	comprobar(_hud.get_node("%Mensaje").text.contains("Rayo ha escaneado"), "aviso a los demas")
	Eventos.fase_cambio.emit(Tipos.FaseRonda.INFILTRACION, 1)
	comprobar(medidor.bloqueado, "bloqueado sin robot que buscar")


func prueba_mecanismos() -> void:
	_empezar(2)
	var panel: Control = _hud.get_node("%PanelMecanismo")
	for caso: Array in [[&"puerta", "Cerrar puerta"], [&"cinta", "Invertir cinta"], [&"vapor", "Soltar vapor"]]:
		Eventos.mecanismo_cercano.emit(3, caso[0], true)
		await arbol.process_frame
		comprobar(panel.visible and _textos(panel) == "R " + caso[1], _textos(panel))
	Eventos.mecanismo_cercano.emit(3, &"vapor", false)
	comprobar(_textos(panel).contains("Vapor: recargando") and not panel.get_node("Fila/Tecla").visible, "en recarga")
	Eventos.mecanismo_cercano.emit(-1, &"", false)
	await arbol.process_frame
	comprobar(not panel.visible, "lejos")


func prueba_pistas_desaparecen_al_usarlas() -> void:
	var pistas: Control = _hud.get_node("%PanelPistas")
	comprobar(pistas.visible, "en la sala")
	Eventos.movimiento_usado.emit(&"deslizar")
	comprobar(not _textos(pistas).contains("Deslízate"), "deslizarse")
	Eventos.movimiento_usado.emit(&"carrerilla")
	comprobar(not _textos(pistas).contains("Corre y salta"), "carrerilla")
	Eventos.recarga_iniciada.emit(Tipos.Accion.ESCANEAR, 25.0)
	Eventos.movimiento_usado.emit(&"trepar")
	comprobar(pistas.visible, "queda una")
	Eventos.fase_cambio.emit(Tipos.FaseRonda.PREPARACION, 1)
	comprobar(not pistas.visible, "no en la ronda")
	Eventos.fase_cambio.emit(Tipos.FaseRonda.SALA, 0)
	Eventos.movimiento_usado.emit(&"pared")
	comprobar(not pistas.visible, "todas aprendidas")


func prueba_ctrl() -> void:
	igual(Controles.texto(&"deslizar"), "Ctrl", "se lee bien")
	await _pulsar(KEY_CTRL, true)
	comprobar(Input.is_action_pressed(&"deslizar"), "se mantiene")
	for tecla: Key in [KEY_W, KEY_SPACE, KEY_Q, KEY_G] as Array[Key]:
		await _pulsar(tecla, true, true)
	for accion: StringName in [&"adelante", &"saltar", &"robot", &"pactar", &"deslizar"]:
		comprobar(Input.is_action_pressed(accion), "%s con Ctrl" % accion)
	for tecla: Key in [KEY_W, KEY_SPACE, KEY_Q, KEY_G] as Array[Key]:
		await _pulsar(tecla, false, true)
	var clic: InputEventMouseButton = InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.ctrl_pressed = true
	clic.pressed = true
	comprobar(clic.is_action_pressed(&"golpear"), "golpear con Ctrl")
	comprobar(Input.is_action_pressed(&"deslizar"), "soltar otras no la suelta")
	await _pulsar(KEY_CTRL, false)
	comprobar(not Input.is_action_pressed(&"deslizar"), "se suelta")
	# Asignarla a otra accion en la pantalla de controles.
	var pantalla: Control = _hud.get_node("%PantallaControles")
	pantalla.abrir()
	pantalla.get_node("%Rejilla").find_child("Golpear", true, false).pressed.emit()
	await _pulsar(KEY_CTRL, true)
	await _pulsar(KEY_CTRL, false)
	pantalla.get_node("%Intercambiar").pressed.emit()
	igual(Controles.texto(&"golpear"), "Ctrl", "asignada")
	igual(Controles.texto(&"deslizar"), "Clic izq.", "intercambiada")
	comprobar(Controles.asignar(&"golpear", "tecla:%d" % KEY_SHIFT), "Mayus tambien sirve")
	igual(Controles.texto(&"golpear"), "Mayús", "y se lee bien")


func prueba_todas_las_acciones_en_pantalla() -> void:
	var pantalla: Control = _hud.get_node("%PantallaControles")
	pantalla.abrir()
	for accion: StringName in Controles.NOMBRES:
		comprobar(pantalla.get_node("%Rejilla").find_child(String(accion).capitalize(), true, false) != null,
				"falta %s" % accion)
	await arbol.process_frame
	var panel: Control = pantalla.get_node("Centro/Panel")
	comprobar(panel.size.x <= 1152.0 and panel.size.y <= 648.0, "cabe a 1280x720: %s" % panel.size)


func _empezar(cuantos: int) -> void:
	var lista: Array[Dictionary] = []
	for i: int in cuantos:
		lista.append({"id": [_yo, RAYO, TREBOL][i], "indice": i, "es_anfitrion": i == 0})
	Eventos.jugadores_cambio.emit(lista)
	Eventos.fase_cambio.emit(Tipos.FaseRonda.PERSECUCION, 1)


func _propuestas() -> Control:
	return _hud.get_node("%Pacto/Propuestas")


func _anuncio() -> Control:
	return _hud.get_node("%Pacto/Anuncio")


func _titulo() -> String:
	return _hud.get_node("%Pacto/Anuncio/Placa/Textos/Titulo").text


func _tabla() -> String:
	return _textos(_hud.get_node("%PanelRonda").get_node("%Tabla"))


func _ayuda() -> String:
	return _textos(_hud.get_node("%Ayuda"))


func _sonando(nombre: String) -> bool:
	return (_hud.get_node("Sonidos/" + nombre) as AudioStreamPlayer).playing


func _textos(nodo: Node) -> String:
	var textos: PackedStringArray = []
	for hijo: Node in nodo.find_children("*", "Label", true, false):
		textos.append((hijo as Label).text)
	return " ".join(textos)


func _pulsar(tecla: Key, pulsada: bool, con_ctrl: bool = false) -> void:
	var evento: InputEventKey = InputEventKey.new()
	evento.physical_keycode = tecla
	evento.keycode = tecla
	evento.ctrl_pressed = con_ctrl or (tecla == KEY_CTRL and pulsada)
	evento.pressed = pulsada
	Input.parse_input_event(evento)
	await arbol.process_frame
	await arbol.process_frame
