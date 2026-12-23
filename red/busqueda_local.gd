extends RefCounted
## Busqueda de partidas en la red local por UDP. Una instancia pregunta (buscar) o
## contesta (anunciar). No contiene nombres del equipo ni del usuario.
##
## Los dos mensajes miden TAMANO bytes, enteros en little-endian:
##   pregunta:  "GRB?" + clave u32 + ceros
##   respuesta: "GRB!" + clave u32 + partida u32 + version u32 + puerto u16
##              + jugadores u8 + maximo u8 + en_curso u8 (0 o 1) + ceros
## No cambies lo que ya existe: copias de versiones distintas deben poder reconocerse.
## Lo nuevo va en bytes que eran cero; una copia anterior los ignora.
## Miden lo mismo para que nadie use al anfitrion para amplificar trafico.

const PREGUNTA: String = "GRB?"
const RESPUESTA: String = "GRB!"
const TAMANO: int = 24
const ENTRE_PREGUNTAS_MS: int = 1000
const ENTRE_REVISIONES_DE_RED_MS: int = 5000
## Tolera tres respuestas perdidas seguidas.
const CADUCIDAD_MS: int = 3500
const MAXIMO_PAQUETES_POR_FOTOGRAMA: int = 32
const MAXIMO_PARTIDAS: int = 32
const MAXIMO_DIRECCIONES: int = 8

## Preferencia de una direccion; menor es mejor.
enum Rango { CASA, OFICINA, OTRA_PRIVADA, SIN_ROUTER, VIRTUAL, BUCLE, AJENA }

## Fragmentos de nombres de adaptadores que no llevan a otro PC de la casa.
## El asterisco es de los adaptadores Wi-Fi Direct de Windows.
const NOMBRES_VIRTUALES: PackedStringArray = ["vethernet", "hyper-v", "wsl", "virtual", "vmware",
	"vmnet", "vbox", "docker", "tailscale", "zerotier", "hamachi", "wireguard", "openvpn", "vpn",
	"tap-", "bluetooth", "*"]
## Red propia de VirtualBox: en Windows su adaptador se llama "Ethernet N".
const PREFIJO_VIRTUALBOX: String = "192.168.56."

var _version: int = 0
var _puerto_busqueda: int = 0

# Anfitrion
var _anuncio: PacketPeerUDP = null
var _puerto_partida: int = 0
var _id_partida: int = 0

# Cliente
var _buscando: bool = false
var _clave: int = 0
## Direccion propia -> {"socket": PacketPeerUDP, "rango": Rango}
var _sondas: Dictionary[String, Dictionary] = {}
var _proxima_pregunta: int = 0
var _proxima_revision: int = 0
## Id de partida -> {"direcciones": {ip: {"visto", "rango"}}, "puerto", "jugadores", "maximo", "en_curso", "version"}
var _vistas: Dictionary[int, Dictionary] = {}

# --- Direcciones ---

static func direcciones_locales() -> PackedStringArray:
	var lista: PackedStringArray = []
	for interfaz: Dictionary in _interfaces():
		if interfaz["rango"] != Rango.SIN_ROUTER and interfaz["rango"] != Rango.BUCLE:
			lista.append(interfaz["ip"])
	return lista

## [{"ip", "rango"}], de mas a menos util.
static func _interfaces() -> Array[Dictionary]:
	var por_rango: Array[Array] = []
	por_rango.resize(Rango.AJENA)
	for interfaz: Dictionary in IP.get_local_interfaces():
		for ip: String in interfaz["addresses"]:
			var rango: Rango = rango_de(ip, interfaz["friendly"])
			if rango != Rango.AJENA:
				por_rango[rango].append({"ip": ip, "rango": rango})
	var lista: Array[Dictionary] = []
	for grupo: Array in por_rango:
		lista.append_array(grupo)
	return lista

