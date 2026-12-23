extends "res://pruebas/red/caso_red.gd"
## Busqueda de partidas en la red local y comprobacion de version. Este proceso busca y se
## une; el anfitrion es otro proceso sin ventana. Cada caso usa puertos al azar y solo mira
## su propia partida, porque puede haber otras en la red.

const BusquedaLocal = preload("res://red/busqueda_local.gd")
const TAMANO: int = BusquedaLocal.TAMANO

var _lista: Array[Dictionary] = []
var _emisiones: int = 0

func _init() -> void:
	limite_segundos = 40.0

func antes() -> void:
	super()
	_red.partidas_encontradas.connect(_al_encontrar)

func despues() -> void:
	_red.partidas_encontradas.disconnect(_al_encontrar)
	await super()

func _al_encontrar(partidas: Array[Dictionary]) -> void:
	_lista = partidas
	_emisiones += 1

## Las entradas de la lista que son de este caso.
func _mias() -> Array[Dictionary]:
	return _lista.filter(func(p: Dictionary) -> bool: return p["puerto"] == _puerto)

func _hay_con(jugadores: int) -> bool:
	return _mias().size() == 1 and _mias()[0]["jugadores"] == jugadores

func _crear_socket(puerto: int = 0) -> PacketPeerUDP:
	var enlace: PacketPeerUDP = PacketPeerUDP.new()
	igual(enlace.bind(puerto, "0.0.0.0"), OK, "abrir un socket de prueba")
	return enlace

func _pregunta(clave: int) -> PackedByteArray:
	var datos: PackedByteArray = "GRB?".to_ascii_buffer()
	datos.resize(TAMANO)
	datos.encode_u32(4, clave)
	return datos

func _respuesta(clave: int, puerto: int, jugadores: int, maximo: int) -> PackedByteArray:
	var datos: PackedByteArray = "GRB!".to_ascii_buffer()
	datos.resize(TAMANO)
	datos.encode_u32(4, clave)
	datos.encode_u32(8, 77)
	datos.encode_u32(12, Valores.VERSION_JUEGO)
	datos.encode_u16(16, puerto)
	datos.encode_u8(18, jugadores)
	datos.encode_u8(19, maximo)
	return datos

# --- Casos ---

func prueba_encontrar_y_contar_jugadores() -> void:
	_lanzar(["--anfitrion"])
	igual(_red.buscar_partidas(), OK, "empezar a buscar")
	if not comprobar(await esperar_hasta(_hay_con.bind(1), ARRANQUE), "no aparece la partida: %s" % [_lista]):
		return
	var partida: Dictionary = _mias()[0]
	igual(partida["maximo"], Valores.MAXIMO_JUGADORES, "maximo")
	igual(partida["compatible"], true, "compatible")
	comprobar(partida["direccion"].is_valid_ip_address(), "direccion valida: " + partida["direccion"])
	var emisiones: int = _emisiones
	await esperar(2.5)
	comprobar(_hay_con(1), "sigue una sola vez aunque responda por varias interfaces: %s" % [_lista])
	igual(_emisiones, emisiones, "sin cambios no se emite")
	for i: int in Valores.MAXIMO_JUGADORES - 1:
		_lanzar(["--unirse=" + partida["direccion"], "--vida=5"])
	comprobar(await esperar_hasta(_hay_con.bind(Valores.MAXIMO_JUGADORES), ARRANQUE),
		"la partida llena se anuncia con jugadores = maximo: %s" % [_lista])
	comprobar(await esperar_hasta(_hay_con.bind(1), 12.0), "el numero baja al irse los clientes: %s" % [_lista])

func prueba_desaparece_al_cerrar() -> void:
	var pid: int = _lanzar(["--anfitrion"])
	_red.buscar_partidas()
	if not comprobar(await esperar_hasta(_hay_con.bind(1), ARRANQUE), "no aparece la partida: %s" % [_lista]):
		return
	OS.kill(pid)
	comprobar(await esperar_hasta(func() -> bool: return _mias().is_empty(), 6.0),
		"la partida cerrada sigue en la lista: %s" % [_lista])

