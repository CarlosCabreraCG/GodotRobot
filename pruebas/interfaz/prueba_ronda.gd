extends "res://pruebas/caso.gd"
## Interfaz y sonidos de la ronda, con senales simuladas.

const TEMPORAL: String = "user://controles_prueba_ronda.cfg"
const P := preload("res://interfaz/paleta.gd")
const Jugadores := preload("res://interfaz/jugadores.gd")
const PantallaResultado := preload("res://interfaz/pantalla_resultado.gd")
const VisualJugador := preload("res://jugador/visual_jugador.gd")
const RIVAL: int = 734512


## Hace de Partida: anota lo que le piden.
class PartidaFalsa extends Node:
	var peticiones: Array[String] = []

	func _ready() -> void:
		add_to_group(&"partida")

	func empezar_partida() -> bool:
		peticiones.append("empezar")
		return true

	func volver_a_sala() -> void:
		peticiones.append("volver")


var _hud: Node
var _partida: PartidaFalsa


func antes() -> void:
	Controles.cargar(TEMPORAL)
	_partida = PartidaFalsa.new()
	arbol.root.add_child(_partida)
	_hud = load("res://interfaz/hud.tscn").instantiate()
	arbol.root.add_child(_hud)


func despues() -> void:
	_hud.free()
	_partida.free()
	Controles.restaurar()
	if FileAccess.file_exists(TEMPORAL):
		DirAccess.remove_absolute(TEMPORAL)


func prueba_nombres_y_colores() -> void:
	_jugadores(true)
	igual(Jugadores.nombre(Red.id_local()), "Tú", "local")
	igual(Jugadores.nombre(RIVAL), "Rayo", "rival")
	igual(Jugadores.nombre(Tipos.NADIE), "Nadie", "nadie")
	igual(P.JUGADORES, VisualJugador.COLORES, "mismos colores que los ladrones")
	Eventos.aviso_llamada.emit(RIVAL, 1.5)
	comprobar(_hud.get_node("%AvisoTitulo").text.contains("Rayo"), "aviso de llamada")
	Eventos.robot_cambio.emit(Tipos.EstadoRobot.SIGUIENDO, RIVAL)
	comprobar(_hud.get_node("%Poseedor").text.contains("Rayo"), "poseedor")


func prueba_empezar_solo_el_anfitrion_y_con_jugadores() -> void:
	var boton: Button = _de_ronda("%Boton")
	_jugadores(true, false)
	comprobar(boton.disabled, "desactivado con uno solo")
	comprobar(_de_ronda("%Espera").text.contains("Falta 1"), "motivo: " + _de_ronda("%Espera").text)
	await _intro()
	igual(_partida.peticiones, [], "Intro no pide nada si faltan jugadores")
	_jugadores(true)
	comprobar(not boton.disabled, "activado con dos")
	await _intro()
	boton.pressed.emit()
	igual(_partida.peticiones, ["empezar", "empezar"], "Intro y boton")
	_jugadores(false)
	comprobar(not _de_ronda("%Empezar").visible, "los demas no ven el boton")
	comprobar(_de_ronda("%Espera").text.contains("anfitrión"), "los demas esperan")
	await _intro()
	igual(_partida.peticiones.size(), 2, "Intro de otro no pide nada")


func prueba_intro_no_empieza_con_los_controles_abiertos() -> void:
	_jugadores(true)
	_hud.get_node("%PantallaControles").abrir()
	await _intro()
	igual(_partida.peticiones, [], "sin peticiones")
	comprobar(not Controles.asignar(&"usar", Controles.CONFIRMAR), "Intro esta reservada")


