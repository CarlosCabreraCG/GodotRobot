extends Node
## Une Ronda con la partida. En el anfitrion le da el tiempo y los hechos y difunde sus
## cambios; en todas las instancias los aplica al mapa y los anuncia en Eventos.

const Fase = Tipos.FaseRonda

var partida: Partida

# Copia que tienen todas las instancias.
var fase: Fase = Fase.SALA
var numero_ronda: int = 0
var tiempo: int = 0
var puntos: Dictionary = {}

## Solo cambia en el anfitrion; en los demas se queda en SALA.
var _reglas: Ronda = Ronda.new()
var _anunciada: Array = []
var _ocupantes: Array[int] = [Tipos.NADIE, Tipos.NADIE]


func _ready() -> void:
	_aplicar_salidas([])
	if not Red.es_anfitrion():
		return
	Red.permitir_entradas(true)
	_reglas.fase_cambiada.connect(_al_cambiar_fase)
	_reglas.tiempo_cambiado.connect(func(transcurrido: int) -> void:
		Red.difundir_evento(&"tiempo", {"transcurrido": transcurrido}))
	_reglas.palancas_cambiadas.connect(func() -> void:
		Red.difundir_evento(&"palancas", {"ocupantes": _reglas.ocupantes.duplicate()}))
	_reglas.salidas_cambiadas.connect(func() -> void:
		Red.difundir_evento(&"salidas", {"salidas": _reglas.salidas.duplicate(true)}))
	_reglas.escape_iniciado.connect(func(id: int, numero: int, duracion: float) -> void:
		Red.difundir_evento(&"escape", {"id": id, "numero": numero, "duracion": duracion}))
	_reglas.escape_cancelado.connect(func() -> void: Red.difundir_evento(&"escape_cancelado", {}))
	_reglas.ronda_terminada.connect(
			func(fin: Tipos.FinRonda, id: int, ganados: Dictionary, totales: Dictionary) -> void:
		Red.difundir_evento(&"ronda_terminada",
				{"fin": fin, "id": id, "ganados": ganados, "totales": totales}))
	_reglas.partida_acabada.connect(func(orden: Array[int], totales: Dictionary) -> void:
		Red.difundir_evento(&"partida_acabada", {"orden": orden, "totales": totales}))


# --- Anfitrion ---

func empezar() -> bool:
	var ids: Array[int] = []
	ids.assign(partida.jugadores.keys())
	var numeros: Array[int] = []
	for salida: Node in _salidas_del_mapa():
		numeros.append(salida.numero)
	return _reglas.empezar(ids, numeros)


func volver_a_sala() -> void:
	_reglas.volver_a_sala()


func retirar_jugador(id: int) -> void:
	_reglas.retirar_jugador(id)


func permite_robot() -> bool:
	return _reglas.permite_robot()


func permite_golpe() -> bool:
	return _reglas.permite_golpe()


## Con la copia que tienen todas: tambien decide que se le ofrece al jugador local.
func permite_accionar() -> bool:
	return fase in [Fase.SALA, Fase.INFILTRACION, Fase.PERSECUCION, Fase.EMERGENCIA]


func usar_palanca(jugador: Jugador) -> void:
	_reglas.usar_palanca(jugador.id_jugador, _palanca_libre(jugador, _reglas.ocupantes))


## La libre mas cercana a su alcance, o -1.
func _palanca_libre(jugador: Jugador, ocupantes: Array[int]) -> int:
	var cual: int = -1
	var mejor: float = INF
	var palancas: Array = _palancas()
	for i: int in mini(palancas.size(), ocupantes.size()):
		if ocupantes[i] != Tipos.NADIE:
			continue
		var distancia: float = jugador.posicion_confirmada().distance_to(palancas[i].global_position)
		if distancia < mejor and _alcanza(jugador, palancas[i]):
			mejor = distancia
			cual = i
	return cual


func soltar_palanca(id: int) -> void:
	_reglas.soltar_palanca(id)


