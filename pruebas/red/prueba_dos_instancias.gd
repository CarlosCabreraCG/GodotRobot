extends "res://pruebas/caso.gd"
## Dos procesos del juego sin ventana, anfitrion y cliente. Compara lo que ve cada uno.
## Se mueve a los jugadores colocandolos: no mide movimiento ni trayectos.

const E = Tipos.EstadoRobot
const A = Tipos.Accion
const R = Tipos.ResultadoLlamada
const NADIE: int = Tipos.NADIE
const ANFITRION: int = 1
const LATENCIA: int = 100
## Margen para la ida y vuelta, la interpolacion y la carga del equipo.
const MARGEN: float = 3.0

class Instancia:
	extends RefCounted
	var nombre: String
	var pid: int = -1
	var registro: String
	var conexion: StreamPeerTCP
	var canal: PacketPeerStream = PacketPeerStream.new()

var _servidor: TCPServer = TCPServer.new()
var _puerto: int = 0
var _latencia: int = 0
var _instancias: Array[Instancia] = []
var _anfitrion: Instancia
var _cliente: Instancia
var _id_cliente: int = NADIE

func _init() -> void:
	limite_segundos = 90.0

## Sin estas piezas no hay nada que conectar: falla enseguida y lo dice.
const NECESARIAS: PackedStringArray = ["res://partida/partida.tscn", "res://jugador/jugador.tscn",
	"res://robot/robot.tscn", "res://mapas/mapa_gris.tscn", "res://interfaz/hud.tscn"]
var _completo: bool = true

func antes() -> void:
	for ruta: String in NECESARIAS:
		if not ResourceLoader.exists(ruta):
			_completo = comprobar(false, "falta " + ruta)

func despues() -> void:
	for instancia: Instancia in _instancias:
		_revisar_registro(instancia)
		_cerrar(instancia)
		if fallos.is_empty():
			DirAccess.remove_absolute(instancia.registro)
	_servidor.stop()

# --- Procesos ---

