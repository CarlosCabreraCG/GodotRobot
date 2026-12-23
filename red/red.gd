extends Node
## Autoload "Red". Conexion, solicitudes, eventos y estados.
## Interfaz publica: ver compartido/CONTRATO.md.
## El anfitrion retransmite todo: los clientes nunca se hablan entre si.

signal partida_iniciada
signal conexion_fallida(motivo: String)
signal partida_terminada(motivo: String)
## Solo en el anfitrion.
signal jugador_listo(id: int)
## Solo en el anfitrion y solo para quien ya se anuncio con jugador_listo.
signal jugador_salio(id: int)
## Solo en el anfitrion.
signal solicitud_recibida(id: int, accion: Tipos.Accion)
signal evento_recibido(nombre: StringName, datos: Dictionary)
signal estado_jugador_recibido(id: int, estado: Dictionary)
signal estado_robot_recibido(estado: Dictionary)
## Lista completa de partidas de la red local, cada vez que cambia.
signal partidas_encontradas(partidas: Array[Dictionary])

## DESCONECTADO dura un instante: el cliente que pierde la partida conserva su
## papel mientras Partida cambia de escena, y luego pasa a LOCAL.
enum _Modo { LOCAL, ANFITRION, CONECTANDO, CLIENTE, DESCONECTADO }

## Por que el anfitrion no admite a alguien. Viaja por la red: no reordenar.
enum _Rechazo { LLENA, EMPEZADA }

const Transporte := preload("res://red/transporte_enet.gd")
const BusquedaLocal := preload("res://red/busqueda_local.gd")
const ID_ANFITRION: int = 1
const LIMITE_CONEXION_MS: int = 8000
const FOTOGRAMAS_DESCONECTADO: int = 2
## Tiempo para que llegue el aviso de rechazo antes de cortar.
const ESPERA_RECHAZO: float = 1.0
## Entre jugadores listos: cada cuanto se avisa de que se sigue ahi y cuanto silencio
## se tolera. Un tiron de 3-4 s no debe expulsar a nadie.
const ENTRE_LATIDOS: float = 0.5
const SILENCIO_MAXIMO: float = 6.0
## Lo mas que cuenta un fotograma como silencio: un tiron propio no es culpa del otro.
const SILENCIO_POR_FOTOGRAMA: float = 0.25
## Tres latidos perdidos: aun no se le expulsa, pero no puede ganar ni sostener nada.
const SILENCIO_SIN_RESPUESTA: float = 1.6
## Saludo previo a cualquier llamada remota: estas letras y la version en u32. No lo
## cambies: es lo que permite a copias de versiones distintas entenderse.
const SALUDO: String = "GRV:"
const CANAL_JUGADORES: int = 1
const CANAL_ROBOT: int = 2
const CANAL_LATIDO: int = 3

## Motivo del ultimo fin de partida, para mostrarlo en el menu.
var ultimo_motivo: String = ""
## Retardo simulado de ida, en milisegundos, de lo que envia esta instancia.
var latencia_ms: int = 0

## Solo los cambian las pruebas.
var puerto_busqueda: int = Valores.PUERTO_BUSQUEDA
var version_juego: int = Valores.VERSION_JUEGO