func prueba_objetivos() -> void:
	_jugadores(true)
	var yo: int = Red.id_local()
	comprobar(not _objetivo().visible, "en la sala no hay objetivo")
	Eventos.salidas_cambio.emit(_salidas())
	Eventos.fase_cambio.emit(Tipos.FaseRonda.INFILTRACION, 1)
	comprobar(_objetivo().visible, "visible al empezar")
	_frase("uno en cada palanca")
	_palancas(yo, Tipos.NADIE)
	_frase("No la sueltes")
	_palancas(RIVAL, Tipos.NADIE)
	_frase("Rayo espera")
	_palancas(RIVAL, yo)
	_frase("Aguantad")
	Eventos.robot_cambio.emit(Tipos.EstadoRobot.ESPERA, Tipos.NADIE)
	Eventos.fase_cambio.emit(Tipos.FaseRonda.PERSECUCION, 1)
	_frase("libre")
	Eventos.robot_cambio.emit(Tipos.EstadoRobot.SIGUIENDO, RIVAL)
	_frase("Quítaselo a Rayo")
	Eventos.robot_cambio.emit(Tipos.EstadoRobot.CARGADO, yo)
	_frase("la 2 o la 5")
	Eventos.fase_cambio.emit(Tipos.FaseRonda.EMERGENCIA, 1)
	_frase("cualquier salida")
	comprobar(_hud.get_node("%PanelEmergencia").visible, "aviso de emergencia")


func prueba_reloj() -> void:
	Eventos.fase_cambio.emit(Tipos.FaseRonda.PERSECUCION, 2)
	Eventos.tiempo_cambio.emit(int(Valores.TIEMPO_EMERGENCIA) - 65)
	igual(_de_ronda("%Reloj").text, "1:05", "hasta la emergencia")
	comprobar(_de_ronda("%Titulo").text.contains("2"), "ronda")
	Eventos.fase_cambio.emit(Tipos.FaseRonda.EMERGENCIA, 2)
	Eventos.tiempo_cambio.emit(int(Valores.TIEMPO_FINAL_FORZADO) + 3)
	igual(_de_ronda("%Reloj").text, "0:00", "nunca negativo")


func prueba_situar_salidas() -> void:
	_jugadores(true)
	var marcas: Control = _hud.get_node("%Marcas")
	var delante: Dictionary = _situar(marcas, Vector3(0, 0, -20))
	comprobar(not delante["fuera"], "delante se ve")
	var camara: Camera3D = Camera3D.new()
	marcas.add_child(camara)
	var real: Vector2 = camara.unproject_position(Vector3(0, marcas.ALTURA_MARCA, -20))
	comprobar(delante["centro"].distance_to(real) < 1.0, "donde la ve la camara: %s y %s" % [delante["centro"], real])
	comprobar(is_equal_approx(delante["distancia"], 20.0), "distancia")
	for caso: Array in [[Vector3(30, 0, -1), 1.0], [Vector3(-30, 0, 1), -1.0], [Vector3(5, 0, 30), 1.0]]:
		var marca: Dictionary = _situar(marcas, caso[0])
		comprobar(marca["fuera"], "fuera de la vista: %s" % caso[0])
		igual(signf(marca["rumbo"].x), caso[1], "lado: %s" % caso[0])
		comprobar(Rect2(Vector2.ZERO, marcas.size).has_point(marca["centro"]), "dentro de la pantalla")
	comprobar(_situar(marcas, Vector3(0, 0, 30))["rumbo"].y > 0.0, "a la espalda, abajo")
	var ancho: float = marcas.size.x
	marcas.obstaculos = [Rect2(ancho * 0.3, 0, ancho * 0.4, 100)] as Array[Rect2]
	var apartada: Vector2 = marcas.esquivar(Vector2(ancho * 0.4, 80), marcas.Peso.PROPIA, false)
	comprobar(apartada.y > 124.0, "baja hasta verse")
	comprobar(is_equal_approx(apartada.x, ancho * 0.4), "sigue alineada con su salida")
	Eventos.robot_cambio.emit(Tipos.EstadoRobot.SIGUIENDO, RIVAL)
	var salidas: Array[Dictionary] = _salidas()
	igual(marcas.peso(salidas[0]), marcas.Peso.PROPIA, "la mia destaca")
	igual(marcas.peso(salidas[2]), marcas.Peso.OBJETIVO, "la de quien lo lleva")
	Eventos.robot_cambio.emit(Tipos.EstadoRobot.ESPERA, Tipos.NADIE)
	igual(marcas.peso(salidas[2]), marcas.Peso.DISCRETA, "la de un rival cualquiera")


