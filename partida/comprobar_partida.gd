extends Node
## Juega solo una partida local en el mapa real y comprueba movimiento, reglas y rutas.
## El jugador 2 se simula con los mensajes que enviaria un cliente. Devuelve 1 si algo falla.
##
## Con --fixed-fps no espera al reloj: tarda unos 20 s en vez de varios minutos.
##
##   ../Godot_v4.7.1-stable_win64_console.exe --headless --fixed-fps 60 --path . res://partida/comprobar_partida.tscn

const E = Tipos.EstadoRobot
const A = Tipos.Accion
const F = Tipos.FaseRonda
const RIVAL: int = 2
## Llano y despejado, al norte del mapa.
const PISTA: Vector3 = Vector3(-10, 0.05, -22)
const ZONAS: Array[Vector3] = [
	Vector3(1, 0, -16), Vector3(-22.5, 0, 0), Vector3(22.5, 0, 4), Vector3(-14.5, 0, 7),
	Vector3(-5, 0, 20), Vector3(8, 0, 21), Vector3(-18, 3, -16), Vector3(-6.5, 6, -16.5),
	Vector3(1, 6, -16.5), Vector3(12, 6, -15), Vector3(15.5, 3, 2), Vector3(2, 0, 3)]

var partida: Partida
var yo: Jugador
var robot: Robot
var fallos: int = 0
var golpes: Array = []
var resueltas: Array = []
var apagados: Array = []
## Lo anunciado de la ronda en Eventos: [senal, datos...].
var ronda: Array = []
## La mayor entre el robot y el jugador al que sigue.
var _separacion: float = 0.0


func _ready() -> void:
	Eventos.jugadores_cambio.connect(func(lista: Array[Dictionary]) -> void: ronda.append(["jugadores", lista]))
	Eventos.fase_cambio.connect(func(fase: F, numero: int) -> void: ronda.append(["fase", fase, numero]))
	Eventos.tiempo_cambio.connect(func(segundo: int) -> void: ronda.append(["tiempo", segundo]))
	Eventos.palancas_cambio.connect(func(quienes: Array[int]) -> void: ronda.append(["palancas", quienes]))
	Eventos.salidas_cambio.connect(func(salidas: Array[Dictionary]) -> void: ronda.append(["salidas", salidas]))
	Eventos.escape_iniciado.connect(func(id: int, numero: int, _d: float) -> void: ronda.append(["escape", id, numero]))
	Eventos.escape_cancelado.connect(func() -> void: ronda.append(["cancelado"]))
	Eventos.ronda_terminada.connect(func(fin: Tipos.FinRonda, id: int, ganados: Dictionary, totales: Dictionary) -> void:
		ronda.append(["fin", fin, id, ganados, totales]))
	Eventos.partida_acabada.connect(func(orden: Array[int], totales: Dictionary) -> void:
		ronda.append(["acabada", orden, totales]))
	Eventos.jugador_golpeado.connect(func(a: int, v: int) -> void: golpes.append([a, v]))
	Eventos.llamada_resuelta.connect(func(id: int, r: int) -> void: resueltas.append([id, r]))
	Eventos.apagado_terminado.connect(func(bien: bool) -> void: apagados.append(bien))
	partida = (load("res://partida/partida.tscn") as PackedScene).instantiate()
	add_child(partida)
	yo = partida.jugadores[Red.id_local()]
	robot = partida.robot
	Red.jugador_listo.emit(RIVAL)
	await _pasos(20)
	await _movimiento()
	await _reglas()
	await _caidas()
	await _enlaces()
	await _rutas()
	await _persecucion()
	await _partida_completa()
	await _llegar_a_salidas()
	print("RESULTADO: %s (%d fallos)" % ["CORRECTO" if fallos == 0 else "FALLO", fallos])
	partida.queue_free()
	await _pasos(3)
	get_tree().quit(0 if fallos == 0 else 1)


func _exigir(condicion: bool, texto: String) -> void:
	if not condicion:
		fallos += 1
	print("  %s %s" % ["bien " if condicion else "FALLO", texto])


func _pasos(cuantos: int) -> void:
	for i: int in cuantos:
		await get_tree().physics_frame


func _hasta(condicion: Callable, segundos: float) -> bool:
	for i: int in int(segundos * Engine.physics_ticks_per_second):
		if condicion.call():
			return true
		await get_tree().physics_frame
	return condicion.call()