var _busqueda := BusquedaLocal.new()
var _partidas: Array[Dictionary] = []
var _modo: _Modo = _Modo.LOCAL
var _transporte := Transporte.new()
var _id: int = ID_ANFITRION
var _listo: bool = false
var _saliendo: bool = false
## Solo en el cliente: la partida acabo antes de que Partida pudiera escucharlo.
var _fin_pendiente: String = ""
var _inicio_conexion: int = 0
var _fotograma_desconexion: int = 0
## Conjuntos de ids, solo en el anfitrion.
var _aceptados: Dictionary[int, bool] = {}
var _listos: Dictionary[int, bool] = {}
var _entradas: bool = true
## Clientes listos antes que el anfitrion, en orden de llegada.
var _pendientes: Array[int] = []
## Segundos sin noticias de cada extremo. El anfitrion cuenta desde que anuncia al
## jugador; el cliente, desde el primer latido, porque el anfitrion puede estar cargando.
var _silencio: Dictionary[int, float] = {}
var _proximo_latido: float = 0.0
var _momento_anterior: int = 0
var _secuencia_jugador: int = 0
var _secuencia_robot: int = 0
var _ultima_jugador: Dictionary[int, int] = {}
var _ultima_robot: int = 0
## Mensajes retrasados: [momento_ms, id, metodo, argumentos], en orden de envio.
var _cola: Array[Array] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var api := multiplayer as SceneMultiplayer
	api.server_relay = false
	api.auth_callback = _al_recibir_saludo
	api.peer_authenticating.connect(_saludar)
	multiplayer.peer_connected.connect(_al_conectarse)
	multiplayer.peer_disconnected.connect(_al_desconectarse)
	multiplayer.connection_failed.connect(_fallar_conexion)
	multiplayer.server_disconnected.connect(_al_perder_anfitrion)
	_procesar_argumentos()

func _exit_tree() -> void:
	_cerrar()
	detener_busqueda()

func _process(_delta: float) -> void:
	var ahora := Time.get_ticks_msec()
	# Tiempo real: delta cambia con --fixed-fps y con Engine.time_scale.
	var transcurrido := (ahora - _momento_anterior) / 1000.0
	_momento_anterior = ahora
	while not _cola.is_empty() and _cola[0][0] <= ahora:
		var mensaje: Array = _cola.pop_front()
		_enviar_ya(mensaje[1], mensaje[2], mensaje[3])
	if _modo == _Modo.ANFITRION:
		_busqueda.atender_preguntas(_aceptados.size() + 1, Valores.MAXIMO_JUGADORES, not _entradas)
	elif _busqueda.esta_buscando():
		_publicar_partidas(_busqueda.actualizar())
	_vigilar_latidos(transcurrido)
	if _modo == _Modo.CONECTANDO and ahora - _inicio_conexion >= LIMITE_CONEXION_MS:
		_fallar_conexion()
	elif _modo == _Modo.DESCONECTADO \
			and Engine.get_process_frames() - _fotograma_desconexion > FOTOGRAMAS_DESCONECTADO:
		_modo = _Modo.LOCAL
		_id = ID_ANFITRION

# --- Interfaz publica ---

func es_anfitrion() -> bool:
	return _modo == _Modo.LOCAL or _modo == _Modo.ANFITRION

func id_local() -> int:
	return _id

func crear_partida(puerto: int = Valores.PUERTO) -> Error:
	if _hay_sesion():
		return ERR_ALREADY_IN_USE
	var par := _transporte.crear_servidor(puerto, Valores.MAXIMO_JUGADORES - 1)
	if par == null:
		conexion_fallida.emit(_transporte.motivo_error)
		return ERR_CANT_CREATE
	_iniciar_sesion(_Modo.ANFITRION, par)
	if _busqueda.anunciar(puerto_busqueda, puerto, version_juego) != OK:
		push_warning("Red: puerto de busqueda %d ocupado; solo se podra entrar por IP." % puerto_busqueda)
	partida_iniciada.emit()
	return OK

## OK significa que el intento empezo; el resultado llega con partida_iniciada
## o conexion_fallida.
func unirse(direccion: String, puerto: int = Valores.PUERTO) -> Error:
	if _hay_sesion():
		return ERR_ALREADY_IN_USE
	var par := _transporte.crear_cliente(direccion, puerto)
	if par == null:
		conexion_fallida.emit(_transporte.motivo_error)
		return ERR_CANT_CONNECT
	_iniciar_sesion(_Modo.CONECTANDO, par)
	return OK

## Tambien cancela un intento de conexion.
func salir() -> void:
	_terminar("")