func prueba_escape_y_alarma() -> void:
	_jugadores(true)
	var panel: Control = _hud.get_node("%AlarmaEscape")
	var alarma: AudioStreamPlayer = _hud.get_node("Sonidos/AlarmaEscape")
	Eventos.fase_cambio.emit(Tipos.FaseRonda.PERSECUCION, 1)
	Eventos.robot_cambio.emit(Tipos.EstadoRobot.SIGUIENDO, RIVAL)
	Eventos.escape_iniciado.emit(RIVAL, 3, 5.0)
	await arbol.process_frame
	comprobar(panel.visible and alarma.playing, "alarma en marcha")
	comprobar(panel.get_node("Fila/Columna/Titulo").text.contains("RAYO"), "quien escapa")
	comprobar(panel.get_node("Fila/Columna/Detalle").text.contains("3"), "por donde")
	comprobar(not _objetivo().visible, "la alarma sustituye al objetivo")
	Eventos.fase_cambio.emit(Tipos.FaseRonda.EMERGENCIA, 1)
	comprobar(panel.visible and alarma.playing, "la emergencia no la corta")
	Eventos.escape_cancelado.emit()
	await arbol.process_frame
	comprobar(not panel.visible and not alarma.playing, "cancelada")
	comprobar(_objetivo().visible or _hud.get_node("%PanelEmergencia").visible, "vuelve el resto")


func prueba_resultado() -> void:
	_jugadores(true)
	var yo: int = Red.id_local()
	Eventos.fase_cambio.emit(Tipos.FaseRonda.RESULTADO, 1)
	Eventos.ronda_terminada.emit(Tipos.FinRonda.ESCAPE, RIVAL, {RIVAL: 4}, {yo: 1, RIVAL: 4})
	comprobar(_resultado().visible, "visible")
	comprobar(_resultado().get_node("%Titulo").text.contains("Rayo"), "quien")
	comprobar(_textos(_resultado().get_node("%Tabla").get_child(0)).contains("+4"), "lo ganado, primero")
	await _intro()
	igual(_partida.peticiones, [], "Intro no hace nada entre rondas")
	Eventos.ronda_terminada.emit(Tipos.FinRonda.FORZADO_SIN_POSEEDOR, Tipos.NADIE, {}, {yo: 1, RIVAL: 4})
	comprobar(_resultado().get_node("%Titulo").text.contains("nadie"), "sin poseedor")
	Eventos.fase_cambio.emit(Tipos.FaseRonda.PREPARACION, 2)
	comprobar(not _resultado().visible, "se quita en la siguiente ronda")


func prueba_final_con_empate() -> void:
	igual(PantallaResultado.calcular_puestos([7, 8, 9, 10] as Array[int], {7: 5, 8: 5, 9: 3, 10: 0}),
			[1, 1, 3, 4] as Array[int], "puestos compartidos")
	_jugadores(true)
	Eventos.fase_cambio.emit(Tipos.FaseRonda.FINAL, 3)
	Eventos.partida_acabada.emit([Red.id_local(), RIVAL] as Array[int], {Red.id_local(): 5, RIVAL: 5})
	igual(_resultado().get_node("%Titulo").text, "¡Empate!", "empate")
	igual(_resultado().get_node("%Ganadores").get_child_count(), 2, "dos ganadores")
	comprobar(_resultado().get_node("%Volver").visible, "el anfitrion puede volver")
	await _intro()
	igual(_partida.peticiones, ["volver"], "Intro vuelve a la sala")
	_jugadores(false)
	comprobar(not _resultado().get_node("%Volver").visible, "los demas no")
	comprobar(_resultado().get_node("%Pie").visible, "los demas esperan")
	Eventos.fase_cambio.emit(Tipos.FaseRonda.SALA, 0)
	comprobar(not _resultado().visible, "en la sala se quita")


