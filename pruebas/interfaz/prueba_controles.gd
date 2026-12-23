extends "res://pruebas/caso.gd"
## Teclas del jugador: cambio, conflicto, restauracion y archivo.
## Nunca usa el user://controles.cfg real.

const TEMPORAL: String = "user://controles_prueba.cfg"
const Q: String = "tecla:81"
const E: String = "tecla:69"
const P: String = "tecla:80"
const ESC: String = "tecla:4194305"
const RUEDA: String = "raton:4"


func antes() -> void:
	_borrar()
	Controles.cargar(TEMPORAL)


func despues() -> void:
	Controles.suspender(false)
	_borrar()
	Controles.cargar(TEMPORAL)


func prueba_teclas_iniciales() -> void:
	igual(Controles.texto_movimiento(), "WASD", "movimiento")
	igual(Controles.texto(&"saltar"), "Espacio", "saltar")
	igual(Controles.texto(&"golpear"), "Clic izq.", "golpear")
	igual(Controles.texto(&"robot"), "Q", "robot")
	igual(Controles.texto(&"pausa"), "Esc", "pausa")
	for ajuste: Dictionary in ProjectSettings.get_property_list():
		var nombre: String = ajuste["name"]
		if nombre.begins_with("input/") and not nombre.begins_with("input/ui_") \
				and not nombre.contains("."):
			comprobar(Controles.NOMBRES.has(StringName(nombre.trim_prefix("input/"))),
					"falta el nombre de " + nombre)


func prueba_cambiar_tecla() -> void:
	var avisos: Array[int] = [0]
	var contar: Callable = func() -> void: avisos[0] += 1
	Eventos.controles_cambiados.connect(contar)
	comprobar(Controles.asignar(&"robot", P), "se asigna")
	Eventos.controles_cambiados.disconnect(contar)
	igual(avisos[0], 1, "avisa una vez")
	igual(Controles.texto(&"robot"), "P", "texto")
	comprobar(_pulsa(P, &"robot"), "la tecla nueva actua")
	comprobar(not _pulsa(Q, &"robot"), "la antigua deja de actuar")
	comprobar(Controles.asignar(&"robot", "raton:8"), "se asigna un boton del raton")
	comprobar(_pulsa("raton:8", &"robot"), "el boton actua")


func prueba_conflicto_intercambia() -> void:
	igual(Controles.accion_que_usa(E, &"robot"), &"cargar", "quien usa E")
	comprobar(Controles.puede_intercambiar(&"robot", E), "se puede intercambiar")
	comprobar(Controles.asignar(&"robot", E), "se intercambia")
	igual(Controles.texto(&"robot"), "E", "robot")
	igual(Controles.texto(&"cargar"), "Q", "cargar")
	_comprobar_completo("tras intercambiar")


func prueba_escape_siempre_libera_el_raton() -> void:
	comprobar(not Controles.asignar(&"robot", ESC), "Esc no sirve para otra accion")
	comprobar(not Controles.asignar(&"pausa", Q), "pausa no puede ceder Esc a otra accion")
	comprobar(Controles.asignar(&"pausa", P), "pausa admite otra tecla")
	comprobar(_pulsa(P, &"pausa"), "la nueva actua")
	comprobar(_pulsa(ESC, &"pausa"), "Esc sigue actuando")
	igual(Controles.texto(&"pausa"), "P", "texto")


func prueba_rueda_solo_en_acciones_de_un_toque() -> void:
	comprobar(not Controles.asignar(&"saltar", RUEDA), "saltar no admite la rueda")
	comprobar(Controles.asignar(&"camara", RUEDA), "camara si")
	comprobar(_pulsa(RUEDA, &"camara"), "la rueda actua")
	comprobar(not Controles.asignar(&"camara", "tecla:32"), "saltar no puede recibir la rueda")
	igual(Controles.texto(&"saltar"), "Espacio", "saltar no cambia")


func prueba_restaurar() -> void:
	Controles.asignar(&"robot", E)
	Controles.asignar(&"pausa", P)
	Controles.cambiar_sensibilidad(2.0)
	Controles.restaurar()
	prueba_teclas_iniciales()
	igual(Controles.sensibilidad(), 1.0, "sensibilidad")
	Controles.cargar(TEMPORAL)
	igual(Controles.texto(&"robot"), "Q", "queda guardado")