## AJENA: no es una IPv4 de red local.
static func rango_de(ip: String, adaptador: String = "") -> Rango:
	var partes: PackedStringArray = ip.split(".")
	if partes.size() != 4 or not ip.is_valid_ip_address():
		return Rango.AJENA
	if partes[0] == "127":
		return Rango.BUCLE
	var rango: Rango = Rango.AJENA
	if ip.begins_with("192.168."):
		rango = Rango.CASA
	elif partes[0] == "10":
		rango = Rango.OFICINA
	elif partes[0] == "172" and partes[1].to_int() >= 16 and partes[1].to_int() <= 31:
		rango = Rango.OTRA_PRIVADA
	elif ip.begins_with("169.254."):
		return Rango.SIN_ROUTER
	else:
		return Rango.AJENA
	if ip.begins_with(PREFIJO_VIRTUALBOX):
		return Rango.VIRTUAL
	var nombre: String = adaptador.to_lower()
	for fragmento: String in NOMBRES_VIRTUALES:
		if nombre.contains(fragmento):
			return Rango.VIRTUAL
	return rango

# --- Anfitrion ---

func anunciar(puerto_busqueda: int, puerto_partida: int, version: int) -> Error:
	dejar_de_anunciar()
	var enlace := PacketPeerUDP.new()
	var error := enlace.bind(puerto_busqueda, "0.0.0.0")
	if error != OK:
		return error
	_anuncio = enlace
	_puerto_partida = puerto_partida
	_version = version
	_id_partida = randi()
	return OK

func dejar_de_anunciar() -> void:
	if _anuncio != null:
		_anuncio.close()
		_anuncio = null

func atender_preguntas(jugadores: int, maximo: int, en_curso: bool) -> void:
	if _anuncio == null:
		return
	for i: int in MAXIMO_PAQUETES_POR_FOTOGRAMA:
		if _anuncio.get_available_packet_count() <= 0:
			return
		var paquete := _anuncio.get_packet()
		var ip := _anuncio.get_packet_ip()
		var puerto := _anuncio.get_packet_port()
		# Solo a la red local: una direccion publica podria estar falsificada.
		if not _es_mensaje(paquete, PREGUNTA) or puerto <= 0 or rango_de(ip) == Rango.AJENA:
			continue
		var respuesta := _crear_mensaje(RESPUESTA, paquete.decode_u32(4))
		respuesta.encode_u32(8, _id_partida)
		respuesta.encode_u32(12, _version)
		respuesta.encode_u16(16, _puerto_partida)
		respuesta.encode_u8(18, mini(jugadores, maximo))
		respuesta.encode_u8(19, maximo)
		respuesta.encode_u8(20, 1 if en_curso else 0)
		if _anuncio.set_dest_address(ip, puerto) == OK:
			_anuncio.put_packet(respuesta)

# --- Cliente ---

func buscar(puerto_busqueda: int, version: int) -> Error:
	dejar_de_buscar()
	_puerto_busqueda = puerto_busqueda
	_version = version
	_revisar_sondas()
	if _sondas.is_empty():
		return ERR_UNAVAILABLE
	_buscando = true
	_clave = randi()
	_proxima_pregunta = 0
	return OK

func esta_buscando() -> bool:
	return _buscando

func dejar_de_buscar() -> void:
	for sonda: Dictionary in _sondas.values():
		(sonda["socket"] as PacketPeerUDP).close()
	_sondas.clear()
	_vistas.clear()
	_buscando = false

## Lista actual, en orden de aparicion. Hay que llamarlo en cada fotograma.
func actualizar() -> Array[Dictionary]:
	var ahora := Time.get_ticks_msec()
	# Antes de caducar nada: tras un fotograma largo puede haber respuestas en espera.
	for sonda: Dictionary in _sondas.values():
		_leer_respuestas(sonda, ahora)
	if ahora >= _proxima_revision:
		_revisar_sondas()
	if ahora >= _proxima_pregunta:
		_proxima_pregunta = ahora + ENTRE_PREGUNTAS_MS
		var pregunta := _crear_mensaje(PREGUNTA, _clave)
		for sonda: Dictionary in _sondas.values():
			(sonda["socket"] as PacketPeerUDP).put_packet(pregunta)
	return _listar(ahora)