func _estado(esperado: E, poseedor: int, segundos: float, texto: String) -> void:
	await _hasta(func() -> bool: return robot.estado == esperado and robot.poseedor_id == poseedor, segundos)
	_exigir(robot.estado == esperado and robot.poseedor_id == poseedor,
			"%s: %s/%d" % [texto, E.find_key(robot.estado), robot.poseedor_id])


func _poner(sitio: Vector3, giro: float = 0.0) -> void:
	yo.colocar(sitio, giro, yo.serie)


## Colocado ademas al instante: la interpolacion usa el reloj real, que con --fixed-fps
## va mas despacio que la partida, y mientras tanto estorbaria en su sitio anterior.
func _poner_rival(sitio: Vector3, giro: float = 0.0) -> void:
	var rival: Jugador = partida.jugadores[RIVAL]
	rival.colocar(sitio, giro, rival.serie)
	Red.estado_jugador_recibido.emit(RIVAL, {"posicion": sitio, "giro": giro, "inclinacion": 0.0,
			"serie": rival.serie})


func _pide_rival(accion: A) -> void:
	Red.solicitud_recibida.emit(RIVAL, accion)


## Robot en ESPERA en un sitio, sin recargas gastadas ni aturdidos.
func _preparar(sitio: Vector3) -> void:
	yo.ordenes.movimiento = Vector2.ZERO
	robot.maquina.devolver_a_espera()
	robot.colocar(sitio)
	partida._recargas.avanzar(100.0)
	await _pasos(60)
	resueltas.clear()
	golpes.clear()
	apagados.clear()


func _movimiento() -> void:
	print("Movimiento")
	for orden: Vector2 in [Vector2(0, 1), Vector2(-1, 1)]:
		_poner(PISTA, -PI / 2.0)
		await _pasos(5)
		yo.ordenes.movimiento = orden
		await _pasos(8)
		var antes: Vector3 = yo.global_position
		await _pasos(15)
		var rapidez: float = (yo.global_position - antes).length() / 0.25
		yo.ordenes.movimiento = Vector2.ZERO
		_exigir(absf(rapidez - Valores.VELOCIDAD_JUGADOR) < 0.1, "orden %s: %.2f m/s" % [orden, rapidez])
		if orden.x == 0.0:
			_exigir(yo.global_position.x > PISTA.x + 2.0, "giro -90 grados avanza hacia +X")
	await _pasos(20)
	var suelo: float = yo.global_position.y
	var alto: float = 0.0
	yo.ordenes.saltar = true
	for i: int in 45:
		await get_tree().physics_frame
		yo.ordenes.saltar = false
		alto = maxf(alto, yo.global_position.y - suelo)
	_exigir(absf(alto - pow(Valores.IMPULSO_SALTO, 2) / (2.0 * Valores.GRAVEDAD)) < 0.03, "salto de %.2f m" % alto)
	yo.alternar_camara()
	await _pasos(5)
	_exigir(yo._camara.global_position.distance_to(yo.global_position + Vector3.UP * 1.6) < 0.1, "primera persona en los ojos")
	yo.alternar_camara()
	# De espaldas al limite norte (z = -25): la camara debe quedarse delante del muro.
	_poner(Vector3(-10, 0.05, -24.4), PI)
	await _pasos(10)
	_exigir(yo._camara.global_position.z > -25.0, "la camara no atraviesa el muro: z %.2f" % yo._camara.global_position.z)


