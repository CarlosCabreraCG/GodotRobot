extends "res://pruebas/caso.gd"
## Base de los casos con varias instancias reales del juego, sin ventana, manejadas con
## piloto.gd. Aqui se inician, se les habla y se cierran.

class Instancia:
	extends RefCounted
	var nombre: String
	var pid: int = -1
	var registro: String
	var conexion: StreamPeerTCP
	var canal: PacketPeerStream = PacketPeerStream.new()

var _servidor: TCPServer = TCPServer.new()
var _puerto: int = 0
var _puerto_busqueda: int = 0
var _latencia: int = 0
var _instancias: Array[Instancia] = []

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
			await _borrar_registro(instancia.registro)
	_servidor.stop()

# --- Procesos ---

func _lanzar(nombre: String, argumentos_red: Array[String]) -> Instancia:
	var instancia: Instancia = _iniciar(nombre, argumentos_red)
	return instancia if instancia != null and await _enlazar([instancia]) else null

func _iniciar(nombre: String, argumentos_red: Array[String]) -> Instancia:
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
	argumentos.append_array(["--puerto=%d" % _puerto, "--puerto-busqueda=%d" % _puerto_busqueda,
		"--control=%d" % _servidor.get_local_port()])
	if _latencia > 0:
		argumentos.append("--latencia=%d" % _latencia)
	instancia.pid = OS.create_process(OS.get_executable_path(), argumentos)
	_instancias.append(instancia)
	return instancia if comprobar(instancia.pid > 0, "no se pudo iniciar " + nombre) else null

## Une cada canal con su proceso: las que arrancan a la vez se conectan en cualquier orden.
func _enlazar(nuevas: Array[Instancia]) -> bool:
	for i: int in nuevas.size():
		if not comprobar(await esperar_hasta(_servidor.is_connection_available, 15.0),
				"solo %d de %d instancias arrancan en 15 s" % [i, nuevas.size()]):
			return false
		var provisional: Instancia = Instancia.new()
		provisional.nombre = "instancia nueva"
		provisional.conexion = _servidor.take_connection()
		provisional.canal.stream_peer = provisional.conexion
		var pid: int = (await _pedir(provisional, "pid")).get("pid", -1)
		for instancia: Instancia in nuevas:
			if instancia.pid == pid:
				instancia.conexion = provisional.conexion
				instancia.canal = provisional.canal
	return comprobar(nuevas.all(func(una: Instancia) -> bool: return una.conexion != null),
		"alguna instancia no se identifica")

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

func _elegir_puertos() -> void:
	_puerto = _puerto_libre()
	_puerto_busqueda = _puerto_libre()

## UDP y distinto de los predeterminados, que puede estar usando el usuario.
func _puerto_libre() -> int:
	var sonda: PacketPeerUDP = PacketPeerUDP.new()
	for intento: int in 50:
		var candidato: int = randi_range(25000, 45000)
		if candidato != _puerto and sonda.bind(candidato) == OK:
			sonda.close()
			return candidato
	comprobar(false, "no hay puertos libres")
	return 0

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
