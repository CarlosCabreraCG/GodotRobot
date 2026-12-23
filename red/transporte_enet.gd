extends RefCounted
## Unico archivo que conoce ENet. Para otro transporte (Steam, F5), crea uno con
## estos mismos metodos y cambia la constante Transporte de red.gd.

## Plazas de sobra para poder avisar "partida llena" antes de desconectar.
const PLAZAS_DE_AVISO: int = 4
## Milisegundos sin respuesta antes de dar por perdida una conexion. ENet solo lo mira
## en cada reintento, cada vez mas espaciados, y puede tardar el doble. Entre jugadores
## listos manda el latido de red.gd; esto cubre a quien aun esta cargando.
const ESPERA_MINIMA_MS: int = 8000
const ESPERA_MAXIMA_MS: int = 15000

## Texto comprensible del ultimo error.
var motivo_error: String = ""

## Devuelve null si falla y deja la causa en motivo_error.
func crear_servidor(puerto: int, maximo_clientes: int) -> MultiplayerPeer:
	if not _puerto_valido(puerto):
		return null
	var par := ENetMultiplayerPeer.new()
	if par.create_server(puerto, maximo_clientes + PLAZAS_DE_AVISO) != OK:
		motivo_error = "No se pudo crear la partida: el puerto %d ya está en uso o no está disponible. Cierra la otra partida e inténtalo de nuevo." % puerto
		return null
	return par

## Solo admite IP o "localhost": no consulta nombres en internet.
func crear_cliente(direccion: String, puerto: int) -> MultiplayerPeer:
	var ip := direccion.strip_edges()
	if ip.to_lower() == "localhost":
		ip = "127.0.0.1"
	if ip.is_empty():
		motivo_error = "Escribe la dirección IP del anfitrión."
		return null
	if not ip.is_valid_ip_address():
		motivo_error = "La dirección \"%s\" no es válida. Debe ser una IP, por ejemplo 192.168.1.20." % ip
		return null
	if not _puerto_valido(puerto):
		return null
	var par := ENetMultiplayerPeer.new()
	if par.create_client(ip, puerto) != OK:
		motivo_error = "No se pudo iniciar la conexión con %s. Revisa la dirección y tu red." % ip
		return null
	return par

## Se llama al conectarse cada extremo.
func preparar_conexion(par: MultiplayerPeer, id: int) -> void:
	var conexion := (par as ENetMultiplayerPeer).get_peer(id)
	if conexion != null:
		conexion.set_timeout(0, ESPERA_MINIMA_MS, ESPERA_MAXIMA_MS)

func _puerto_valido(puerto: int) -> bool:
	if puerto >= 1 and puerto <= 65535:
		return true
	motivo_error = "El puerto %d no es válido. Debe estar entre 1 y 65535." % puerto
	return false
