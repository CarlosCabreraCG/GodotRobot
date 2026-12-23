class_name Controles
extends RefCounted
## Unica fuente de nombres de acciones y teclas. Las iniciales estan en project.godot;
## las del jugador se guardan en RUTA, una por linea: "accion=tecla:81" o "accion=raton:1".

const RUTA: String = "user://controles.cfg"
const SENSIBILIDAD_MINIMA: float = 0.2
const SENSIBILIDAD_MAXIMA: float = 3.0

## Las que se mantienen pulsadas van primero: la rueda no sirve para ellas.
const NOMBRES: Dictionary[StringName, String] = {
	&"adelante": "Avanzar",
	&"atras": "Retroceder",
	&"izquierda": "Izquierda",
	&"derecha": "Derecha",
	&"saltar": "Saltar",
	&"usar": "Usar o accionar",
	&"deslizar": "Deslizarse",
	&"golpear": "Golpear",
	&"robot": "Reclamar o apagar",
	&"cargar": "Cargar o soltar",
	&"llamar": "Llamar al robot",
	&"escanear": "Escanear",
	&"pactar": "Pactar o romper",
	&"camara": "Cambiar cámara",
	&"pausa": "Liberar el ratón",
}

const _MANTENIDAS: Array[StringName] = [&"adelante", &"atras", &"izquierda", &"derecha", &"saltar", &"usar", &"deslizar"]
const _MOVIMIENTO: Array[StringName] = [&"adelante", &"izquierda", &"atras", &"derecha"]
## Libera siempre el raton, aunque "pausa" tenga otra tecla. Ninguna otra accion puede usarla.
const _ESCAPE: String = "tecla:%d" % KEY_ESCAPE
## Empezar partida y volver a la sala. Reservada, para que no choque con otra accion.
const CONFIRMAR: String = "tecla:%d" % KEY_ENTER
const _RESERVADAS: Array[int] = [KEY_META, KEY_ENTER, KEY_KP_ENTER]
const _CLAVE_SENSIBILIDAD: String = "sensibilidad"

const _BOTONES_RATON: Dictionary[int, String] = {
	MOUSE_BUTTON_LEFT: "Clic izq.",
	MOUSE_BUTTON_RIGHT: "Clic der.",
	MOUSE_BUTTON_MIDDLE: "Clic central",
	MOUSE_BUTTON_WHEEL_UP: "Rueda arriba",
	MOUSE_BUTTON_WHEEL_DOWN: "Rueda abajo",
	MOUSE_BUTTON_WHEEL_LEFT: "Rueda izq.",
	MOUSE_BUTTON_WHEEL_RIGHT: "Rueda der.",
	MOUSE_BUTTON_XBUTTON1: "Ratón 4",
	MOUSE_BUTTON_XBUTTON2: "Ratón 5",
}
const _RUEDA: Array[int] = [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
		MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]
const _TECLAS_ESPECIALES: Dictionary[int, String] = {
	KEY_SPACE: "Espacio",
	KEY_ESCAPE: "Esc",
	KEY_SHIFT: "Mayús",
	KEY_CTRL: "Ctrl",
	KEY_ALT: "Alt",
	KEY_ENTER: "Intro",
	KEY_KP_ENTER: "Núm Intro",
	KEY_BACKSPACE: "Retroceso",
	KEY_CAPSLOCK: "Bloq Mayús",
	KEY_UP: "Arriba",
	KEY_DOWN: "Abajo",
	KEY_LEFT: "Izquierda",
	KEY_RIGHT: "Derecha",
	KEY_DELETE: "Supr",
	KEY_INSERT: "Insert",
	KEY_HOME: "Inicio",
	KEY_END: "Fin",
	KEY_PAGEUP: "Re Pág",
	KEY_PAGEDOWN: "Av Pág",
	KEY_KP_ADD: "Núm +",
	KEY_KP_SUBTRACT: "Núm -",
	KEY_KP_MULTIPLY: "Núm *",
	KEY_KP_DIVIDE: "Núm /",
	KEY_KP_PERIOD: "Núm .",
}

## Codigo ("tecla:81") de cada accion. Vacio hasta la primera carga.
static var _codigos: Dictionary[StringName, String] = {}
static var _sensibilidad: float = 1.0
static var _ruta: String = RUTA
static var _cargado: bool = false
static var _suspendido: bool = false


# --- Consulta ---

## Tecla actual de la accion, como la ve el jugador en su teclado.
static func texto(accion: StringName) -> String:
	_asegurar_codigos()
	return texto_codigo(_codigos.get(accion, ""))