func _reglas() -> void:
	print("Reglas")
	var centro := Vector3(0, 0.05, 0)
	await _preparar(centro)
	_poner(centro + Vector3(0, 0, 5))
	Red.solicitar(A.RECLAMAR)
	_exigir(robot.estado == E.ESPERA, "reclamar a 5 m se rechaza")
	_poner(centro + Vector3(0, 0, 1.5))
	Red.solicitar(A.RECLAMAR)
	await _estado(E.SIGUIENDO, 1, 0.1, "reclamar")
	yo.ordenes.giro = PI
	yo.ordenes.movimiento = Vector2(0, 1)
	await _pasos(45)
	yo.ordenes.movimiento = Vector2.ZERO
	await _pasos(60)
	_exigir(robot.global_position.distance_to(yo.global_position) < 2.0,
			"sigue: a %.2f m" % robot.global_position.distance_to(yo.global_position))
	Red.solicitar(A.APAGAR)
	await _pasos(20)
	_exigir(robot.estado == E.SIGUIENDO, "apagar no es inmediato")
	await _estado(E.APAGADO, 0, 0.3, "apagar")
	_exigir(apagados == [true], "aviso de apagado completado")
	Red.solicitar(A.CARGAR)
	await _estado(E.CARGADO, 1, 0.1, "cargar apagado es inmediato")
	_exigir(yo.cargando, "jugador cargando")
	yo.ordenes.giro = PI / 2.0
	yo.ordenes.movimiento = Vector2(0, 1)
	await _pasos(15)
	var antes: Vector3 = yo.global_position
	await _pasos(30)
	var rapidez: float = yo.global_position.distance_to(antes) * 2.0
	yo.ordenes.movimiento = Vector2.ZERO
	_exigir(absf(rapidez - Valores.VELOCIDAD_JUGADOR * Valores.FACTOR_CARGANDO) < 0.1, "cargando a %.2f m/s" % rapidez)
	Red.solicitar(A.LLAMAR)
	Red.solicitar(A.GOLPEAR)
	_exigir(partida._recargas.disponible(1, A.LLAMAR) and partida._recargas.disponible(1, A.GOLPEAR),
			"cargando no se llama ni se golpea")
	Red.solicitar(A.SOLTAR)
	await _estado(E.APAGADO, 0, 0.1, "soltar")

	await _preparar(centro)
	_poner(centro + Vector3(0, 0, 1.5))
	_poner_rival(centro + Vector3(0, 0, 3.0))
	Red.solicitar(A.CARGAR)
	await _estado(E.CARGADO, 1, 0.7, "cargar encendido tarda")
	_pide_rival(A.GOLPEAR)
	await _estado(E.APAGADO, 0, 0.1, "el golpe obliga a soltar")
	_exigir(golpes == [[RIVAL, 1]] and yo.aturdido, "golpe anunciado y victima aturdida")
	Red.solicitar(A.CARGAR)
	_exigir(robot.estado == E.APAGADO, "aturdido no actua")
	antes = yo.global_position
	await _pasos(30)
	_exigir(yo.global_position.z < antes.z - 0.8, "empuje de %.2f m" % (antes.z - yo.global_position.z))
	_pide_rival(A.GOLPEAR)
	_exigir(golpes.size() == 1, "el golpe respeta su recarga")

	await _preparar(centro)
	_poner(centro + Vector3(0, 0, 1.5))
	_poner_rival(centro + Vector3(0, 0, 3.0))
	Red.solicitar(A.APAGAR)
	await _pasos(10)
	_pide_rival(A.GOLPEAR)
	await _pasos(40)
	_exigir(robot.estado == E.ESPERA and apagados == [false], "el golpe cancela el apagado")

	await _preparar(centro)
	_poner_rival(centro + Vector3(0, 0, 8.0))
	_poner(centro + Vector3(0, 0, 1.5))
	Red.solicitar(A.RECLAMAR)
	_pide_rival(A.LLAMAR)
	Red.solicitar(A.APAGAR)
	await _estado(E.APAGADO, 0, 0.7, "apagar durante el aviso")
	await _pasos(80)
	_exigir(robot.estado == E.APAGADO and resueltas == [[RIVAL, Tipos.ResultadoLlamada.FALLIDA]],
			"la llamada falla con el robot apagado")

	await _preparar(centro)
	_pide_rival(A.LLAMAR)
	await _pasos(30)
	Red.solicitar(A.LLAMAR)
	await _estado(E.CONFUNDIDO, 0, 0.1, "dos llamadas")
	antes = robot.global_position
	await _pasos(60)
	_exigir(robot.global_position.distance_to(antes) > 0.5, "confundido se mueve")
	await _estado(E.ESPERA, 0, Valores.DURACION_CONFUSION, "fin de la confusion")

	# Muro de la plaza en x = 6, de z -3 a 3.
	await _preparar(Vector3(6.8, 0.05, 0))
	_poner(Vector3(5.2, 0.05, 0))
	Red.solicitar(A.RECLAMAR)
	_exigir(robot.estado == E.ESPERA, "no se reclama a traves de un muro")