## Cada partida nueva empieza admitiendo entradas. Al cerrarlas tambien se despide a
## quien estaba entrando y aun no figuraba como listo: asi, mientras esten cerradas,
## nunca se emite jugador_listo y nadie queda a medias.
func permitir_entradas(permitir: bool) -> void:
	if not _exigir_anfitrion("permitir_entradas"):
		return
	_entradas = permitir
	if permitir:
		return
	for id: int in _aceptados.keys():
		if not _listos.has(id):
			_aceptados.erase(id)
			_pendientes.erase(id)
			_rechazar(id, _Rechazo.EMPEZADA)

## Pregunta cada segundo hasta detener_busqueda(), crear_partida() o unirse().
func buscar_partidas() -> Error:
	if _hay_sesion():
		return ERR_ALREADY_IN_USE
	if _busqueda.esta_buscando():
		return OK
	var error := _busqueda.buscar(puerto_busqueda, version_juego)
	# Retira de la pantalla lo que quedara de una busqueda anterior.
	_publicar_partidas([])
	return error

## No emite nada: la ultima lista queda como estaba.
func detener_busqueda() -> void:
	_busqueda.dejar_de_buscar()

func direcciones_locales() -> PackedStringArray:
	return BusquedaLocal.direcciones_locales()

## Solo anfitrion: false si ese jugador lleva un momento sin dar senales.
func responde(id: int) -> bool:
	return _silencio.get(id, 0.0) < SILENCIO_SIN_RESPUESTA

func avisar_listo() -> void:
	match _modo:
		_Modo.LOCAL:
			jugador_listo.emit(ID_ANFITRION)
		_Modo.ANFITRION:
			if _listo:
				return
			_listo = true
			jugador_listo.emit(ID_ANFITRION)
			while _modo == _Modo.ANFITRION and not _pendientes.is_empty():
				_anunciar(_pendientes.pop_front())
		_Modo.CLIENTE:
			if _listo:
				return
			_listo = true
			if _fin_pendiente.is_empty():
				_enviar(ID_ANFITRION, &"_rpc_listo", [])
			else:
				_terminar.call_deferred(_fin_pendiente)

func solicitar(accion: Tipos.Accion) -> void:
	if es_anfitrion():
		if _puede_recibir():
			solicitud_recibida.emit(ID_ANFITRION, accion)
	elif _puede_recibir():
		_enviar(ID_ANFITRION, &"_rpc_solicitar", [accion])

func difundir_evento(nombre: StringName, datos: Dictionary) -> void:
	if not _exigir_anfitrion("difundir_evento"):
		return
	# Primero a los demas: si al recibirlo aqui se difunde otro, llegan en orden.
	for id: int in _listos:
		_enviar(id, &"_rpc_evento", [nombre, datos])
	if _puede_recibir():
		evento_recibido.emit(nombre, datos)

func enviar_evento_a(id: int, nombre: StringName, datos: Dictionary) -> void:
	if not _exigir_anfitrion("enviar_evento_a"):
		return
	if id == ID_ANFITRION:
		if _puede_recibir():
			evento_recibido.emit(nombre, datos)
	elif _listos.has(id):
		_enviar(id, &"_rpc_evento", [nombre, datos])

func enviar_estado_jugador(estado: Dictionary) -> void:
	if not _puede_recibir():
		return
	_secuencia_jugador += 1
	if _modo == _Modo.CLIENTE:
		_enviar(ID_ANFITRION, &"_rpc_estado_propio", [_secuencia_jugador, estado])
	else:
		_repartir_estado(ID_ANFITRION, _secuencia_jugador, estado)

func enviar_estado_robot(estado: Dictionary) -> void:
	if not _exigir_anfitrion("enviar_estado_robot"):
		return
	_secuencia_robot += 1
	for id: int in _listos:
		_enviar(id, &"_rpc_estado_robot", [_secuencia_robot, estado])

# --- Llamadas remotas: en ambos sentidos ---

@rpc("any_peer", "call_remote", "unreliable", CANAL_LATIDO)
func _rpc_latido() -> void:
	var id := multiplayer.get_remote_sender_id()
	if _listos.has(id) or (_modo == _Modo.CLIENTE and id == ID_ANFITRION):
		_silencio[id] = 0.0

# --- Llamadas remotas: de cliente a anfitrion ---