func prueba_persistencia() -> void:
	# Un ciclo de tres teclas, para que el orden de lectura importe.
	Controles.asignar(&"robot", E)
	Controles.asignar(&"cargar", "tecla:70")
	Controles.asignar(&"golpear", RUEDA)
	Controles.asignar(&"pausa", P)
	Controles.cambiar_sensibilidad(1.45)
	Controles.guardar()
	var antes_de_cargar: PackedStringArray = _textos()
	Controles.cargar("user://no_existe.cfg")
	comprobar(_textos() != antes_de_cargar, "sin archivo vuelve a lo inicial")
	Controles.cargar(TEMPORAL)
	igual(_textos(), antes_de_cargar, "teclas leidas")
	igual(Controles.sensibilidad(), 1.45, "sensibilidad leida")


func prueba_archivo_incompleto() -> void:
	_escribir("robot=tecla:80\n".to_ascii_buffer())
	igual(Controles.texto(&"robot"), "P", "lo presente se usa")
	igual(Controles.texto(&"cargar"), "E", "lo ausente queda como al inicio")
	_comprobar_completo("incompleto")


func prueba_archivo_danado() -> void:
	var basura: PackedByteArray = []
	for i: int in 2048:
		basura.append((i * 73 + 11) % 256)
	var contenidos: Array[PackedByteArray] = [
		PackedByteArray(),
		basura,
		"[controles\nrobot=\ncargar=tecla:\nllamar=tecla:-4\ncamara=raton:99\npausa==\n".to_ascii_buffer(),
		"robot=tecla:4194305\nsaltar=raton:4\nsensibilidad=nan\n".to_ascii_buffer(),
		"robot=tecla:99999999999999999999\nsensibilidad=hola\n".to_ascii_buffer(),
	]
	for i: int in contenidos.size():
		_escribir(contenidos[i])
		prueba_teclas_iniciales()
		igual(Controles.sensibilidad(), 1.0, "sensibilidad con el contenido %d" % i)


func prueba_archivo_con_teclas_repetidas() -> void:
	_escribir("robot=tecla:80\ncargar=tecla:80\nllamar=tecla:80\nadelante=tecla:81\n".to_ascii_buffer())
	_comprobar_completo("repetidas")
	igual(Controles.texto(&"robot"), "P", "gana la primera")


func prueba_suspender() -> void:
	Input.action_press(&"adelante")
	Controles.suspender(true)
	comprobar(not Input.is_action_pressed(&"adelante"), "suelta lo que estaba pulsado")
	comprobar(not _pulsa(Q, &"robot"), "el juego no recibe teclas")
	Controles.asignar(&"robot", P)
	comprobar(not _pulsa(P, &"robot"), "tampoco la recien asignada")
	igual(Controles.texto(&"robot"), "P", "los textos siguen disponibles")
	Controles.suspender(false)
	comprobar(_pulsa(P, &"robot"), "al terminar vuelve a actuar")


func _pulsa(codigo: String, accion: StringName) -> bool:
	var valor: int = codigo.get_slice(":", 1).to_int()
	var evento: InputEvent
	if codigo.begins_with("raton:"):
		var boton: InputEventMouseButton = InputEventMouseButton.new()
		boton.button_index = valor as MouseButton
		boton.device = 32
		boton.pressed = true
		evento = boton
	else:
		var tecla: InputEventKey = InputEventKey.new()
		tecla.physical_keycode = valor as Key
		tecla.device = 16
		tecla.pressed = true
		evento = tecla
	return evento.is_action_pressed(accion)


## Cada accion tiene una tecla y ninguna se repite.
func _comprobar_completo(caso: String) -> void:
	var vistas: PackedStringArray = []
	for tecla: String in _textos():
		comprobar(not tecla.is_empty() and tecla != "?", caso + ": accion sin tecla")
		comprobar(not vistas.has(tecla), "%s: %s repetida" % [caso, tecla])
		vistas.append(tecla)
	for accion: StringName in Controles.NOMBRES:
		comprobar(not InputMap.action_get_events(accion).is_empty(), "%s: %s vacia" % [caso, accion])


func _textos() -> PackedStringArray:
	var textos: PackedStringArray = []
	for accion: StringName in Controles.NOMBRES:
		textos.append(Controles.texto(accion))
	return textos


func _escribir(contenido: PackedByteArray) -> void:
	var archivo: FileAccess = FileAccess.open(TEMPORAL, FileAccess.WRITE)
	archivo.store_buffer(contenido)
	archivo.close()
	Controles.cargar(TEMPORAL)


func _borrar() -> void:
	if FileAccess.file_exists(TEMPORAL):
		DirAccess.remove_absolute(TEMPORAL)
