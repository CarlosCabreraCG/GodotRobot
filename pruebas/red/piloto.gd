extends Node
## Maneja una instancia real del juego por orden de la prueba, a traves de un canal TCP local.
## Solo usa las interfaces de CONTRATO.md, salvo para adelantar el reloj de la ronda.
## Se cierra solo si se pierde el canal.

const VIDA_MAXIMA_MS: int = 150_000

var _conexion: StreamPeerTCP = StreamPeerTCP.new()
var _canal: PacketPeerStream = PacketPeerStream.new()
## Cambios vistos en esta instancia: [milisegundos, estado, poseedor].
var _cambios: Array = []
var _avisos: Array = []
var _resueltas: Array = []
var _golpes: Array = []
var _fin: Array = []
## Todo lo que anuncia Eventos en esta instancia y en el mismo orden: [senal, datos...].
var _historial: Array = []
## Segundos de juego de cada elemento de _historial.
var _momentos: PackedFloat64Array = []
var _reloj: float = 0.0
## Lo ultimo anunciado de la ronda.
var _ronda: Dictionary = {"fase": -1, "numero": -1, "tiempo": 0, "ocupantes": [], "salidas": [],
	"escape": [], "ultimo_escape": Tipos.NADIE, "puntos": {}}
## Recorrido pendiente del jugador local, a su velocidad.
var _camino: PackedVector3Array = []
## Aparte de la posicion del jugador, que la gravedad corrige en cada paso.
var _guia: Vector3 = Vector3.ZERO
## Lo que solicita en cuanto lo golpean, o -1.
var _al_ser_golpeado: int = -1
var _dejar_palanca_en: float = INF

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
		_golpes.append([atacante, victima])
		if victima == Red.id_local() and _al_ser_golpeado >= 0:
			Red.solicitar(_al_ser_golpeado as Tipos.Accion)
			_al_ser_golpeado = -1)
	_escuchar_ronda()
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--control="):
			_conexion.connect_to_host("127.0.0.1", argumento.trim_prefix("--control=").to_int())
	_canal.stream_peer = _conexion

func _escuchar_ronda() -> void:
	Eventos.robot_cambio.connect(func(estado: Tipos.EstadoRobot, poseedor: int) -> void:
		_anotar(["robot", estado, poseedor]))
	Eventos.aviso_llamada.connect(func(id: int, duracion: float) -> void: _anotar(["aviso", id, duracion]))
	Eventos.llamada_resuelta.connect(func(id: int, resultado: Tipos.ResultadoLlamada) -> void:
		_anotar(["llamada", id, resultado]))
	Eventos.jugador_golpeado.connect(func(atacante: int, victima: int) -> void:
		_anotar(["golpe", atacante, victima]))
	Eventos.jugadores_cambio.connect(func(lista: Array[Dictionary]) -> void: _anotar(["jugadores", lista]))
	Eventos.fase_cambio.connect(func(fase: Tipos.FaseRonda, numero: int) -> void:
		_ronda["fase"] = fase
		_ronda["numero"] = numero
		_ronda["escape"] = []
		if fase == Tipos.FaseRonda.PREPARACION:
			_ronda["ultimo_escape"] = Tipos.NADIE
		_anotar(["fase", fase, numero]))
	Eventos.tiempo_cambio.connect(func(segundos: int) -> void:
		_ronda["tiempo"] = segundos
		_anotar(["tiempo", segundos]))
	Eventos.palancas_cambio.connect(func(ocupantes: Array[int]) -> void:
		_ronda["ocupantes"] = Array(ocupantes)
		_anotar(["palancas", ocupantes]))
	Eventos.salidas_cambio.connect(func(salidas: Array[Dictionary]) -> void:
		_ronda["salidas"] = Array(salidas)
		_anotar(["salidas", salidas]))
	Eventos.escape_iniciado.connect(func(id: int, numero: int, duracion: float) -> void:
		_ronda["escape"] = [id, numero]
		_ronda["ultimo_escape"] = id
		_anotar(["escape", id, numero, duracion]))
	Eventos.escape_cancelado.connect(func() -> void:
		_ronda["escape"] = []
		_anotar(["cancelado"]))
	Eventos.ronda_terminada.connect(
			func(fin: Tipos.FinRonda, id: int, ganados: Dictionary, totales: Dictionary) -> void:
		_ronda["puntos"] = totales
		_anotar(["fin", fin, id, ganados, totales]))
	Eventos.partida_acabada.connect(func(orden: Array[int], totales: Dictionary) -> void:
		_ronda["puntos"] = totales
		_anotar(["acabada", orden, totales]))