func _lanzar(nombre: String, argumentos_red: Array[String]) -> Instancia:
	if not _servidor.is_listening():
		igual(_servidor.listen(0, "127.0.0.1"), OK, "abrir el canal de control")
	var instancia: Instancia = Instancia.new()
	instancia.nombre = nombre
	instancia.registro = ProjectSettings.globalize_path(
		"user://pruebas_temporal/%s_%d_%d.log" % [nombre, OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(instancia.registro.get_base_dir())
	# Siempre sin ventana: es una regla del usuario.
	var argumentos: PackedStringArray = ["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--log-file", instancia.registro,
		"res://pruebas/red/instancia.tscn", "--"]
	argumentos.append_array(argumentos_red)
	argumentos.append_array(["--puerto=%d" % _puerto, "--control=%d" % _servidor.get_local_port()])
	if _latencia > 0:
		argumentos.append("--latencia=%d" % _latencia)
	instancia.pid = OS.create_process(OS.get_executable_path(), argumentos)
	_instancias.append(instancia)
	if not comprobar(instancia.pid > 0, "no se pudo iniciar " + nombre):
		return null
	if not comprobar(await esperar_hasta(_servidor.is_connection_available, 15.0),
			nombre + " no arranco en 15 s"):
		return null
	instancia.conexion = _servidor.take_connection()
	instancia.canal.stream_peer = instancia.conexion
	return instancia

func _cerrar(instancia: Instancia) -> void:
	if instancia.pid > 0 and OS.is_process_running(instancia.pid):
		OS.kill(instancia.pid)
	instancia.pid = -1

## Todo error del motor o de un script en cualquiera de las instancias es un fallo.
func _revisar_registro(instancia: Instancia) -> void:
	if not comprobar(FileAccess.file_exists(instancia.registro), "falta el registro de " + instancia.nombre):
		return
	var lineas: PackedStringArray = FileAccess.get_file_as_string(instancia.registro).split("\n")
	var vistos: int = 0
	for i: int in lineas.size():
		if lineas[i].contains("ERROR:") and vistos < 5:
			vistos += 1
			fallos.append("%s: %s" % [instancia.nombre, "\n".join(lineas.slice(i, i + 2))])

## Un puerto UDP libre y distinto del predeterminado.
func _elegir_puerto() -> void:
	var sonda: PacketPeerUDP = PacketPeerUDP.new()
	for intento: int in 50:
		var candidato: int = randi_range(25000, 45000)
		if candidato != Valores.PUERTO and sonda.bind(candidato) == OK:
			sonda.close()
			_puerto = candidato
			return
	comprobar(false, "no hay puertos libres")

func _pedir(instancia: Instancia, orden: String, datos: Dictionary = {}) -> Dictionary:
	var paquete: Dictionary = datos.duplicate()
	paquete["orden"] = orden
	instancia.canal.put_var(paquete)
	var llega: Callable = func() -> bool:
		instancia.conexion.poll()
		return instancia.canal.get_available_packet_count() > 0
	if not await esperar_hasta(llega, 5.0):
		comprobar(false, "%s no responde a '%s'" % [instancia.nombre, orden])
		return {}
	return instancia.canal.get_var()

# --- Preparacion ---

func _abrir_anfitrion(latencia: int) -> bool:
	if not _completo:
		return false
	_latencia = latencia
	_elegir_puerto()
	_anfitrion = await _lanzar("anfitrion", ["--anfitrion"])
	if _anfitrion == null:
		return false
	return await _jugadores_son(_anfitrion, [ANFITRION], "el anfitrion entra en la partida")

func _abrir_cliente() -> bool:
	_cliente = await _lanzar("cliente", ["--unirse=127.0.0.1"])
	if _cliente == null:
		return false
	var conectado: bool = false
	var fin: int = Time.get_ticks_msec() + 15000
	while not conectado and Time.get_ticks_msec() < fin and not cancelado:
		var vista: Dictionary = await _pedir(_cliente, "situacion")
		if vista.is_empty():
			return false
		conectado = vista["en_partida"] and vista["id"] != ANFITRION
		_id_cliente = vista["id"]
	if not comprobar(conectado, "el cliente no entro en la partida en 15 s"):
		return false
	return await _jugadores_son(_anfitrion, [ANFITRION, _id_cliente], "el anfitrion ve a los dos") \
		and await _jugadores_son(_cliente, [ANFITRION, _id_cliente], "el cliente ve a los dos")

func _abrir(latencia: int) -> bool:
	if not await _abrir_anfitrion(latencia) or not await _abrir_cliente():
		return false
	if not await _ambas(E.ESPERA, NADIE, MARGEN, "inicio sin boveda"):
		return false
	return await _limpiar()

func _limpiar() -> bool:
	await _pedir(_anfitrion, "limpiar")
	await _pedir(_cliente, "limpiar")
	return not cancelado

func _jugadores_son(instancia: Instancia, ids: Array, mensaje: String) -> bool:
	ids.sort()
	var vistos: Array = []
	var fin: int = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < fin and not cancelado:
		var vista: Dictionary = await _pedir(instancia, "situacion")
		if vista.is_empty():
			return false
		vistos = vista["jugadores"].keys()
		vistos.sort()
		if vistos == ids:
			return true
	return igual(vistos, ids, mensaje)

# --- Comparaciones ---

func _texto(vista: Dictionary) -> String:
	if not vista.get("en_partida", false):
		return "fuera de la partida, fin %s" % [vista.get("fin")]
	return "%s/%d, robot en %s, jugadores %s, cambios %s, avisos %s, resueltas %s" % [
		E.find_key(vista["estado"]), vista["poseedor"], vista["robot"], vista["jugadores"],
		vista["cambios"], vista["avisos"], vista["resueltas"]]

func _es(vista: Dictionary, estado: E, poseedor: int) -> bool:
	return vista.get("en_partida", false) and vista["estado"] == estado and vista["poseedor"] == poseedor

## Espera a que las dos instancias tengan a la vez ese estado y poseedor.
func _ambas(estado: E, poseedor: int, segundos: float, mensaje: String) -> bool:
	var de_anfitrion: Dictionary = {}
	var de_cliente: Dictionary = {}
	var fin: int = Time.get_ticks_msec() + int(segundos * 1000.0)
	while not cancelado:
		de_anfitrion = await _pedir(_anfitrion, "situacion")
		de_cliente = await _pedir(_cliente, "situacion")
		if _es(de_anfitrion, estado, poseedor) and _es(de_cliente, estado, poseedor):
			comprobar(true, mensaje)
			return true
		if Time.get_ticks_msec() >= fin:
			break
	return comprobar(false, "%s: esperado %s/%d en ambas en %.1f s\nanfitrion: %s\ncliente: %s" % [
		mensaje, E.find_key(estado), poseedor, segundos, _texto(de_anfitrion), _texto(de_cliente)])

func _sin_tiempos(cambios: Array) -> Array:
	return cambios.map(func(cambio: Array) -> Array: return [E.find_key(cambio[1]), cambio[2]])

## Las dos instancias deben haber pasado por los mismos estados y en el mismo orden.
func _mismo_historial(esperado: Array, mensaje: String) -> void:
	await esperar(0.5 + 2.0 * _latencia / 1000.0)
	for instancia: Instancia in [_anfitrion, _cliente]:
		var vista: Dictionary = await _pedir(instancia, "situacion")
		igual(_sin_tiempos(vista.get("cambios", [])), esperado, "%s, historial de %s" % [mensaje, instancia.nombre])

func _resueltas_son(esperadas: Array, mensaje: String) -> void:
	esperadas.sort()
	for instancia: Instancia in [_anfitrion, _cliente]:
		var reales: Array = (await _pedir(instancia, "situacion")).get("resueltas", [])
		reales.sort()
		igual(reales, esperadas, "%s, llamadas resueltas en %s" % [mensaje, instancia.nombre])

func _solicitar(instancia: Instancia, accion: A) -> Dictionary:
	return await _pedir(instancia, "solicitar", {"accion": accion})

func _id_de(instancia: Instancia) -> int:
	return ANFITRION if instancia == _anfitrion else _id_cliente

## Coloca al jugador y espera a que la otra instancia lo vea alli.
func _colocar(instancia: Instancia, orden: String, datos: Dictionary = {}) -> bool:
	var otra: Instancia = _cliente if instancia == _anfitrion else _anfitrion
	var id: int = _id_de(instancia)
	var destino: Dictionary = await _pedir(instancia, orden, datos)
	if not comprobar(destino.has("posicion"), "%s: %s" % [orden, destino.get("error", "sin respuesta")]):
		return false
	var vista: Dictionary = {}
	var fin: int = Time.get_ticks_msec() + int(MARGEN * 1000.0)
	while Time.get_ticks_msec() < fin and not cancelado:
		vista = await _pedir(otra, "situacion")
		if vista.is_empty():
			return false
		if vista["jugadores"].has(id) \
				and vista["jugadores"][id]["posicion"].distance_to(destino["posicion"]) < 0.4:
			return comprobar(true, "")
	return comprobar(false, "%s no ve a %d en %s: %s" % [otra.nombre, id, destino["posicion"], _texto(vista)])

func _junto(instancia: Instancia) -> bool:
	return await _colocar(instancia, "junto_al_robot", {"distancia": 1.2})

# --- Casos ---

func prueba_ronda_sin_latencia() -> void:
	await _ronda(0)

func prueba_ronda_con_latencia() -> void:
	await _ronda(LATENCIA)

func prueba_llamadas_simultaneas_sin_latencia() -> void:
	await _llamadas_simultaneas(0)

func prueba_llamadas_simultaneas_con_latencia() -> void:
	await _llamadas_simultaneas(LATENCIA)

func prueba_entrada_tardia_sin_latencia() -> void:
	await _entrada_tardia(0)

func prueba_entrada_tardia_con_latencia() -> void:
	await _entrada_tardia(LATENCIA)

func prueba_poseedor_se_va_sin_latencia() -> void:
	await _poseedor_se_va(0)

func prueba_poseedor_se_va_con_latencia() -> void:
	await _poseedor_se_va(LATENCIA)

func prueba_golpe_al_robot_sin_latencia() -> void:
	await _golpe_al_robot(0)

func prueba_golpe_al_robot_con_latencia() -> void:
	await _golpe_al_robot(LATENCIA)

## Reclamar, robar por llamada, cargar, llamada fallida, golpe al cargador, encender y apagar.
func _ronda(latencia: int) -> void:
	if not await _abrir(latencia) or not await _colocar(_anfitrion, "alejar"):
		return
	# Demasiado lejos: el anfitrion debe rechazarlo.
	if not await _colocar(_cliente, "alejar"):
		return
	await _solicitar(_cliente, A.RECLAMAR)
	await _mismo_historial([], "reclamar de lejos")
	if not await _junto(_cliente):
		return
	var pedido: Dictionary = await _solicitar(_cliente, A.RECLAMAR)
	if not await _ambas(E.SIGUIENDO, _id_cliente, MARGEN, "el cliente reclama"):
		return
	var vista: Dictionary = await _pedir(_cliente, "situacion")
	if comprobar(not vista["cambios"].is_empty(), "Eventos.robot_cambio llega al cliente"):
		var tardo: int = vista["cambios"][0][0] - pedido["ms"]
		comprobar(tardo >= 2 * latencia - 20,
			"la ida y vuelta respeta la latencia de %d ms: real %d ms" % [latencia, tardo])

	await _solicitar(_anfitrion, A.LLAMAR)
	if not await _ambas(E.SIGUIENDO, ANFITRION,
			Valores.DURACION_AVISO_LLAMADA + Valores.DURACION_LLAMADA_MAXIMA + MARGEN, "el anfitrion se lo roba"):
		return
	await _resueltas_son([[ANFITRION, R.EXITO]], "primera llamada")

	if not await _junto(_anfitrion):
		return
	await _solicitar(_anfitrion, A.CARGAR)
	if not await _ambas(E.CARGADO, ANFITRION, Valores.DURACION_APAGAR + MARGEN, "el anfitrion carga"):
		return
	await _solicitar(_cliente, A.LLAMAR)
	await esperar(Valores.DURACION_AVISO_LLAMADA + 0.5 + 2.0 * latencia / 1000.0)
	await _ambas(E.CARGADO, ANFITRION, MARGEN, "cargado es inmune a la llamada")
	await _resueltas_son([[ANFITRION, R.EXITO], [_id_cliente, R.FALLIDA]], "llamada al robot cargado")
	for instancia: Instancia in [_anfitrion, _cliente]:
		vista = await _pedir(instancia, "situacion")
		igual(vista["jugadores"][ANFITRION]["cargando"], true, "cargando visto por " + instancia.nombre)
		igual(vista["jugadores"][_id_cliente]["cargando"], false, "cliente sin carga visto por " + instancia.nombre)

	if not await _junto(_cliente):
		return
	await _solicitar(_cliente, A.GOLPEAR)
	if not await _ambas(E.APAGADO, NADIE, MARGEN, "el golpe obliga a soltar"):
		return
	for instancia: Instancia in [_anfitrion, _cliente]:
		vista = await _pedir(instancia, "situacion")
		igual(vista["golpes"], [[_id_cliente, ANFITRION]], "golpe visto por " + instancia.nombre)

	# Ninguno posee el robot y ambos tienen la recarga gastada: no deben abrirse mas avisos.
	await _solicitar(_anfitrion, A.LLAMAR)
	await _solicitar(_cliente, A.LLAMAR)
	await esperar(0.5 + 2.0 * latencia / 1000.0)
	for instancia: Instancia in [_anfitrion, _cliente]:
		vista = await _pedir(instancia, "situacion")
		igual(vista["avisos"], [ANFITRION, _id_cliente], "avisos vistos por " + instancia.nombre)

	if not await _junto(_cliente):
		return
	await _solicitar(_cliente, A.RECLAMAR)
	if not await _ambas(E.SIGUIENDO, _id_cliente, MARGEN, "el cliente lo enciende"):
		return
	await _solicitar(_cliente, A.APAGAR)
	if not await _ambas(E.APAGADO, NADIE, Valores.DURACION_APAGAR + MARGEN, "el cliente lo apaga"):
		return
	await _solicitar(_cliente, A.CARGAR)
	if not await _ambas(E.CARGADO, _id_cliente, MARGEN, "el cliente lo recoge"):
		return
	await _solicitar(_cliente, A.SOLTAR)
	await _ambas(E.APAGADO, NADIE, MARGEN, "el cliente lo suelta")
	await _mismo_historial([
		["SIGUIENDO", _id_cliente], ["LLAMADO", NADIE], ["SIGUIENDO", ANFITRION],
		["CARGADO", ANFITRION], ["APAGADO", NADIE], ["SIGUIENDO", _id_cliente],
		["APAGADO", NADIE], ["CARGADO", _id_cliente], ["APAGADO", NADIE],
	], "ronda completa")

func _llamadas_simultaneas(latencia: int) -> void:
	if not await _abrir(latencia):
		return
	await _solicitar(_cliente, A.LLAMAR)
	await _solicitar(_anfitrion, A.LLAMAR)
	if not await _ambas(E.CONFUNDIDO, NADIE, MARGEN, "dos llamadas a la vez"):
		return
	await _ambas(E.ESPERA, NADIE, Valores.DURACION_CONFUSION + MARGEN, "termina la confusion")
	await _resueltas_son([[ANFITRION, R.CONFUSION], [_id_cliente, R.CONFUSION]], "dos llamadas a la vez")
	await _mismo_historial([["CONFUNDIDO", NADIE], ["ESPERA", NADIE]], "dos llamadas a la vez")

## Quien entra mas tarde debe recibir el estado actual, no el inicial.
func _entrada_tardia(latencia: int) -> void:
	if not await _abrir_anfitrion(latencia):
		return
	var sitio: Dictionary = await _pedir(_anfitrion, "junto_al_robot", {"distancia": 1.2})
	if not comprobar(sitio.has("posicion"), str(sitio)):
		return
	await _solicitar(_anfitrion, A.CARGAR)
	var fin: int = Time.get_ticks_msec() + int(MARGEN * 1000.0)
	var vista: Dictionary = {}
	while Time.get_ticks_msec() < fin and not _es(vista, E.CARGADO, ANFITRION) and not cancelado:
		vista = await _pedir(_anfitrion, "situacion")
	if not comprobar(_es(vista, E.CARGADO, ANFITRION), "el anfitrion carga antes de que entre nadie: " + _texto(vista)):
		return
	if not await _abrir_cliente():
		return
	if not await _ambas(E.CARGADO, ANFITRION, MARGEN, "el cliente recibe el estado actual"):
		return
	vista = await _pedir(_cliente, "situacion")
	igual(vista["jugadores"][ANFITRION]["cargando"], true, "el cliente ve al anfitrion cargando")

## Tambien comprueba que alejarse mas de 25 m deja al robot en Espera.
func _poseedor_se_va(latencia: int) -> void:
	if not await _abrir(latencia) or not await _junto(_cliente):
		return
	await _solicitar(_cliente, A.RECLAMAR)
	if not await _ambas(E.SIGUIENDO, _id_cliente, MARGEN, "el cliente reclama"):
		return
	await _pedir(_cliente, "subir", {"metros": Valores.DISTANCIA_PERDER_ROBOT + 10.0})
	if not await _ambas(E.ESPERA, NADIE, MARGEN, "poseedor a mas de 25 m"):
		return
	await esperar(3.0)
	if not await _junto(_cliente):
		return
	await _solicitar(_cliente, A.CARGAR)
	if not await _ambas(E.CARGADO, _id_cliente, Valores.DURACION_APAGAR + MARGEN, "el cliente carga"):
		return
	await _pedir(_cliente, "salir")
	if not await _jugadores_son(_anfitrion, [ANFITRION], "el anfitrion retira al cliente"):
		return
	var vista: Dictionary = await _pedir(_anfitrion, "situacion")
	comprobar(_es(vista, E.ESPERA, NADIE), "robot en ESPERA al irse quien lo carga: " + _texto(vista))

func _golpe_al_robot(latencia: int) -> void:
	if not await _abrir(latencia) or not await _colocar(_anfitrion, "alejar") or not await _junto(_cliente):
		return
	await _solicitar(_cliente, A.RECLAMAR)
	if not await _ambas(E.SIGUIENDO, _id_cliente, MARGEN, "el cliente reclama") or not await _junto(_cliente):
		return
	await _solicitar(_cliente, A.GOLPEAR)
	if not await _ambas(E.CONFUNDIDO, NADIE, MARGEN, "golpe al robot"):
		return
	await _ambas(E.ESPERA, NADIE, Valores.DURACION_CONFUSION + MARGEN, "termina la confusion")
	await _mismo_historial([["SIGUIENDO", _id_cliente], ["CONFUNDIDO", NADIE], ["ESPERA", NADIE]], "golpe al robot")

## Si se cierra el anfitrion, el cliente sale con un motivo legible.
func prueba_anfitrion_se_va() -> void:
	if not await _abrir(0):
		return
	await _pedir(_anfitrion, "salir")
	var fin: int = Time.get_ticks_msec() + 15000
	var vista: Dictionary = {}
	while Time.get_ticks_msec() < fin and not cancelado:
		vista = await _pedir(_cliente, "situacion")
		if vista.is_empty() or (not vista["fin"].is_empty() and not vista["en_partida"]):
			break
	comprobar(not vista.get("en_partida", true), "el cliente sale de la partida")
	comprobar(vista.get("ultimo_motivo", "") != "", "Red.ultimo_motivo explica el final")