## Un socket por interfaz: atado a su IP, la difusion sale por ella y no por la principal.
func _revisar_sondas() -> void:
	_proxima_revision = Time.get_ticks_msec() + ENTRE_REVISIONES_DE_RED_MS
	var actuales: Dictionary[String, bool] = {}
	for interfaz: Dictionary in _interfaces():
		var ip: String = interfaz["ip"]
		actuales[ip] = true
		if _sondas.has(ip):
			continue
		var enlace := PacketPeerUDP.new()
		if enlace.bind(0, ip) != OK:
			continue
		var es_bucle: bool = interfaz["rango"] == Rango.BUCLE
		enlace.set_broadcast_enabled(not es_bucle)
		enlace.set_dest_address(ip if es_bucle else "255.255.255.255", _puerto_busqueda)
		_sondas[ip] = {"socket": enlace, "rango": interfaz["rango"]}
	for ip: String in _sondas.keys():
		if not actuales.has(ip):
			(_sondas[ip]["socket"] as PacketPeerUDP).close()
			_sondas.erase(ip)

func _leer_respuestas(sonda: Dictionary, ahora: int) -> void:
	var enlace: PacketPeerUDP = sonda["socket"]
	for i: int in MAXIMO_PAQUETES_POR_FOTOGRAMA:
		if enlace.get_available_packet_count() <= 0:
			return
		var paquete := enlace.get_packet()
		var ip := enlace.get_packet_ip()
		if not _es_mensaje(paquete, RESPUESTA) or paquete.decode_u32(4) != _clave \
				or enlace.get_packet_port() != _puerto_busqueda or rango_de(ip) == Rango.AJENA:
			continue
		var puerto := paquete.decode_u16(16)
		var jugadores := paquete.decode_u8(18)
		var maximo := paquete.decode_u8(19)
		if puerto == 0 or jugadores == 0 or jugadores > maximo:
			continue
		var id := paquete.decode_u32(8)
		if not _vistas.has(id):
			if _vistas.size() >= MAXIMO_PARTIDAS:
				continue
			_vistas[id] = {"direcciones": {}}
		var vista: Dictionary = _vistas[id]
		var direcciones: Dictionary = vista["direcciones"]
		if not direcciones.has(ip) and direcciones.size() >= MAXIMO_DIRECCIONES:
			continue
		direcciones[ip] = {"visto": ahora, "rango": sonda["rango"]}
		vista["puerto"] = puerto
		vista["jugadores"] = jugadores
		vista["maximo"] = maximo
		vista["en_curso"] = paquete.decode_u8(20) != 0
		vista["version"] = paquete.decode_u32(12)

func _listar(ahora: int) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for id: int in _vistas.keys():
		var vista: Dictionary = _vistas[id]
		var direcciones: Dictionary = vista["direcciones"]
		var mejor := ""
		for ip: String in direcciones.keys():
			if ahora - direcciones[ip]["visto"] > CADUCIDAD_MS:
				direcciones.erase(ip)
			elif mejor.is_empty() or direcciones[ip]["rango"] < direcciones[mejor]["rango"]:
				mejor = ip
		if mejor.is_empty():
			_vistas.erase(id)
			continue
		lista.append({
			"direccion": mejor, "puerto": vista["puerto"], "jugadores": vista["jugadores"],
			"maximo": vista["maximo"], "en_curso": vista["en_curso"],
			"compatible": vista["version"] == _version,
		})
	return lista

# --- Mensajes ---

static func _crear_mensaje(tipo: String, clave: int) -> PackedByteArray:
	var mensaje := tipo.to_ascii_buffer()
	mensaje.resize(TAMANO)
	mensaje.encode_u32(4, clave)
	return mensaje

static func _es_mensaje(paquete: PackedByteArray, tipo: String) -> bool:
	return paquete.size() == TAMANO and paquete.slice(0, 4) == tipo.to_ascii_buffer()