func _anotar(suceso: Array) -> void:
	# Copia en Array sin tipo, para que se pueda comparar tras viajar por el canal.
	_historial.append(suceso.map(func(dato: Variant) -> Variant:
		return Array(dato.duplicate(true), TYPE_NIL, "", null) if dato is Array else dato))
	_momentos.append(_reloj)

func _physics_process(delta: float) -> void:
	_reloj += delta
	if _reloj >= _dejar_palanca_en:
		_dejar_palanca_en = INF
		Red.solicitar(Tipos.Accion.PALANCA_DEJAR)
	if _camino.is_empty():
		return
	var jugador: Jugador = _jugador_local()
	if jugador == null:
		_camino.clear()
		return
	var resto: float = Valores.VELOCIDAD_JUGADOR * delta
	while resto > 0.0 and not _camino.is_empty():
		var hasta: float = _guia.distance_to(_camino[0])
		_guia = _guia.move_toward(_camino[0], resto)
		resto -= hasta
		if resto >= 0.0:
			_camino.remove_at(0)
	jugador.global_position = _guia
	jugador.velocity = Vector3.ZERO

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
			for lista: Array in [_cambios, _avisos, _resueltas, _golpes, _historial]:
				lista.clear()
			_momentos.clear()
		"junto_al_robot":
			return _junto_al_robot(orden["distancia"])
		"alejar":
			return _alejar()
		"subir":
			_jugador_local().global_position.y += orden["metros"]
		"pid":
			return {"pid": OS.get_process_id()}
		"historial":
			return {"sucesos": _historial, "momentos": _momentos}
		"ritmo":
			# Mas pasos por segundo real, y cada uno sigue siendo de 1/60 s de juego.
			Engine.time_scale = orden["factor"]
			Engine.physics_ticks_per_second = int(60 * orden["factor"])
			Engine.max_physics_steps_per_frame = int(8 * orden["factor"])
		"empezar":
			return {"bien": _partida().empezar_partida()}
		"volver_a_sala":
			_partida().volver_a_sala()
		"adelantar":
			_partida()._ronda._reglas.tiempo = orden["segundos"]
		"junto_a":
			return _junto_a((_partida().jugadores[orden["id"]] as Jugador).global_position, orden["distancia"])
		"a_palanca":
			return _a_palanca(orden["cual"], orden.get("fuera", 0.8), orden.get("lado", 0.0))
		"a_salida":
			return _a_salida(orden["numero"], orden.get("lado", 0.0))
		"guiar":
			return _guiar(orden["numero"])
		"palanca_un_rato":
			Red.solicitar(Tipos.Accion.PALANCA_USAR)
			_dejar_palanca_en = _reloj + orden["segundos"]
		"al_ser_golpeado":
			_al_ser_golpeado = orden["accion"]
		"medir":
			return _medir()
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
	datos["ronda"] = _ronda
	datos["guiando"] = not _camino.is_empty()
	datos["encerrado"] = _encerrado()
	for id: int in partida.jugadores:
		var jugador: Jugador = partida.jugadores[id]
		datos["jugadores"][id] = {"posicion": jugador.global_position,
			"cargando": jugador.cargando, "aturdido": jugador.aturdido}
	return datos

