extends "res://pruebas/caso.gd"
## Pantalla de controles, HUD y lista de partidas, con entrada simulada.

const TEMPORAL: String = "user://controles_prueba_pantallas.cfg"


## Hace de juego: anota las pulsaciones que le llegan sin consumir.
class Juego extends Node:
	var recibidos: int = 0

	func _unhandled_input(evento: InputEvent) -> void:
		if (evento is InputEventKey or evento is InputEventMouseButton) and evento.is_pressed():
			recibidos += 1


var _nodos: Array[Node] = []


func antes() -> void:
	_borrar()
	Controles.cargar(TEMPORAL)


func despues() -> void:
	for nodo: Node in _nodos:
		if is_instance_valid(nodo):
			nodo.free()
	_borrar()
	Controles.cargar(TEMPORAL)


func prueba_cambiar_tecla_en_pantalla() -> void:
	var juego: Juego = Juego.new()
	_agregar(juego)
	var pantalla: Control = _abrir_pantalla()
	_boton(pantalla, "Robot").pressed.emit()
	await _tecla(KEY_P)
	igual(Controles.texto(&"robot"), "P", "tecla nueva")
	igual(_boton(pantalla, "Robot").text, "P", "texto del boton")
	_boton(pantalla, "Golpear").pressed.emit()
	await _raton(MOUSE_BUTTON_RIGHT)
	igual(Controles.texto(&"golpear"), "Clic der.", "boton del raton")
	igual(juego.recibidos, 0, "el juego no recibe lo que se captura")
	comprobar(not Input.is_action_pressed(&"robot"), "la accion no queda pulsada")


func prueba_escape_cancela_y_luego_cierra() -> void:
	var juego: Juego = Juego.new()
	_agregar(juego)
	var pantalla: Control = _abrir_pantalla()
	_boton(pantalla, "Robot").pressed.emit()
	await _tecla(KEY_ESCAPE)
	comprobar(pantalla.visible, "sigue abierta tras cancelar")
	igual(_boton(pantalla, "Robot").text, "Q", "no cambia")
	await _tecla(KEY_ESCAPE)
	comprobar(not pantalla.visible, "el segundo Esc cierra")
	igual(juego.recibidos, 0, "Esc no llega al juego")
	await _tecla(KEY_Q)
	comprobar(juego.recibidos > 0, "al cerrar, el juego vuelve a recibir")


func prueba_conflicto_en_pantalla() -> void:
	var pantalla: Control = _abrir_pantalla()
	var intercambiar: Button = pantalla.get_node("%Intercambiar")
	var mensaje: Label = pantalla.get_node("%Mensaje")
	_boton(pantalla, "Robot").pressed.emit()
	await _tecla(KEY_E)
	igual(Controles.texto(&"robot"), "Q", "no cambia sin confirmar")
	comprobar(mensaje.text.contains(Controles.NOMBRES[&"cargar"]), "dice que accion la usa")
	comprobar(intercambiar.visible, "ofrece intercambiar")
	intercambiar.pressed.emit()
	igual(Controles.texto(&"robot"), "E", "robot")
	igual(Controles.texto(&"cargar"), "Q", "cargar")
	comprobar(not intercambiar.visible, "termina el conflicto")
	_boton(pantalla, "Pausa").pressed.emit()
	await _tecla(KEY_F)
	comprobar(not intercambiar.visible, "pausa no ofrece ceder Esc")
	await _tecla(KEY_P)
	igual(Controles.texto(&"pausa"), "P", "sigue esperando otra tecla")
	pantalla.get_node("%Restaurar").pressed.emit()
	igual(_boton(pantalla, "Pausa").text, "Esc", "restaurar actualiza los botones")


func prueba_quitar_la_pantalla_devuelve_los_controles() -> void:
	var pantalla: Control = _abrir_pantalla()
	comprobar(InputMap.action_get_events(&"robot").is_empty(), "suspendidos")
	pantalla.free()
	comprobar(not InputMap.action_get_events(&"robot").is_empty(), "devueltos")


func prueba_textos_del_hud() -> void:
	var hud: Node = _agregar(load("res://interfaz/hud.tscn").instantiate())
	Controles.asignar(&"llamar", "tecla:75")
	Controles.asignar(&"cargar", "tecla:76")
	Controles.asignar(&"robot", "tecla:80")
	Eventos.robot_cambio.emit(Tipos.EstadoRobot.SIGUIENDO, Red.id_local())
	Eventos.aviso_llamada.emit(2, 1.5)
	igual(hud.get_node("%Interruptor").get_node("%Tecla").text, "K", "interruptor")
	igual(hud.get_node("%Ayuda").get_child(0).text, "P", "ayuda")
	var detalle: String = hud.get_node("%AvisoDetalle").text
	comprobar(detalle.contains("(L)") and detalle.contains("(P)"), "aviso: " + detalle)


func prueba_lista_de_partidas() -> void:
	var lista: Node = _agregar(load("res://interfaz/lista_partidas.gd").new())
	var elegidas: Array = []
	lista.partida_elegida.connect(func(ip: String, puerto: int) -> void: elegidas.append([ip, puerto]))
	lista.poner_texto_vacio("Buscando")
	igual(lista.get_child(0).text, "Buscando", "vacia")
	var partidas: Array[Dictionary] = [
		{"direccion": "192.168.1.5", "puerto": 24567, "jugadores": 1, "maximo": 4, "compatible": true},
		{"direccion": "192.168.1.6", "puerto": 24567, "jugadores": 4, "maximo": 4, "compatible": true},
		{"direccion": "192.168.1.7", "puerto": 24567, "jugadores": 1, "maximo": 4, "compatible": false},
	]
	lista.mostrar(partidas)
	igual(lista.get_child_count(), 3, "filas")
	comprobar(not lista.get_child(0).disabled, "la primera se puede elegir")
	comprobar(lista.get_child(0).text.contains("1/4"), "muestra los jugadores")
	comprobar(lista.get_child(1).disabled and lista.get_child(1).text.contains("Llena"), "llena")
	comprobar(lista.get_child(2).disabled and lista.get_child(2).text.contains("versión"), "version")
	lista.get_child(0).pressed.emit()
	igual(elegidas, [["192.168.1.5", 24567]], "elegida")
	lista.activar(false)
	comprobar(lista.get_child(0).disabled, "desactivada mientras conecta")


func _abrir_pantalla() -> Control:
	var pantalla: Control = _agregar(load("res://interfaz/pantalla_controles.tscn").instantiate())
	pantalla.abrir()
	return pantalla


func _boton(pantalla: Control, nombre: String) -> Button:
	return pantalla.get_node("%Rejilla").find_child(nombre, true, false)


func _agregar(nodo: Node) -> Node:
	_nodos.append(nodo)
	arbol.root.add_child(nodo)
	return nodo


func _tecla(tecla: Key) -> void:
	for pulsada: bool in [true, false]:
		var evento: InputEventKey = InputEventKey.new()
		evento.physical_keycode = tecla
		evento.keycode = tecla
		evento.device = 16
		evento.pressed = pulsada
		Input.parse_input_event(evento)
	await arbol.process_frame
	await arbol.process_frame


func _raton(boton: MouseButton) -> void:
	for pulsado: bool in [true, false]:
		var evento: InputEventMouseButton = InputEventMouseButton.new()
		evento.button_index = boton
		evento.device = 32
		evento.pressed = pulsado
		Input.parse_input_event(evento)
	await arbol.process_frame
	await arbol.process_frame


func _borrar() -> void:
	if FileAccess.file_exists(TEMPORAL):
		DirAccess.remove_absolute(TEMPORAL)