@rpc("any_peer", "call_remote", "reliable")
func _rpc_listo() -> void:
	var id := multiplayer.get_remote_sender_id()
	if _modo != _Modo.ANFITRION or not _aceptados.has(id) \
			or _listos.has(id) or _pendientes.has(id):
		return
	if _listo:
		_anunciar(id)
	else:
		_pendientes.append(id)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_solicitar(accion: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if _modo == _Modo.ANFITRION and _listos.has(id) and Tipos.Accion.values().has(accion):
		solicitud_recibida.emit(id, accion as Tipos.Accion)

@rpc("any_peer", "call_remote", "unreliable", CANAL_JUGADORES)
func _rpc_estado_propio(secuencia: int, estado: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if _modo != _Modo.ANFITRION or not _listos.has(id) or not _es_reciente(id, secuencia):
		return
	_repartir_estado(id, secuencia, estado)
	estado_jugador_recibido.emit(id, estado)

# --- Llamadas remotas: de anfitrion a cliente ---

@rpc("authority", "call_remote", "reliable")
func _rpc_bienvenida() -> void:
	if _modo != _Modo.CONECTANDO:
		return
	_modo = _Modo.CLIENTE
	partida_iniciada.emit()

@rpc("authority", "call_remote", "reliable")
func _rpc_rechazo(causa: int) -> void:
	var motivo := "La partida ya ha empezado"
	if causa == _Rechazo.LLENA:
		motivo = "La partida está llena (máximo %d jugadores)." % Valores.MAXIMO_JUGADORES
	if _modo == _Modo.CONECTANDO:
		_fallar_conexion(motivo)
	elif _modo == _Modo.CLIENTE:
		_perder_partida(motivo)

@rpc("authority", "call_remote", "reliable")
func _rpc_evento(nombre: StringName, datos: Dictionary) -> void:
	if _modo == _Modo.CLIENTE and _listo:
		evento_recibido.emit(nombre, datos)

@rpc("authority", "call_remote", "unreliable", CANAL_JUGADORES)
func _rpc_estado_jugador(id: int, secuencia: int, estado: Dictionary) -> void:
	if _modo == _Modo.CLIENTE and _listo and _es_reciente(id, secuencia):
		estado_jugador_recibido.emit(id, estado)

@rpc("authority", "call_remote", "unreliable", CANAL_ROBOT)
func _rpc_estado_robot(secuencia: int, estado: Dictionary) -> void:
	if _modo == _Modo.CLIENTE and _listo and secuencia > _ultima_robot:
		_ultima_robot = secuencia
		estado_robot_recibido.emit(estado)

# --- Conexiones ---

## Los dos extremos se saludan a la vez. Si las versiones difieren nadie completa la
## conexion: el cliente explica el motivo y se va, o el anfitrion lo corta a los 3 s.
func _saludar(id: int) -> void:
	var saludo := SALUDO.to_ascii_buffer()
	saludo.resize(8)
	saludo.encode_u32(4, version_juego)
	(multiplayer as SceneMultiplayer).send_auth(id, saludo)

func _al_recibir_saludo(id: int, datos: PackedByteArray) -> void:
	if datos.size() != 8 or datos.slice(0, 4) != SALUDO.to_ascii_buffer():
		return
	var version := datos.decode_u32(4)
	if version == version_juego:
		(multiplayer as SceneMultiplayer).complete_auth(id)
	elif _modo == _Modo.CONECTANDO:
		var consejo := "Actualiza tu copia del juego." if version > version_juego \
			else "El anfitrión debe actualizar la suya."
		_fallar_conexion.call_deferred("No se puede entrar: tu versión del juego (%d) no es la del anfitrión (%d). %s" % [
			version_juego, version, consejo])

func _publicar_partidas(partidas: Array[Dictionary]) -> void:
	if partidas != _partidas:
		_partidas = partidas
		partidas_encontradas.emit(partidas.duplicate(true))

func _al_conectarse(id: int) -> void:
	_transporte.preparar_conexion(multiplayer.multiplayer_peer, id)
	if _modo != _Modo.ANFITRION:
		_id = multiplayer.get_unique_id()
		return
	if not _entradas:
		_rechazar(id, _Rechazo.EMPEZADA)
	elif _aceptados.size() >= Valores.MAXIMO_JUGADORES - 1:
		_rechazar(id, _Rechazo.LLENA)
	else:
		_aceptados[id] = true
		_rpc_bienvenida.rpc_id(id)

## El cliente se va al recibir la causa; si no lo hace, se le corta.
func _rechazar(id: int, causa: _Rechazo) -> void:
	if not multiplayer.get_peers().has(id):
		return
	_rpc_rechazo.rpc_id(id, causa)
	var par := multiplayer.multiplayer_peer
	await get_tree().create_timer(ESPERA_RECHAZO).timeout
	if multiplayer.multiplayer_peer == par and multiplayer.get_peers().has(id):
		par.disconnect_peer(id)

## Solo entre quienes ya estan listos: cargar la partida puede congelar mas tiempo.
func _vigilar_latidos(transcurrido: float) -> void:
	if not _listo or not _fin_pendiente.is_empty() or not _hay_sesion():
		return
	_proximo_latido -= transcurrido
	if _proximo_latido <= 0.0:
		_proximo_latido = ENTRE_LATIDOS
		var destinos: Array[int] = [ID_ANFITRION]
		if _modo == _Modo.ANFITRION:
			destinos = _listos.keys()
		for id: int in destinos:
			_enviar_ya(id, &"_rpc_latido", [])
	for id: int in _silencio.keys():
		# Al irse uno, quien lo atiende puede cerrar la partida y vaciar la lista.
		if not _silencio.has(id):
			continue
		_silencio[id] += minf(transcurrido, SILENCIO_POR_FOTOGRAMA)
		if _silencio[id] < SILENCIO_MAXIMO:
			continue
		if _modo == _Modo.CLIENTE:
			_al_perder_anfitrion()
			return
		(multiplayer as SceneMultiplayer).disconnect_peer(id)
		_al_desconectarse(id)

func _al_desconectarse(id: int) -> void:
	if _modo != _Modo.ANFITRION:
		return
	_aceptados.erase(id)
	_pendientes.erase(id)
	_ultima_jugador.erase(id)
	_silencio.erase(id)
	if _listos.erase(id):
		jugador_salio.emit(id)

func _al_perder_anfitrion() -> void:
	if _modo == _Modo.CONECTANDO:
		_fallar_conexion()
	elif _modo == _Modo.CLIENTE:
		_perder_partida("La partida ha terminado: el anfitrión la cerró o se perdió la conexión con él.")

## Antes de avisar_listo() la escena Partida aun no atiende partida_terminada, y se
## quedaria abierta sin nadie al otro lado. En ese caso se le dice en cuanto avise.
func _perder_partida(motivo: String) -> void:
	if _listo:
		_terminar(motivo)
	elif _fin_pendiente.is_empty():
		_fin_pendiente = motivo

func _fallar_conexion(motivo: String = "No se pudo conectar con la partida. Comprueba la dirección y que el anfitrión la haya creado.") -> void:
	if _modo != _Modo.CONECTANDO:
		return
	_cerrar()
	conexion_fallida.emit(motivo)

func _hay_sesion() -> bool:
	return _modo in [_Modo.ANFITRION, _Modo.CONECTANDO, _Modo.CLIENTE]

func _iniciar_sesion(modo: _Modo, par: MultiplayerPeer) -> void:
	_cerrar()
	detener_busqueda()
	ultimo_motivo = ""
	multiplayer.multiplayer_peer = par
	_modo = modo
	_inicio_conexion = Time.get_ticks_msec()

func _terminar(motivo: String) -> void:
	# Quien atiende partida_terminada puede volver a llamar a salir().
	if _saliendo:
		return
	_saliendo = true
	var era_cliente := _modo == _Modo.CLIENTE
	var id_anterior := _id
	_cerrar()
	if era_cliente:
		_modo = _Modo.DESCONECTADO
		_id = id_anterior
		_fotograma_desconexion = Engine.get_process_frames()
	partida_terminada.emit(motivo)
	_saliendo = false

func _cerrar() -> void:
	_busqueda.dejar_de_anunciar()
	var par := multiplayer.multiplayer_peer
	if _hay_sesion() and par != null:
		# Se retira antes de cerrarlo para no recibir sus avisos de desconexion.
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		par.close()
	_modo = _Modo.LOCAL
	_id = ID_ANFITRION
	_listo = false
	_fin_pendiente = ""
	_entradas = true
	_aceptados.clear()
	_listos.clear()
	_pendientes.clear()
	_silencio.clear()
	_cola.clear()
	_secuencia_jugador = 0
	_secuencia_robot = 0
	_ultima_jugador.clear()
	_ultima_robot = 0

# --- Envio ---

## Desde aqui el cliente recibe eventos, empezando por los de este anuncio.
func _anunciar(id: int) -> void:
	_listos[id] = true
	_silencio[id] = 0.0
	jugador_listo.emit(id)

func _repartir_estado(origen: int, secuencia: int, estado: Dictionary) -> void:
	for id: int in _listos:
		if id != origen:
			_enviar(id, &"_rpc_estado_jugador", [origen, secuencia, estado])

func _es_reciente(id: int, secuencia: int) -> bool:
	if secuencia <= _ultima_jugador.get(id, 0):
		return false
	_ultima_jugador[id] = secuencia
	return true

## En local no hay a quien esperar; en una partida, solo tras avisar_listo().
func _puede_recibir() -> bool:
	return _modo == _Modo.LOCAL or (_listo and _hay_sesion())

func _exigir_anfitrion(metodo: String) -> bool:
	if es_anfitrion():
		return true
	if _modo != _Modo.DESCONECTADO:
		push_warning("Red.%s: solo puede usarlo el anfitrion." % metodo)
	return false

func _enviar(id: int, metodo: StringName, argumentos: Array) -> void:
	if latencia_ms <= 0 and _cola.is_empty():
		_enviar_ya(id, metodo, argumentos)
		return
	# Copia: quien envia puede modificar el diccionario antes de que salga.
	_cola.append([Time.get_ticks_msec() + latencia_ms, id, metodo, argumentos.duplicate(true)])

func _enviar_ya(id: int, metodo: StringName, argumentos: Array) -> void:
	if multiplayer.get_peers().has(id):
		callv(&"rpc_id", [id, metodo] + argumentos)

# --- Linea de comandos ---

func _procesar_argumentos() -> void:
	var anfitrion := false
	var direccion := ""
	var puerto := Valores.PUERTO
	for argumento: String in OS.get_cmdline_user_args():
		var valor := argumento.get_slice("=", 1) if argumento.contains("=") else ""
		match argumento.get_slice("=", 0):
			"--anfitrion":
				anfitrion = true
			"--unirse":
				direccion = valor
				if valor.is_empty():
					push_error("Red: falta la IP en --unirse=IP.")
			"--puerto":
				# Un valor no numerico da 0, que el transporte rechaza con un mensaje.
				puerto = valor.to_int() if valor.is_valid_int() else 0
			"--puerto-busqueda":
				if valor.is_valid_int() and valor.to_int() in range(1, 65536):
					puerto_busqueda = valor.to_int()
				else:
					push_error("Red: --puerto-busqueda=N necesita un numero entre 1 y 65535.")
			"--latencia":
				if valor.is_valid_int() and valor.to_int() >= 0:
					latencia_ms = valor.to_int()
				else:
					push_error("Red: --latencia=MS necesita un numero de milisegundos.")
	if not anfitrion and direccion.is_empty():
		return
	if anfitrion and not direccion.is_empty():
		push_error("Red: usa --anfitrion o --unirse=IP, no ambos.")
		return
	await get_tree().process_frame
	var escena := get_tree().current_scene
	if escena != null and not escena.is_node_ready():
		await escena.ready
	if anfitrion:
		crear_partida(puerto)
	else:
		unirse(direccion, puerto)