## Las cuatro teclas de moverse: "WASD", o separadas si alguna es larga.
static func texto_movimiento() -> String:
	var teclas: PackedStringArray = []
	var son_letras: bool = true
	for accion: StringName in _MOVIMIENTO:
		teclas.append(texto(accion))
		son_letras = son_letras and teclas[-1].length() == 1
	return ("" if son_letras else " ").join(teclas)


static func texto_codigo(codigo: String) -> String:
	var valor: int = codigo.get_slice(":", 1).to_int()
	if codigo.begins_with("raton:"):
		return _traducir(_BOTONES_RATON.get(valor, codigo))
	if not codigo.begins_with("tecla:"):
		return "?"
	var tecla: int = valor
	# Sin pantalla no hay teclado que consultar.
	if not _TECLAS_ESPECIALES.has(valor) and DisplayServer.get_name() != "headless":
		var etiqueta: int = DisplayServer.keyboard_get_label_from_physical(valor as Key)
		tecla = etiqueta if etiqueta != KEY_NONE else valor
	if _TECLAS_ESPECIALES.has(tecla):
		return _traducir(_TECLAS_ESPECIALES[tecla])
	if tecla >= KEY_KP_0 and tecla <= KEY_KP_9:
		return _traducir("Núm %d") % (tecla - KEY_KP_0)
	if tecla > KEY_SPACE and tecla < KEY_SPECIAL:
		return String.chr(tecla).to_upper()
	return OS.get_keycode_string(tecla as Key)


static func es_confirmar(evento: InputEvent) -> bool:
	var tecla: InputEventKey = evento as InputEventKey
	return (tecla != null and tecla.pressed and not tecla.echo
			and tecla.physical_keycode in [KEY_ENTER, KEY_KP_ENTER])


## Multiplicador de la velocidad de giro con el raton.
static func sensibilidad() -> float:
	return _sensibilidad


# --- Cambio de teclas ---

## Codigo del evento, o "" si no sirve como control.
static func codigo_de(evento: InputEvent) -> String:
	var codigo: String = ""
	if evento is InputEventKey:
		codigo = "tecla:%d" % (evento as InputEventKey).physical_keycode
	elif evento is InputEventMouseButton:
		codigo = "raton:%d" % (evento as InputEventMouseButton).button_index
	return codigo if _es_valido(codigo) else ""


## Otra accion que ya usa el codigo, o "" si esta libre.
static func accion_que_usa(codigo: String, excepto: StringName) -> StringName:
	_asegurar_codigos()
	for accion: StringName in _codigos:
		if accion != excepto and _codigos[accion] == codigo:
			return accion
	return &""


static func admite(accion: StringName, codigo: String) -> bool:
	if not NOMBRES.has(accion) or not _es_valido(codigo):
		return false
	if codigo == _ESCAPE:
		return accion == &"pausa"
	return not (accion in _MANTENIDAS and es_rueda(codigo))


static func es_rueda(codigo: String) -> bool:
	return codigo.begins_with("raton:") and codigo.get_slice(":", 1).to_int() in _RUEDA


## True si, al quedarse "accion" con el codigo, la otra puede recibir su tecla actual.
static func puede_intercambiar(accion: StringName, codigo: String) -> bool:
	var otra: StringName = accion_que_usa(codigo, accion)
	return otra != &"" and admite(accion, codigo) and admite(otra, _codigos[accion])


## Cambia la tecla, la guarda y avisa. Si la usaba otra accion, las intercambia.
## Devuelve false sin cambiar nada si no es posible.
static func asignar(accion: StringName, codigo: String) -> bool:
	if not _poner(accion, codigo):
		return false
	_publicar()
	guardar()
	return true


static func restaurar() -> void:
	_poner_iniciales()
	_sensibilidad = 1.0
	_publicar()
	guardar()


static func cambiar_sensibilidad(valor: float) -> void:
	_sensibilidad = clampf(valor, SENSIBILIDAD_MINIMA, SENSIBILIDAD_MAXIMA)


## Quita las acciones de la entrada mientras se editan, para que el juego no reaccione.
static func suspender(activo: bool) -> void:
	if _suspendido == activo:
		return
	_suspendido = activo
	_asegurar_codigos()
	_aplicar()


# --- Archivo ---

## Carga las teclas del jugador la primera vez que se llama.
static func aplicar_guardados() -> void:
	if not _cargado:
		cargar(_ruta)