func _caidas() -> void:
	print("Caidas")
	await _preparar(Vector3(0, 0.05, 6))
	# Lejos: los jugadores chocan y cortaria el camino al foso.
	_poner_rival(PISTA)
	_poner(Vector3(0, 0.05, 7))
	Red.solicitar(A.CARGAR)
	await _estado(E.CARGADO, 1, 0.7, "cargar junto al foso")
	yo.ordenes.giro = PI
	yo.ordenes.movimiento = Vector2(0, 1)
	await _hasta(func() -> bool: return yo.serie > 0, 4.0)
	yo.ordenes.movimiento = Vector2.ZERO
	await _pasos(5)
	_exigir(yo.global_position.y > -0.1 and yo.serie == 1, "el jugador reaparece en %s" % yo.global_position)
	_exigir(robot.estado == E.ESPERA and robot.global_position.length() < 0.5, "el robot vuelve en Espera")
	robot.maquina.apagar()
	robot.colocar(Vector3(0, 0.05, 10))
	await _estado(E.ESPERA, 0, 3.0, "robot apagado que cae al foso")
	_exigir(robot.global_position.length() < 0.5, "vuelve a su aparicion")


## Cada enlace, en cada sentido permitido: robot en un extremo y poseedor en el otro.
func _enlaces() -> void:
	print("Enlaces")
	for grupo: String in ["enlace_salto", "enlace_trepar"]:
		for nodo: Node in get_tree().get_nodes_in_group(grupo):
			var enlace := nodo as NavigationLink3D
			await _un_enlace(enlace, enlace.get_global_start_position(), enlace.get_global_end_position())
			if enlace.bidirectional:
				await _un_enlace(enlace, enlace.get_global_end_position(), enlace.get_global_start_position())


func _un_enlace(enlace: NavigationLink3D, desde: Vector3, hasta: Vector3) -> void:
	await _preparar(desde + Vector3.UP * 0.05)
	# Algo mas alla del final: en los enlaces cortos el robot ya estaria bastante cerca.
	var lado := Vector3(hasta.x - desde.x, 0, hasta.z - desde.z)
	_poner(hasta + Vector3.UP * 0.05 + (lado.normalized() * 0.7 if lado.length() < 1.8 else Vector3.ZERO))
	await _pasos(2)
	robot.maquina.reclamar(1)
	var cruzo: bool = false
	var dentro: int = 0
	var pasos: int = 0
	while pasos < 600 and robot.estado == E.SIGUIENDO:
		await get_tree().physics_frame
		pasos += 1
		cruzo = cruzo or (not robot._cruce.is_empty() and robot._cruce[-1].distance_to(hasta) < 0.5)
		if not robot._cruce.is_empty() and _en_solido():
			dentro += 1
		if cruzo and robot._cruce.is_empty() and robot.global_position.distance_to(hasta) < 1.9:
			break
	_exigir(robot.estado == E.SIGUIENDO and robot.global_position.distance_to(hasta) < 1.9 and cruzo,
			"%s %s: %.1f s, usa el enlace: %s, pasos dentro de un solido: %d" % [
			enlace.name, "sube" if hasta.y > desde.y else ("baja" if hasta.y < desde.y else "cruza"),
			pasos / 60.0, cruzo, dentro])


## Con una capsula algo menor, para no contar el roce.
func _en_solido() -> bool:
	var forma := CapsuleShape3D.new()
	forma.radius = 0.25
	forma.height = 1.0
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = forma
	consulta.collision_mask = Valores.CAPA_MUNDO
	consulta.transform.origin = robot.global_position + Vector3.UP * 0.65
	return not robot.get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty()


## Llamadas encadenadas entre todas las zonas del mapa.
func _rutas() -> void:
	print("Rutas")
	await _preparar(ZONAS[-1] + Vector3.UP * 0.05)
	for i: int in ZONAS.size() * 3:
		# El salto de 1, 5 y 7 zonas mezcla recorridos cortos y largos.
		var destino: Vector3 = ZONAS[i * [1, 5, 7][i / ZONAS.size()] % ZONAS.size()]
		var origen: Vector3 = robot.global_position
		_poner(destino + Vector3.UP * 0.05)
		await _pasos(2)
		robot.maquina.devolver_a_espera()
		partida._recargas.avanzar(100.0)
		Red.solicitar(A.LLAMAR)
		await _hasta(func() -> bool: return robot.estado == E.LLAMADO, 2.0)
		var pasos: int = 0
		while robot.estado == E.LLAMADO:
			await get_tree().physics_frame
			pasos += 1
		if robot.estado != E.SIGUIENDO:
			_exigir(false, "%s -> %s: acaba en %s tras %.1f s" % [origen, destino, robot.global_position, pasos / 60.0])
	_exigir(true, "%d llamadas entre zonas terminadas" % (ZONAS.size() * 3))