## Si la jaula corta el paso hasta la aparicion del robot en esta instancia.
func _encerrado() -> bool:
	var centro: Vector3 = (get_tree().get_first_node_in_group(&"aparicion_robot") as Node3D).global_position
	var rayo: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		centro + Vector3(0.0, 1.0, 2.5), centro + Vector3.UP, Valores.CAPA_MUNDO)
	return not _partida().get_world_3d().direct_space_state.intersect_ray(rayo).is_empty()

func _junto_al_robot(distancia: float) -> Dictionary:
	return _junto_a(_partida().robot.global_position, distancia)

## "fuera" es la distancia a la palanca hacia el mapa; negativa, al otro lado de su muro.
func _a_palanca(cual: int, fuera: float, lado: float) -> Dictionary:
	var palanca: Node3D = get_tree().get_first_node_in_group(&"boveda").palancas()[cual]
	var sitio: Vector3 = palanca.global_position + palanca.global_basis * Vector3(lado, 0.05, -fuera)
	_mover(_jugador_local(), sitio, palanca.global_position)
	return {"posicion": sitio, "distancia": sitio.distance_to(palanca.global_position)}

func _sitio_en_salida(numero: int) -> Vector3:
	for salida: Node3D in get_tree().get_nodes_in_group(&"salida"):
		if salida.numero == numero:
			return salida.global_position + salida.global_basis * Vector3(0.0, 0.05, -1.5)
	return Vector3.INF

## Con "lado", a esa distancia del centro y mirando hacia el.
func _a_salida(numero: int, lado: float) -> Dictionary:
	var centro: Vector3 = _sitio_en_salida(numero)
	var sitio: Vector3 = centro
	for salida: Node3D in get_tree().get_nodes_in_group(&"salida"):
		if salida.numero == numero:
			sitio += salida.global_basis.x * lado
	_mover(_jugador_local(), sitio, centro if lado != 0.0 else Vector3.ZERO)
	return {"posicion": sitio}

## Por la malla de navegacion y a la velocidad del jugador, para que el robot pueda seguirlo.
func _guiar(numero: int) -> Dictionary:
	var jugador: Jugador = _jugador_local()
	_camino = NavigationServer3D.map_get_path(
		jugador.get_world_3d().navigation_map, jugador.global_position, _sitio_en_salida(numero), true)
	_guia = jugador.global_position
	for i: int in _camino.size():
		_camino[i] += Vector3.UP * 0.05
	return {"posicion": _sitio_en_salida(numero)}

func _medir() -> Dictionary:
	return {
		"nodos": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"huerfanos": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objetos": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"recursos": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"memoria": int(Performance.get_monitor(Performance.MEMORY_STATIC)),
	}

## Coloca al jugador local de pie, en un hueco libre junto al objetivo y mirandolo.
func _junto_a(objetivo: Vector3, distancia: float) -> Dictionary:
	var jugador: Jugador = _jugador_local()
	var espacio: PhysicsDirectSpaceState3D = jugador.get_world_3d().direct_space_state
	var capsula: CapsuleShape3D = CapsuleShape3D.new()
	capsula.radius = Valores.RADIO_JUGADOR
	capsula.height = Valores.ALTURA_JUGADOR
	for giro: int in 16:
		var sitio: Vector3 = objetivo + Vector3.FORWARD.rotated(Vector3.UP, TAU * giro / 16.0) * distancia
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
		_mover(jugador, sitio, objetivo)
		return {"posicion": sitio}
	return {"error": "sin hueco libre junto a %s" % objetivo}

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
	_camino.clear()
	jugador.global_position = sitio
	jugador.velocity = Vector3.ZERO
	# Giro 0 mira hacia -Z, como cualquier Node3D. El contrato no lo dice de forma expresa.
	jugador.ordenes.giro = atan2(sitio.x - objetivo.x, sitio.z - objetivo.z)
