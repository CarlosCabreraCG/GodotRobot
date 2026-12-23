extends Node
## Maneja una instancia real del juego por orden de la prueba, a traves de un canal TCP local.
## Solo usa las interfaces de CONTRATO.md. Se cierra solo si se pierde el canal.

const VIDA_MAXIMA_MS: int = 150_000

var _conexion: StreamPeerTCP = StreamPeerTCP.new()
var _canal: PacketPeerStream = PacketPeerStream.new()
## Cambios vistos en esta instancia: [milisegundos, estado, poseedor].
var _cambios: Array = []
var _avisos: Array = []
var _resueltas: Array = []
var _golpes: Array = []
var _fin: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Red.partida_iniciada.connect(func() -> void:
		get_tree().change_scene_to_file("res://partida/partida.tscn"))
	Red.conexion_fallida.connect(func(motivo: String) -> void: _fin.append("conexion fallida: " + motivo))
	Red.partida_terminada.connect(func(motivo: String) -> void: _fin.append(motivo))
	Eventos.robot_cambio.connect(func(estado: Tipos.EstadoRobot, poseedor: int) -> void:
		_cambios.append([Time.get_ticks_msec(), estado, poseedor]))
	Eventos.aviso_llamada.connect(func(id: int, _duracion: float) -> void: _avisos.append(id))
	Eventos.llamada_resuelta.connect(func(id: int, resultado: Tipos.ResultadoLlamada) -> void:
		_resueltas.append([id, resultado]))
	Eventos.jugador_golpeado.connect(func(atacante: int, victima: int) -> void:
		_golpes.append([atacante, victima]))
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--control="):
			_conexion.connect_to_host("127.0.0.1", argumento.trim_prefix("--control=").to_int())
	_canal.stream_peer = _conexion

func _process(_delta: float) -> void:
	_conexion.poll()
	var estado: StreamPeerTCP.Status = _conexion.get_status()
	if Time.get_ticks_msec() > VIDA_MAXIMA_MS \
			or estado == StreamPeerTCP.STATUS_NONE or estado == StreamPeerTCP.STATUS_ERROR:
		get_tree().quit()
		return
	while estado == StreamPeerTCP.STATUS_CONNECTED and _canal.get_available_packet_count() > 0:
		var orden: Dictionary = _canal.get_var()
		_canal.put_var(_atender(orden))

func _partida() -> Partida:
	return get_tree().get_first_node_in_group(&"partida") as Partida

func _jugador_local() -> Jugador:
	return _partida().jugadores.get(Red.id_local()) as Jugador

func _atender(orden: Dictionary) -> Dictionary:
	match orden["orden"]:
		"situacion":
			return _situacion()
		"solicitar":
			var ahora: int = Time.get_ticks_msec()
			Red.solicitar(orden["accion"])
			return {"ms": ahora}
		"limpiar":
			for lista: Array in [_cambios, _avisos, _resueltas, _golpes]:
				lista.clear()
		"junto_al_robot":
			return _junto_al_robot(orden["distancia"])
		"alejar":
			return _alejar()
		"subir":
			_jugador_local().global_position.y += orden["metros"]
		"salir":
			Red.salir()
	return {}

func _situacion() -> Dictionary:
	var datos: Dictionary = {
		"id": Red.id_local(), "fin": _fin, "ultimo_motivo": Red.ultimo_motivo,
		"cambios": _cambios, "avisos": _avisos, "resueltas": _resueltas, "golpes": _golpes,
		"en_partida": false, "jugadores": {},
	}
	var partida: Partida = _partida()
	if partida == null or partida.robot == null:
		return datos
	datos["en_partida"] = true
	datos["estado"] = partida.robot.estado
	datos["poseedor"] = partida.robot.poseedor_id
	datos["robot"] = partida.robot.global_position
	for id: int in partida.jugadores:
		var jugador: Jugador = partida.jugadores[id]
		datos["jugadores"][id] = {"posicion": jugador.global_position,
			"cargando": jugador.cargando, "aturdido": jugador.aturdido}
	return datos

## Coloca al jugador local de pie, en un hueco libre junto al robot y mirandolo.
func _junto_al_robot(distancia: float) -> Dictionary:
	var jugador: Jugador = _jugador_local()
	var robot: Vector3 = _partida().robot.global_position
	var espacio: PhysicsDirectSpaceState3D = jugador.get_world_3d().direct_space_state
	var capsula: CapsuleShape3D = CapsuleShape3D.new()
	capsula.radius = Valores.RADIO_JUGADOR
	capsula.height = Valores.ALTURA_JUGADOR
	for giro: int in 16:
		var sitio: Vector3 = robot + Vector3.FORWARD.rotated(Vector3.UP, TAU * giro / 16.0) * distancia
		var rayo: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			sitio + Vector3.UP * 0.5, sitio + Vector3.DOWN * 0.5, Valores.CAPA_MUNDO)
		var suelo: Dictionary = espacio.intersect_ray(rayo)
		if suelo.is_empty():
			continue
		sitio = suelo["position"] + Vector3.UP * 0.05
		var forma: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		forma.shape = capsula
		forma.collision_mask = Valores.CAPA_MUNDO | Valores.CAPA_JUGADORES
		forma.exclude = [jugador.get_rid()]
		forma.transform.origin = sitio + Vector3.UP * (Valores.ALTURA_JUGADOR / 2.0)
		if not espacio.intersect_shape(forma, 1).is_empty():
			continue
		_mover(jugador, sitio, robot)
		return {"posicion": sitio}
	return {"error": "sin hueco libre junto al robot en %s" % robot}

## Lo lleva a la aparicion libre mas lejana del robot.
func _alejar() -> Dictionary:
	var robot: Vector3 = _partida().robot.global_position
	var mejor: Vector3 = robot
	for marca: Node3D in get_tree().get_nodes_in_group(&"aparicion_jugador"):
		var ocupada: bool = _partida().jugadores.values().any(func(otro: Jugador) -> bool:
			return otro != _jugador_local() and otro.global_position.distance_to(marca.global_position) < 2.0)
		if not ocupada and marca.global_position.distance_to(robot) > mejor.distance_to(robot):
			mejor = marca.global_position
	_mover(_jugador_local(), mejor + Vector3.UP * 0.05, robot)
	return {"posicion": mejor, "distancia": mejor.distance_to(robot)}

func _mover(jugador: Jugador, sitio: Vector3, objetivo: Vector3) -> void:
	jugador.global_position = sitio
	jugador.velocity = Vector3.ZERO
	# Giro 0 mira hacia -Z, como cualquier Node3D. El contrato no lo dice de forma expresa.
	jugador.ordenes.giro = atan2(sitio.x - objetivo.x, sitio.z - objetivo.z)