## El poseedor recorre todo el mapa a su velocidad, enlaces incluidos, y no debe perder al robot.
func _persecucion() -> void:
	print("Persecucion")
	await _preparar(ZONAS[0] + Vector3.UP * 0.05)
	_poner(ZONAS[0] + Vector3(1, 0.05, 0))
	await _pasos(2)
	robot.maquina.reclamar(1)
	_separacion = 0.0
	var recorrido: float = 0.0
	for i: int in ZONAS.size() * 2:
		recorrido += await _guiar(ZONAS[i * [1, 5][i / ZONAS.size()] % ZONAS.size()])
	_exigir(robot.estado == E.SIGUIENDO, "sigue durante %.0f m; separacion maxima %.1f m, final en %s" % [
			recorrido, _separacion, robot.global_position])


## Lleva al jugador por la malla a su velocidad, con el robot detras. Devuelve los metros.
func _guiar(destino: Vector3) -> float:
	var recorrido: float = 0.0
	var guia: Vector3 = yo.global_position
	for punto: Vector3 in NavigationServer3D.map_get_path(robot.get_world_3d().navigation_map, guia, destino, true):
		while guia.distance_to(punto) > 0.01 and robot.estado == E.SIGUIENDO:
			var paso: float = Valores.VELOCIDAD_JUGADOR / Engine.physics_ticks_per_second
			guia = guia.move_toward(punto, paso)
			_poner(guia + Vector3.UP * 0.05)
			recorrido += paso
			await get_tree().physics_frame
			_separacion = maxf(_separacion, robot.global_position.distance_to(yo.global_position))
	return recorrido


# --- Ronda ---

func _vistos(senal: String) -> Array:
	return ronda.filter(func(dato: Array) -> bool: return dato[0] == senal)


func _fase(esperada: F, segundos: float, texto: String) -> void:
	await _hasta(func() -> bool: return partida._ronda.fase == esperada, segundos)
	_exigir(partida._ronda.fase == esperada, "%s: %s" % [texto, F.find_key(partida._ronda.fase)])


func _salida_de(id: int) -> Vector3:
	for salida: Dictionary in _vistos("salidas")[-1][1]:
		if salida["dueno_id"] == id:
			return salida["posicion"] + Vector3.UP * 0.05
	return Vector3.INF


func _junto_a_palanca(cual: int) -> Vector3:
	var palanca: Node3D = get_tree().get_first_node_in_group(&"boveda").palancas()[cual]
	return palanca.global_position + Vector3.UP * 0.05 - palanca.global_basis.z * 0.8


## Salta el reloj de la ronda, que de otro modo tardaria diez minutos.
func _adelantar(segundos: float) -> void:
	partida._ronda._reglas.tiempo = segundos


func _abrir_boveda() -> void:
	_poner(_junto_a_palanca(0))
	_poner_rival(_junto_a_palanca(1))
	await _pasos(3)
	Red.solicitar(A.PALANCA_USAR)
	_pide_rival(A.PALANCA_USAR)
	await _fase(F.PERSECUCION, Valores.DURACION_PALANCAS + 0.2, "las dos palancas abren")
	_exigir(robot.estado == E.ESPERA, "robot en Espera al abrir")