func prueba_nada_bloquea_el_raton() -> void:
	_jugadores(true)
	Eventos.fase_cambio.emit(Tipos.FaseRonda.FINAL, 3)
	Eventos.partida_acabada.emit([RIVAL, Red.id_local()] as Array[int], {Red.id_local(): 0, RIVAL: 5})
	for nodo: Node in _hud.find_children("*", "Control", true, false):
		if nodo is BaseButton or _hud.get_node("%PantallaControles").is_ancestor_of(nodo) \
				or nodo == _hud.get_node("%PantallaControles"):
			continue
		igual((nodo as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, str(nodo.get_path()))


func prueba_partida_en_curso() -> void:
	var lista: Node = load("res://interfaz/lista_partidas.gd").new()
	arbol.root.add_child(lista)
	var partida: Dictionary = {"direccion": "192.168.1.5", "puerto": 24567, "jugadores": 2,
			"maximo": 4, "compatible": true, "en_curso": true}
	lista.mostrar([partida] as Array[Dictionary])
	comprobar(lista.get_child(0).disabled, "desactivada")
	comprobar(lista.get_child(0).text.contains("Ya ha empezado"), "motivo")
	lista.free()


func _jugadores(soy_anfitrion: bool, con_rival: bool = true) -> void:
	var lista: Array[Dictionary] = [
		{"id": Red.id_local(), "indice": 0, "es_anfitrion": soy_anfitrion}]
	if con_rival:
		lista.append({"id": RIVAL, "indice": 1, "es_anfitrion": not soy_anfitrion})
	Eventos.jugadores_cambio.emit(lista)


func _salidas() -> Array[Dictionary]:
	return [
		{"numero": 2, "dueno_id": Red.id_local(), "para_todos": false, "posicion": Vector3(20, 0, 0)},
		{"numero": 5, "dueno_id": Red.id_local(), "para_todos": false, "posicion": Vector3(-20, 0, 0)},
		{"numero": 3, "dueno_id": RIVAL, "para_todos": false, "posicion": Vector3(0, 0, -30)}]


func _situar(marcas: Control, posicion: Vector3) -> Dictionary:
	return marcas.situar(Transform3D.IDENTITY, 75.0,
			{"numero": 2, "dueno_id": 9, "para_todos": false, "posicion": posicion})


func _palancas(a: int, b: int) -> void:
	Eventos.palancas_cambio.emit([a, b] as Array[int])


func _objetivo() -> Control:
	return _hud.get_node("%PanelObjetivo")


func _resultado() -> Control:
	return _hud.get_node("%PantallaResultado")


func _de_ronda(ruta: String) -> Control:
	return _hud.get_node("%PanelRonda").get_node(ruta)


func _frase(parte: String) -> void:
	var texto: String = _hud.get_node("%Texto").text
	comprobar(texto.contains(parte), "'%s' no contiene '%s'" % [texto, parte])


func _textos(nodo: Node) -> String:
	var textos: PackedStringArray = []
	for hijo: Node in nodo.get_children():
		if hijo is Label:
			textos.append(hijo.text)
	return " ".join(textos)


func _intro() -> void:
	for pulsada: bool in [true, false]:
		var evento: InputEventKey = InputEventKey.new()
		evento.physical_keycode = KEY_ENTER
		evento.keycode = KEY_ENTER
		evento.pressed = pulsada
		Input.parse_input_event(evento)
	await arbol.process_frame
	await arbol.process_frame