func avanzar(delta: float) -> void:
	var palancas: Array = _palancas()
	for i: int in mini(palancas.size(), Ronda.PALANCAS):
		var jugador: Jugador = partida.jugadores.get(_reglas.ocupantes[i])
		if jugador != null and (jugador.aturdido or not Red.responde(jugador.id_jugador)
				or not _alcanza(jugador, palancas[i])):
			_reglas.soltar_palanca(jugador.id_jugador)
	var robot: Robot = partida.robot
	var poseedor: Jugador = partida.jugadores.get(robot.poseedor_id)
	if poseedor == null:
		_reglas.avanzar(delta)
		return
	var pies: Vector3 = poseedor.posicion_confirmada()
	# Una vez iniciada se tolera algo mas, para que no parpadee en el limite.
	var limite: float = (Valores.DISTANCIA_CANCELAR_ESCAPE if _reglas.escape_id == poseedor.id_jugador
			else Valores.DISTANCIA_ESCAPE_SIGUIENDO)
	# Aturdido no escapa: un golpe reinicia la cuenta aunque conserve al robot.
	var con_el: bool = not poseedor.aturdido and (robot.estado == Tipos.EstadoRobot.CARGADO
			or robot.global_position.distance_to(pies) < limite)
	var salida: Node = _salida_en(poseedor.id_jugador, pies)
	_reglas.avanzar(delta, poseedor.id_jugador, salida.numero if salida != null else Ronda.SIN_SALIDA,
			con_el, Red.responde(poseedor.id_jugador), _complice_en(poseedor.id_jugador, salida))


func instantanea() -> Dictionary:
	var datos: Dictionary = {
		"fase": _reglas.fase, "ronda": _reglas.ronda, "transcurrido": floori(_reglas.tiempo),
		"puntos": _reglas.puntos.duplicate(), "ocupantes": _reglas.ocupantes.duplicate(),
		"salidas": _reglas.salidas.duplicate(true)}
	if _reglas.escape_id != Tipos.NADIE:
		datos["escape"] = {"id": _reglas.escape_id, "numero": _reglas.escape_numero,
				"duracion": _reglas.escape_restante}
	return datos


func _al_cambiar_fase(nueva: Fase, ronda: int) -> void:
	Red.permitir_entradas(nueva == Fase.SALA)
	if nueva != Fase.EMERGENCIA:
		partida.cancelar_pendientes()
	partida.pactos.al_cambiar_fase(nueva)
	match nueva:
		Fase.PREPARACION:
			partida.preparar_ronda()
		Fase.SALA:
			partida.reiniciar_robot(false)
	Red.difundir_evento(&"fase", {"fase": nueva, "ronda": ronda, "puntos": _reglas.puntos.duplicate()})
	if nueva == Fase.PERSECUCION:
		partida.robot.maquina.abrir_boveda()


func _alcanza(jugador: Jugador, palanca: Node3D) -> bool:
	return partida.al_alcance(jugador, palanca.global_position, Valores.ALTURA_JUGADOR,
			Valores.DISTANCIA_INTERACCION)


func _salida_en(id: int, posicion: Vector3) -> Node:
	for salida: Node in _salidas_del_mapa():
		if _reglas.salida_vale(id, salida.numero) and salida.contiene(posicion):
			return salida
	return null


## Su companero de pacto, si esta en esa misma salida.
func _complice_en(id: int, salida: Node) -> int:
	var complice: Jugador = partida.jugadores.get(partida.pactos.companero(id))
	if (salida == null or complice == null or not Red.responde(complice.id_jugador)
			or not salida.contiene(complice.posicion_confirmada())):
		return Tipos.NADIE
	return complice.id_jugador


# --- Todas las instancias ---

## Segun lo que sabe esta instancia, tiene una palanca libre a su alcance y no sostiene ninguna.
func puede_usar_palanca(jugador: Jugador) -> bool:
	return (fase == Fase.INFILTRACION and not jugador.aturdido
			and not _ocupantes.has(jugador.id_jugador) and _palanca_libre(jugador, _ocupantes) >= 0)