func _partida_completa() -> void:
	print("Partida completa")
	if get_tree().get_nodes_in_group(&"salida").size() < 8 or get_tree().get_first_node_in_group(&"boveda") == null:
		_exigir(false, "faltan la boveda o las ocho salidas en el mapa")
		return
	_exigir(_vistos("fase") == [["fase", F.SALA, 0]], "la sala se anuncia una vez")
	_exigir(_vistos("jugadores")[-1][1] == [{"id": 1, "indice": 0, "es_anfitrion": true},
			{"id": RIVAL, "indice": 1, "es_anfitrion": false}], "lista de jugadores")
	ronda.clear()
	await _preparar(Vector3(0, 0.05, 0))
	partida._recargas.gastar(1, A.LLAMAR)
	_poner(Vector3(0, 0.05, 1.5))
	robot.maquina.cargar(1)
	yo.recibir_golpe(Vector3.LEFT)
	_exigir(partida.empezar_partida() and not partida.empezar_partida(), "empieza una sola vez")
	_exigir(robot.estado == E.BOVEDA and not yo.cargando, "robot encerrado")
	_exigir(not yo.aturdido and partida._recargas.disponible(1, A.LLAMAR), "sin aturdidos ni recargas")
	await _primera_ronda()
	await _segunda_ronda()
	await _tercera_ronda()
	await _fase(F.FINAL, Valores.DURACION_RESULTADO + 0.5, "clasificacion")
	_exigir(_vistos("acabada") == [["acabada", [1, RIVAL], {1: 5, RIVAL: 4}]],
			"puntos finales: %s" % [_vistos("acabada")])
	partida.volver_a_sala()
	_exigir(partida._ronda.fase == F.SALA and robot.estado == E.ESPERA, "vuelta a la sala")
	_exigir(partida.empezar_partida(), "se puede jugar otra")
	await _pasos(10)
	Red.jugador_salio.emit(RIVAL)
	_exigir(partida._ronda.fase == F.SALA and robot.estado == E.ESPERA and not yo.quieto, "solo uno: a la sala")
	var fases: Array = _vistos("fase")
	for i: int in range(1, fases.size()):
		if fases[i] == fases[i - 1]:
			_exigir(false, "fase anunciada dos veces: %s" % [fases[i]])


## Quietos, reaparicion sin robot, palancas interrumpidas y escape cargando.
func _primera_ronda() -> void:
	var sitio: Vector3 = yo.global_position
	yo.ordenes.movimiento = Vector2(0, 1)
	yo.ordenes.saltar = true
	await _pasos(60)
	_exigir(yo.global_position.distance_to(sitio) < 0.1, "quietos en la preparacion")
	yo.ordenes.saltar = false
	yo.ordenes.movimiento = Vector2.ZERO
	await _fase(F.INFILTRACION, Valores.DURACION_PREPARACION, "infiltracion")
	Red.solicitar(A.LLAMAR)
	_exigir(robot.maquina.obtener_avisos().is_empty(), "no se llama con la boveda cerrada")
	var serie: int = yo.serie
	_poner(Vector3(0, -2, 10))
	await _hasta(func() -> bool: return yo.serie > serie, 3.0)
	_exigir(yo.serie == serie + 1 and robot.estado == E.BOVEDA, "reaparece sin tocar al robot")

	_poner(_junto_a_palanca(0))
	_poner_rival(_junto_a_palanca(0) + Vector3(0, 0, 1.2))
	await _pasos(3)
	var tecla := InputEventAction.new()
	tecla.action = &"usar"
	tecla.pressed = true
	Input.parse_input_event(tecla)
	await _pasos(5)
	_exigir(_vistos("palancas")[-1][1] == [1, 0], "la tecla sostiene la palanca")
	Input.action_release(&"usar")
	await _pasos(3)
	_exigir(_vistos("palancas")[-1][1] == [0, 0], "soltar la tecla la deja")
	Red.solicitar(A.PALANCA_USAR)
	_poner(Vector3(0, 0.05, 6))
	await _pasos(3)
	_exigir(_vistos("palancas")[-1][1] == [0, 0], "alejarse la suelta")
	_poner(_junto_a_palanca(0))
	Red.solicitar(A.PALANCA_USAR)
	var hacia: Vector3 = yo.global_position - (partida.jugadores[RIVAL] as Jugador).global_position
	_poner_rival((partida.jugadores[RIVAL] as Jugador).global_position, atan2(-hacia.x, -hacia.z))
	_pide_rival(A.GOLPEAR)
	_exigir(yo.aturdido and _vistos("palancas")[-1][1] == [0, 0], "un golpe la suelta")
	await _pasos(60)
	await _abrir_boveda()

	_poner(robot.global_position + Vector3(0, 0.05, 1.2))
	await _pasos(2)
	robot.maquina.apagar()
	Red.solicitar(A.CARGAR)
	await _estado(E.CARGADO, 1, 0.1, "cargar en la persecucion")
	_poner(_salida_de(RIVAL))
	await _pasos(30)
	_exigir(_vistos("escape").is_empty(), "la salida ajena no vale")
	_poner(_salida_de(1))
	await _pasos(60)
	_exigir(_vistos("escape").size() == 1, "escape en marcha")
	Red.solicitar(A.SOLTAR)
	await _pasos(2)
	_exigir(_vistos("cancelado").size() == 1, "soltar al robot lo cancela")
	Red.solicitar(A.CARGAR)
	await _fase(F.RESULTADO, Valores.DURACION_ESCAPE + 0.2, "escape")
	_exigir(_vistos("fin")[-1] == ["fin", Tipos.FinRonda.ESCAPE, 1, {1: 4, RIVAL: 0}, {1: 4, RIVAL: 0}], "4 puntos")
	Red.solicitar(A.SOLTAR)
	_exigir(robot.estado == E.CARGADO, "en el resultado no se toca al robot")


