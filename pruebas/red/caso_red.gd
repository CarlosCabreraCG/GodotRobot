extends "res://pruebas/caso.gd"
## Base de los casos que ponen a prueba Red sin entrar en Partida. Este proceso es una de
## las instancias; las demas son procesos sin ventana de instancia_busqueda.tscn.
## Los puertos son al azar para que los casos puedan ejecutarse a la vez.

const ARRANQUE: float = 15.0

var _pids: Array[int] = []
## Registro de cada instancia lanzada, en el mismo orden que _pids.
var _registros: PackedStringArray = []
var _puerto: int = 0
var _puerto_busqueda: int = 0
var _red: Node
## Motivos recibidos aqui.
var _fallida: String = ""
var _terminada: String = ""
var _iniciadas: int = 0

func antes() -> void:
	_red = arbol.root.get_node("Red")
	_puerto = _elegir_puerto()
	_puerto_busqueda = _elegir_puerto()
	_red.puerto_busqueda = _puerto_busqueda
	_red.conexion_fallida.connect(_al_fallar)
	_red.partida_iniciada.connect(_al_iniciar)
	_red.partida_terminada.connect(_al_terminar)

func despues() -> void:
	_red.partida_terminada.disconnect(_al_terminar)
	_red.detener_busqueda()
	_red.salir()
	_red.conexion_fallida.disconnect(_al_fallar)
	_red.partida_iniciada.disconnect(_al_iniciar)
	_red.puerto_busqueda = Valores.PUERTO_BUSQUEDA
	_red.version_juego = Valores.VERSION_JUEGO
	for pid: int in _pids:
		if OS.is_process_running(pid):
			OS.kill(pid)
	for registro: String in _registros:
		if not comprobar(FileAccess.file_exists(registro), "falta el registro " + registro):
			continue
		for linea: String in FileAccess.get_file_as_string(registro).split("\n"):
			if linea.contains("ERROR:"):
				fallos.append("%s: %s" % [registro.get_file(), linea])
		if fallos.is_empty():
			DirAccess.remove_absolute(registro)

func _al_fallar(motivo: String) -> void:
	_fallida = motivo

func _al_iniciar() -> void:
	_iniciadas += 1

func _al_terminar(motivo: String) -> void:
	_terminada = motivo

## Lo que la instancia lanzada en ese orden ha anotado tras "clave=", o "" si nada aun.
func _anotado(indice: int, clave: String) -> String:
	for linea: String in FileAccess.get_file_as_string(_registros[indice]).split("\n"):
		if linea.begins_with("@%s=" % clave):
			return linea.trim_prefix("@%s=" % clave).strip_edges()
	return ""

func _espera_anotado(indice: int, clave: String, segundos: float) -> String:
	await esperar_hasta(func() -> bool: return _anotado(indice, clave) != "", segundos)
	return _anotado(indice, clave)

func _elegir_puerto() -> int:
	var sonda: PacketPeerUDP = PacketPeerUDP.new()
	for intento: int in 50:
		var candidato: int = randi_range(25000, 45000)
		if candidato != _puerto and sonda.bind(candidato, "0.0.0.0") == OK:
			sonda.close()
			return candidato
	comprobar(false, "no hay puertos libres")
	return 0

func _lanzar(argumentos_red: Array[String]) -> int:
	var registro: String = ProjectSettings.globalize_path("user://pruebas_temporal/busqueda_%d_%d.log" % [
		OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(registro.get_base_dir())
	var argumentos: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", registro, "res://pruebas/red/instancia_busqueda.tscn", "--",
		"--puerto=%d" % _puerto, "--puerto-busqueda=%d" % _puerto_busqueda]
	argumentos.append_array(argumentos_red)
	var pid: int = OS.create_process(OS.get_executable_path(), argumentos)
	if comprobar(pid > 0, "no se pudo iniciar la instancia"):
		_pids.append(pid)
		_registros.append(registro)
	return pid