## Lee un archivo y lo usa desde entonces. Lo que falte o no se entienda queda como al inicio.
static func cargar(ruta: String) -> void:
	_ruta = ruta
	_cargado = true
	_poner_iniciales()
	_sensibilidad = 1.0
	var leidos: Dictionary[StringName, String] = _leer(ruta)
	var puestos: Array[StringName] = []
	# En el orden de NOMBRES: las mas restringidas eligen primero.
	for accion: StringName in NOMBRES:
		if not leidos.has(accion):
			continue
		if accion_que_usa(leidos[accion], accion) in puestos:
			continue
		if _poner(accion, leidos[accion]):
			puestos.append(accion)
	_publicar()


static func guardar() -> Error:
	var archivo: FileAccess = FileAccess.open(_ruta, FileAccess.WRITE)
	if archivo == null:
		push_warning("No se pudieron guardar los controles: %s"
				% error_string(FileAccess.get_open_error()))
		return FileAccess.get_open_error()
	for accion: StringName in _codigos:
		archivo.store_line("%s=%s" % [accion, _codigos[accion]])
	archivo.store_line("%s=%.2f" % [_CLAVE_SENSIBILIDAD, _sensibilidad])
	return archivo.get_error()


static func _leer(ruta: String) -> Dictionary[StringName, String]:
	var leidos: Dictionary[StringName, String] = {}
	if not FileAccess.file_exists(ruta):
		return leidos
	# Solo contiene ASCII: asi un archivo con basura no provoca errores.
	var contenido: String = FileAccess.get_file_as_bytes(ruta).get_string_from_ascii()
	for linea: String in contenido.split("\n"):
		var clave: String = linea.get_slice("=", 0).strip_edges()
		var valor: String = linea.get_slice("=", 1).strip_edges()
		if clave == _CLAVE_SENSIBILIDAD and valor.is_valid_float() and is_finite(valor.to_float()):
			cambiar_sensibilidad(valor.to_float())
		elif NOMBRES.has(clave):
			leidos[StringName(clave)] = valor
	return leidos


# --- Interior ---

static func _asegurar_codigos() -> void:
	if _codigos.is_empty():
		_poner_iniciales()


static func _poner_iniciales() -> void:
	_codigos.clear()
	for accion: StringName in NOMBRES:
		var ajuste: Dictionary = ProjectSettings.get_setting("input/" + accion)
		_codigos[accion] = codigo_de(ajuste["events"][0])


static func _poner(accion: StringName, codigo: String) -> bool:
	_asegurar_codigos()
	if not admite(accion, codigo):
		return false
	var otra: StringName = accion_que_usa(codigo, accion)
	if otra != &"":
		if not puede_intercambiar(accion, codigo):
			return false
		_codigos[otra] = _codigos[accion]
	_codigos[accion] = codigo
	return true


static func _es_valido(codigo: String) -> bool:
	var partes: PackedStringArray = codigo.split(":")
	# Ningun codigo pasa de 8 cifras; mas largo no cabria en un entero.
	if partes.size() != 2 or partes[1].length() > 8 or not partes[1].is_valid_int():
		return false
	var valor: int = partes[1].to_int()
	# Forma unica: "tecla:081" y "tecla:81" no pueden parecer teclas distintas.
	if str(valor) != partes[1]:
		return false
	match partes[0]:
		"raton":
			return _BOTONES_RATON.has(valor)
		"tecla":
			return valor > 0 and valor <= 0x7FFFFF and valor not in _RESERVADAS \
					and OS.get_keycode_string(valor as Key) != ""
	return false


static func _publicar() -> void:
	_aplicar()
	Eventos.controles_cambiados.emit()


static func _aplicar() -> void:
	for accion: StringName in _codigos:
		InputMap.action_erase_events(accion)
		# Sin esto, una tecla mantenida durante el cambio se quedaria pulsada.
		Input.action_release(accion)
		if _suspendido:
			continue
		InputMap.action_add_event(accion, _crear_evento(_codigos[accion]))
		if accion == &"pausa" and _codigos[accion] != _ESCAPE:
			InputMap.action_add_event(accion, _crear_evento(_ESCAPE))


static func _crear_evento(codigo: String) -> InputEvent:
	var valor: int = codigo.get_slice(":", 1).to_int()
	var evento: InputEvent
	if codigo.begins_with("raton:"):
		var boton: InputEventMouseButton = InputEventMouseButton.new()
		boton.button_index = valor as MouseButton
		evento = boton
	else:
		var tecla: InputEventKey = InputEventKey.new()
		tecla.physical_keycode = valor as Key
		evento = tecla
	evento.device = -1 # Cualquier teclado o raton.
	return evento


static func _traducir(texto_original: String) -> String:
	return TranslationServer.translate(texto_original)