func prueba_version_distinta() -> void:
	_lanzar(["--anfitrion", "--version=%d" % (Valores.VERSION_JUEGO + 1)])
	_red.buscar_partidas()
	if not comprobar(await esperar_hasta(_hay_con.bind(1), ARRANQUE), "no aparece la partida: %s" % [_lista]):
		return
	igual(_mias()[0]["compatible"], false, "marcada como incompatible")
	for caso: Array in [[Valores.VERSION_JUEGO, "Actualiza tu copia"],
			[Valores.VERSION_JUEGO + 2, "El anfitrión debe actualizar"]]:
		_fallida = ""
		_red.version_juego = caso[0]
		igual(_red.unirse("127.0.0.1", _puerto), OK, "intentar entrar")
		comprobar(await esperar_hasta(func() -> bool: return _fallida != "", 3.0), "el rechazo llega enseguida")
		comprobar(_fallida.contains("versión") and _fallida.contains(caso[1]), "motivo claro: " + _fallida)
	igual(_iniciadas, 0, "no llega a entrar")
	_red.version_juego = Valores.VERSION_JUEGO + 1
	_red.unirse("127.0.0.1", _puerto)
	comprobar(await esperar_hasta(func() -> bool: return _iniciadas == 1, 5.0),
		"con la misma version si entra: " + _fallida)

func prueba_puerto_de_busqueda_ocupado() -> void:
	var ocupante: PacketPeerUDP = _crear_socket(_puerto_busqueda)
	_lanzar(["--anfitrion"])
	var fin: int = Time.get_ticks_msec() + int(ARRANQUE * 1000.0)
	igual(_red.buscar_partidas(), OK, "empezar a buscar")
	while _iniciadas == 0 and Time.get_ticks_msec() < fin and not cancelado:
		_fallida = ""
		_red.unirse("127.0.0.1", _puerto)
		await esperar_hasta(func() -> bool: return _iniciadas > 0 or _fallida != "", 9.0)
	igual(_iniciadas, 1, "se entra por IP")
	comprobar(not _red._busqueda.esta_buscando(), "unirse termina la busqueda")
	igual(_red.buscar_partidas(), ERR_ALREADY_IN_USE, "no se busca dentro de una partida")
	comprobar(await esperar_hasta(func() -> bool:
		return FileAccess.get_file_as_string(_registros[0]).contains("puerto de busqueda %d ocupado" % _puerto_busqueda), 3.0),
		"el anfitrion avisa de que no pudo abrir el puerto de busqueda")
	ocupante.close()

func prueba_anfitrion_ignora_basura() -> void:
	_lanzar(["--anfitrion"])
	var enlace: PacketPeerUDP = _crear_socket()
	enlace.set_dest_address("127.0.0.1", _puerto_busqueda)
	var responde: Callable = func() -> bool:
		enlace.put_packet(_pregunta(5))
		return enlace.get_available_packet_count() > 0
	if not comprobar(await esperar_hasta(responde, ARRANQUE), "el anfitrion no responde"):
		return
	await esperar(0.5)
	while enlace.get_available_packet_count() > 0:
		igual(enlace.get_packet().size(), TAMANO, "la respuesta no es mayor que la pregunta")
	var corta: PackedByteArray = _pregunta(1).slice(0, TAMANO - 1)
	var larga: PackedByteArray = _pregunta(1)
	larga.append(0)
	var enorme: PackedByteArray = _pregunta(1)
	enorme.resize(60000)
	for paquete: PackedByteArray in [corta, larga, enorme, _respuesta(1, 5, 1, 4),
			PackedByteArray([0]), var_to_bytes({"a": [1, 2]}), "GRB?".to_ascii_buffer()]:
		enlace.put_packet(paquete)
	var azar: Crypto = Crypto.new()
	for i: int in 500:
		enlace.put_packet(azar.generate_random_bytes(TAMANO))
	await esperar(1.0)
	igual(enlace.get_available_packet_count(), 0, "respuestas a mensajes ajenos")
	enlace.put_packet(_pregunta(0xFEDCBA98))
	if comprobar(await esperar_hasta(func() -> bool: return enlace.get_available_packet_count() > 0, 3.0),
			"tras la basura sigue respondiendo"):
		igual(enlace.get_packet().decode_u32(4), 0xFEDCBA98, "devuelve la clave de la pregunta")