## Devuelve false si el evento no es de la ronda.
func recibir(nombre: StringName, datos: Dictionary) -> bool:
	match nombre:
		&"fase":
			puntos = datos["puntos"]
			_aplicar_fase(datos["fase"], datos["ronda"])
		&"tiempo":
			_aplicar_tiempo(datos["transcurrido"])
		&"palancas":
			_aplicar_palancas(datos["ocupantes"])
		&"salidas":
			_anunciar_salidas(datos["salidas"])
		&"escape":
			_aplicar_escape(datos)
		&"escape_cancelado":
			_parar_escapes()
			Eventos.escape_cancelado.emit()
		&"ronda_terminada":
			puntos = datos["totales"]
			Eventos.ronda_terminada.emit(datos["fin"], datos["id"], datos["ganados"], datos["totales"])
		&"partida_acabada":
			puntos = datos["totales"]
			var orden: Array[int] = []
			orden.assign(datos["orden"])
			Eventos.partida_acabada.emit(orden, datos["totales"])
		_:
			return false
	return true


func aplicar_instantanea(datos: Dictionary) -> void:
	puntos = datos["puntos"]
	_aplicar_fase(datos["fase"], datos["ronda"])
	if numero_ronda > 0:
		_aplicar_tiempo(datos["transcurrido"])
	if datos["ocupantes"] != _ocupantes:
		_aplicar_palancas(datos["ocupantes"])
	if not (datos["salidas"] as Array).is_empty():
		_anunciar_salidas(datos["salidas"])
	if datos.has("escape"):
		_aplicar_escape(datos["escape"])


func _aplicar_fase(nueva: Fase, ronda: int) -> void:
	if _anunciada == [nueva, ronda]:
		return
	_anunciada = [nueva, ronda]
	fase = nueva
	numero_ronda = ronda
	for jugador: Jugador in partida.jugadores.values():
		jugador.quieto = fase == Fase.PREPARACION
		if jugador.quieto:
			jugador.recuperarse()
	if fase not in [Fase.PERSECUCION, Fase.EMERGENCIA]:
		_parar_escapes()
	var boveda: Node = _boveda()
	if boveda != null:
		boveda.fijar_abierta(fase != Fase.PREPARACION and fase != Fase.INFILTRACION)
	Eventos.fase_cambio.emit(fase, ronda)


func _aplicar_tiempo(transcurrido: int) -> void:
	tiempo = transcurrido
	Eventos.tiempo_cambio.emit(transcurrido)


func _aplicar_palancas(ocupantes: Array) -> void:
	_ocupantes.assign(ocupantes)
	var boveda: Node = _boveda()
	if boveda != null:
		for i: int in _ocupantes.size():
			boveda.fijar_palanca(i, _ocupantes[i] != Tipos.NADIE)
	Eventos.palancas_cambio.emit(_ocupantes.duplicate())


func _anunciar_salidas(activas: Array) -> void:
	Eventos.salidas_cambio.emit(_aplicar_salidas(activas))


## Las muestra en el mapa y devuelve sus datos con la posicion.
func _aplicar_salidas(activas: Array) -> Array[Dictionary]:
	var datos: Array[Dictionary] = []
	for salida: Node in _salidas_del_mapa():
		var activa: bool = false
		for dato: Dictionary in activas:
			if dato["numero"] != salida.numero:
				continue
			activa = true
			var dueno: Jugador = partida.jugadores.get(dato["dueno_id"])
			salida.fijar(true, dueno.indice if dueno != null else 0, dato["para_todos"])
			datos.append({"numero": dato["numero"], "dueno_id": dato["dueno_id"],
					"para_todos": dato["para_todos"], "posicion": (salida as Node3D).global_position})
		if not activa:
			salida.fijar(false, 0, false)
	return datos


func _aplicar_escape(datos: Dictionary) -> void:
	# Si se reanuda tras una pausa, la salida vuelve a contar desde lo que queda.
	_parar_escapes()
	for salida: Node in _salidas_del_mapa():
		if salida.numero == datos["numero"]:
			salida.fijar_escape(true, datos["duracion"])
	Eventos.escape_iniciado.emit(datos["id"], datos["numero"], datos["duracion"])


func _parar_escapes() -> void:
	for salida: Node in _salidas_del_mapa():
		salida.fijar_escape(false, 0.0)


# --- Piezas del mapa ---

func _boveda() -> Node:
	return get_tree().get_first_node_in_group(&"boveda")


func _palancas() -> Array:
	var boveda: Node = _boveda()
	return boveda.palancas() if boveda != null else []


func _salidas_del_mapa() -> Array[Node]:
	return get_tree().get_nodes_in_group(&"salida")