## Emergencia: el rival escapa por una salida ajena con el robot siguiendolo.
func _segunda_ronda() -> void:
	var antes: Vector3 = yo.global_position
	await _fase(F.PREPARACION, Valores.DURACION_RESULTADO + 0.2, "segunda ronda")
	_exigir(robot.estado == E.BOVEDA and not yo.cargando and yo.global_position.distance_to(antes) > 1.0, "todo en su sitio")
	await _fase(F.INFILTRACION, Valores.DURACION_PREPARACION + 0.2, "infiltracion")
	await _abrir_boveda()
	_adelantar(Valores.TIEMPO_EMERGENCIA)
	await _fase(F.EMERGENCIA, 0.1, "emergencia")
	_exigir((_vistos("salidas")[-1][1] as Array).all(func(s: Dictionary) -> bool: return s["para_todos"]), "salidas para todos")
	robot.maquina.reclamar(RIVAL)
	var destino: Vector3 = _salida_de(1)
	_poner(Vector3(0, 0.05, 1))
	_poner_rival(destino)
	robot.colocar(destino)
	await _fase(F.RESULTADO, Valores.DURACION_ESCAPE + 0.3, "el rival escapa por una ajena")
	_exigir(_vistos("fin")[-1].slice(1, 3) == [Tipos.FinRonda.ESCAPE, RIVAL], "puntua el rival")


func _tercera_ronda() -> void:
	await _fase(F.INFILTRACION, Valores.DURACION_RESULTADO + Valores.DURACION_PREPARACION + 0.3, "tercera ronda")
	await _abrir_boveda()
	robot.maquina.cargar(1)
	_adelantar(Valores.TIEMPO_FINAL_FORZADO)
	await _fase(F.RESULTADO, 0.1, "final forzado")
	_exigir(_vistos("fin")[-1].slice(1, 3) == [Tipos.FinRonda.FORZADO_CON_POSEEDOR, 1], "puntua quien lo tiene")


## Desde la boveda, a pie y con el robot detras, hasta cada una de las ocho: la cuenta debe
## empezar sola y aguantar hasta el final. En la sala no hay cuenta: hace falta una ronda.
func _llegar_a_salidas() -> void:
	print("Llegar a las salidas siguiendo")
	Red.jugador_listo.emit(RIVAL)
	for salida: Node in get_tree().get_nodes_in_group(&"salida"):
		partida.empezar_partida()
		await _hasta(func() -> bool: return partida._ronda.fase == F.INFILTRACION, 4.0)
		partida._ronda._reglas._cambiar_fase(F.PERSECUCION)
		# Solo esta salida, y del jugador local.
		partida._ronda._reglas.salidas = [{"numero": salida.numero, "dueno_id": 1, "para_todos": false}] as Array[Dictionary]
		_poner_rival(PISTA)
		_poner(robot.global_position + Vector3(1.2, 0.05, 0))
		await _pasos(3)
		Red.solicitar(A.RECLAMAR)
		ronda.clear()
		var recorrido: float = await _guiar((salida as Node3D).global_position - (salida as Node3D).global_basis.z * 1.5)
		await _hasta(func() -> bool: return partida._ronda.fase == F.RESULTADO, Valores.DURACION_ESCAPE + 3.0)
		_exigir(_vistos("fin").size() == 1 and _vistos("fin")[0][1] == Tipos.FinRonda.ESCAPE and _vistos("cancelado").is_empty(),
				"salida %d: %.0f m, robot %s a %.1f m, cuentas %d" % [salida.numero, recorrido,
				E.find_key(robot.estado), robot.global_position.distance_to(yo.global_position), _vistos("escape").size()])
		partida._ronda._reglas._ir_a_sala()
	Red.jugador_salio.emit(RIVAL)