func prueba_buscador_ignora_basura() -> void:
	var falso: PacketPeerUDP = _crear_socket(_puerto_busqueda)
	igual(_red.buscar_partidas(), OK, "empezar a buscar")
	if not comprobar(await esperar_hasta(func() -> bool: return falso.get_available_packet_count() > 0, 3.0),
			"no llega ninguna pregunta"):
		return
	var pregunta: PackedByteArray = falso.get_packet()
	igual(pregunta.size(), TAMANO, "tamano de la pregunta")
	var clave: int = pregunta.decode_u32(4)
	falso.set_dest_address(falso.get_packet_ip(), falso.get_packet_port())
	var buena: PackedByteArray = _respuesta(clave, _puerto, 2, 4)
	var larga: PackedByteArray = buena.duplicate()
	larga.append(0)
	for paquete: PackedByteArray in [buena.slice(0, 23), larga, pregunta, PackedByteArray([7]),
			_respuesta(clave ^ 1, _puerto, 2, 4), _respuesta(clave, 0, 2, 4),
			_respuesta(clave, _puerto, 0, 4), _respuesta(clave, _puerto, 5, 4)]:
		falso.put_packet(paquete)
	# Correcta, pero desde un puerto que no es el de busqueda.
	var intruso: PacketPeerUDP = _crear_socket()
	intruso.set_dest_address(falso.get_packet_ip(), falso.get_packet_port())
	intruso.put_packet(buena)
	await esperar(0.5)
	igual(_lista.size(), 0, "partidas aceptadas a partir de basura")
	falso.put_packet(buena)
	comprobar(await esperar_hasta(_hay_con.bind(2), 2.0), "la respuesta correcta si se acepta: %s" % [_lista])
	igual(_mias()[0]["en_curso"], false, "byte a cero, como el de una copia anterior: admite entradas")
	buena.encode_u8(20, 1)
	falso.put_packet(buena)
	comprobar(await esperar_hasta(func() -> bool: return _mias().size() == 1 and _mias()[0]["en_curso"], 2.0),
		"se ve que la partida ya ha empezado: %s" % [_lista])
	falso.close()
	intruso.close()

func prueba_orden_de_direcciones() -> void:
	var casa: int = BusquedaLocal.rango_de("192.168.18.213", "Wi-Fi 2")
	for virtual: Array in [["172.21.32.1", "vEthernet (WSL (Hyper-V firewall))"],
			["192.168.56.1", "Ethernet 3"], ["192.168.137.1", "Conexión de área local* 12"],
			["10.8.0.2", "OpenVPN TAP-Windows6"]]:
		igual(BusquedaLocal.rango_de(virtual[0], virtual[1]), BusquedaLocal.Rango.VIRTUAL, "adaptador " + virtual[1])
	comprobar(casa < BusquedaLocal.Rango.VIRTUAL, "la red de casa va antes que las virtuales")
	for ajena: String in ["8.8.8.8", "172.32.0.1", "fe80:0:0:0:1:2:3:4", "", "192.168.1"]:
		igual(BusquedaLocal.rango_de(ajena), BusquedaLocal.Rango.AJENA, "no es local: " + ajena)
	for ip: String in _red.direcciones_locales():
		comprobar(ip.is_valid_ip_address() and not ip.begins_with("127."), "direccion propia " + ip)
