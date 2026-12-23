extends "res://pruebas/red/caso_ronda.gd"
## Fallos ya corregidos de la ronda: tecla de la palanca mantenida, desconexiones, parpadeo
## de la cuenta de escape y golpe a quien escapa a pie.
##
## Unos casos montan la partida en este proceso, para pulsar la tecla y colocar al robot al
## centimetro; los demas usan varias instancias.

const RIVAL: int = 2
const TIRON_MS: int = 3500

var _red: Node
var _partida: Node
## Solicitudes de palanca que llegan al anfitrion desde este jugador.
var _pedidas: int = 0
var _sucesos_aqui: Array = []

func antes() -> void:
	super()
	_red = arbol.root.get_node("Red")
	var eventos: Node = arbol.root.get_node("Eventos")
	eventos.escape_iniciado.connect(_al_iniciar_escape)
	eventos.escape_cancelado.connect(_al_cancelar_escape)
	_red.solicitud_recibida.connect(_al_solicitar)

func despues() -> void:
	_tecla(false)
	var eventos: Node = arbol.root.get_node("Eventos")
	eventos.escape_iniciado.disconnect(_al_iniciar_escape)
	eventos.escape_cancelado.disconnect(_al_cancelar_escape)
	_red.solicitud_recibida.disconnect(_al_solicitar)
	if _partida != null:
		_partida.free()
	_red.salir()
	_red.latencia_ms = 0
	await super()

func _al_iniciar_escape(id: int, _numero: int, duracion: float) -> void:
	_sucesos_aqui.append(["escape", id, duracion])

func _al_cancelar_escape() -> void:
	_sucesos_aqui.append(["cancelado"])

func _al_solicitar(id: int, accion: int) -> void:
	if id == ANFITRION and accion == A.PALANCA_USAR:
		_pedidas += 1

func _tecla(pulsada: bool) -> void:
	var evento: InputEventAction = InputEventAction.new()
	evento.action = &"usar"
	evento.pressed = pulsada
	Input.parse_input_event(evento)

func _pasos(cuantos: int) -> void:
	for i: int in cuantos:
		await arbol.physics_frame

func _montar() -> void:
	_partida = (load("res://partida/partida.tscn") as PackedScene).instantiate()
	arbol.root.add_child(_partida)

## Este proceso es el anfitrion, con un rival que solo existe como mensajes.
func _montar_infiltracion() -> bool:
	if not _completo:
		return false
	# Tras un caso con red, Red tarda unos fotogramas en volver al juego local.
	if not comprobar(await esperar_hasta(_red.es_anfitrion, 5.0), "juego local"):
		return false
	_montar()
	_red.jugador_listo.emit(RIVAL)
	await _pasos(3)
	return comprobar(_partida.empezar_partida(), "empieza") and comprobar(await esperar_hasta(
		func() -> bool: return _partida._ronda.fase == F.INFILTRACION, Valores.DURACION_PREPARACION + 5.0), "infiltracion")

func _poner(id: int, sitio: Vector3, hacia: Vector3) -> void:
	var jugador: Node3D = _partida.jugadores[id]
	var giro: float = atan2(sitio.x - hacia.x, sitio.z - hacia.z)
	jugador.colocar(sitio, giro, jugador.serie)
	if id == RIVAL:
		_red.estado_jugador_recibido.emit(id, {"posicion": sitio, "giro": giro, "inclinacion": 0.0,
			"serie": jugador.serie})

func _ante_palanca(cual: int, fuera: float = 0.8, lado: float = 0.0) -> Vector3:
	var palanca: Node3D = arbol.get_first_node_in_group(&"boveda").palancas()[cual]
	return palanca.global_position + palanca.global_basis * Vector3(lado, 0.05, -fuera)

func _ocupantes() -> Array:
	return Array(_partida._ronda._ocupantes)

func _yo() -> Node3D:
	return _partida.jugadores[_red.id_local()]

## Persecucion con el robot siguiendo a este jugador, que esta en su salida. Devuelve la salida.
func _montar_escape() -> Node3D:
	if not await _montar_infiltracion():
		return null
	_partida._ronda._reglas._cambiar_fase(F.PERSECUCION)
	var salida: Node3D = arbol.get_first_node_in_group(&"salida")
	_partida._ronda._reglas.salidas = [{"numero": salida.numero, "dueno_id": ANFITRION, "para_todos": false}] as Array[Dictionary]
	var sitio: Vector3 = _en_salida(salida, 1.5)
	_poner(RIVAL, Vector3(0.0, 0.05, 0.0), sitio)
	_poner(ANFITRION, sitio, salida.global_position)
	_partida.robot.colocar(_en_salida(salida, 3.0))
	await _pasos(2)
	_red.solicitar(A.RECLAMAR)
	igual([_partida.robot.estado, _partida.robot.poseedor_id], [E.SIGUIENDO, ANFITRION], "el robot le sigue")
	return salida

func _en_salida(salida: Node3D, fondo: float) -> Vector3:
	return salida.global_position + salida.global_basis * Vector3(0.0, 0.05, -fondo)

# --- Palanca con la tecla mantenida ---

func prueba_tecla_mantenida_no_satura() -> void:
	if not await _montar_infiltracion():
		return
	_poner(ANFITRION, _ante_palanca(0, 4.0), _ante_palanca(0))
	_tecla(true)
	await _pasos(60)
	igual([_pedidas, _ocupantes()], [1, [NADIE, NADIE]], "lejos solo pide al pulsar")
	_poner(RIVAL, _ante_palanca(0, 0.8, 0.6), _ante_palanca(0, 0.0))
	await _pasos(2)
	_red.solicitud_recibida.emit(RIVAL, A.PALANCA_USAR)
	_poner(ANFITRION, _ante_palanca(0, 0.8, -0.6), _ante_palanca(0, 0.0))
	await _pasos(60)
	igual([_pedidas, _ocupantes()], [1, [RIVAL, NADIE]], "ante una ocupada espera sin pedir")
	_red.solicitud_recibida.emit(RIVAL, A.PALANCA_DEJAR)
	await _pasos(60)
	igual([_pedidas, _ocupantes()], [2, [ANFITRION, NADIE]], "la coge al quedar libre y deja de pedir")
	_yo().recibir_golpe(Vector3.ZERO)
	await _pasos(3)
	igual(_ocupantes(), [NADIE, NADIE], "el golpe la suelta")
	await _pasos(60)
	igual([_pedidas, _ocupantes()], [3, [ANFITRION, NADIE]], "sin soltar la tecla la recupera")
	_tecla(false)
	await _pasos(60)
	igual([_pedidas, _ocupantes()], [3, [NADIE, NADIE]], "al soltar se detiene")
	# Pulsada mientras esta aturdido.
	_yo().recibir_golpe(Vector3.ZERO)
	_tecla(true)
	await _pasos(10)
	igual(_ocupantes(), [NADIE, NADIE], "aturdido no la coge")
	await _pasos(60)
	igual(_ocupantes(), [ANFITRION, NADIE], "la coge al recuperarse")

## Aqui este proceso es un cliente mas, con latencia, y pulsa la tecla de verdad.
func prueba_tecla_mantenida_en_un_cliente() -> void:
	_ritmo = 1.0
	if not await _abrir(1, 60):
		return
	var rival: Instancia = _dentro[1]
	_red.latencia_ms = _latencia
	var entradas: Array[bool] = []
	_red.partida_iniciada.connect(func() -> void: entradas.append(true), CONNECT_ONE_SHOT)
	igual(_red.unirse("127.0.0.1", _puerto), OK, "unirse")
	if not comprobar(await esperar_hasta(func() -> bool: return not entradas.is_empty(), 10.0), "entra"):
		return
	_montar()
	var yo: int = _red.id_local()
	if not await _todas(func(vista: Dictionary) -> bool: return vista["jugadores"].has(yo), "lo ven entrar") \
			or not await _empezar() or not await _fase(F.INFILTRACION, "empieza", Valores.DURACION_PREPARACION) \
			or not await _colocar(rival, "a_palanca", {"cual": 0, "lado": 0.6}):
		return
	await _solicitar(rival, A.PALANCA_USAR)
	if not await _palancas([_ids[rival], NADIE], "la tiene el rival"):
		return
	_poner(yo, _ante_palanca(0, 4.0), _ante_palanca(0))
	_tecla(true)
	await esperar(0.5)
	_poner(yo, _ante_palanca(0, 0.8, -0.6), _ante_palanca(0, 0.0))
	await esperar(0.5)
	await _solicitar(rival, A.PALANCA_DEJAR)
	await _palancas([yo, NADIE], "llego con la tecla pulsada")
	if not comprobar((await _pedir(rival, "junto_a", {"id": yo, "distancia": 1.2})).has("posicion"), "hueco para golpear"):
		return
	await esperar(0.5)
	await _solicitar(rival, A.GOLPEAR)
	await _palancas([NADIE, NADIE], "el golpe la suelta")
	await esperar(0.3)
	_poner(yo, _ante_palanca(0, 0.8, -0.6), _ante_palanca(0, 0.0))
	await _palancas([yo, NADIE], "la recupera sin soltar la tecla")
	_tecla(false)
	await _palancas([NADIE, NADIE], "suelta")
	await esperar(0.6)
	var historial: Array = await _mismo_historial("tecla mantenida")
	igual(_sucesos(historial, "palancas").size(), 6, "cambios de palancas")

# --- Cuenta de escape ---

func prueba_cuenta_sin_parpadeo() -> void:
	var salida: Node3D = await _montar_escape()
	if salida == null:
		return
	var robot: Node3D = _partida.robot
	_sucesos_aqui.clear()
	_partida._ronda._reglas._cancelar_escape()
	_sucesos_aqui.clear()
	await _robot_a(salida, 4.3, 4.3, 20)
	igual(_sucesos_aqui, [], "a mas de 4 m no empieza")
	await _robot_a(salida, 3.8, 5.3, 90)
	igual(_sucesos_aqui, [["escape", ANFITRION, Valores.DURACION_ESCAPE]], "entre 3,8 y 5,3 m es una sola cuenta")
	await _robot_a(salida, 5.8, 5.8, 5)
	igual(_sucesos_aqui.size(), 2, "a mas de 5,5 m se cancela")
	await _robot_a(salida, 4.5, 4.5, 20)
	igual(_sucesos_aqui.size(), 2, "y no vuelve a empezar hasta los 4 m")
	igual(robot.estado, E.SIGUIENDO, "sigue siendo suyo")

## Sin el empujon: sigue cumpliendo todo menos no estar aturdido.
func prueba_golpe_reinicia_la_cuenta() -> void:
	var salida: Node3D = await _montar_escape()
	if salida == null:
		return
	await _robot_a(salida, 2.0, 2.0, 60)
	comprobar(_partida._ronda._reglas.escape_restante < Valores.DURACION_ESCAPE - 0.9, "cuenta en marcha")
	_sucesos_aqui.clear()
	_yo().recibir_golpe(Vector3.ZERO)
	await _robot_a(salida, 2.0, 2.0, 30)
	igual(_sucesos_aqui, [["cancelado"]], "se cancela y, aturdido, no empieza otra")
	igual([_partida.robot.estado, _partida.robot.poseedor_id], [E.SIGUIENDO, ANFITRION], "conserva al robot")
	await _robot_a(salida, 2.0, 2.0, 15)
	igual(_sucesos_aqui, [["cancelado"], ["escape", ANFITRION, Valores.DURACION_ESCAPE]], "vuelve a empezar entera")

## Lo mantiene entre dos distancias del jugador, alternando.
func _robot_a(salida: Node3D, una: float, otra: float, pasos: int) -> void:
	for i: int in pasos:
		_partida.robot.colocar(_en_salida(salida, 1.5 + (una if i / 5 % 2 == 0 else otra)))
		await arbol.physics_frame

func prueba_golpe_a_quien_escapa_a_pie() -> void:
	_ritmo = 5.0
	if not await _abrir(2, 100) or not await _empezar() or not await _siguiente_ronda(1):
		return
	var ladron: Instancia = _dentro[1]
	var rival: Instancia = _dentro[2]
	var salida: int = (await _salidas_de(_ids[ladron]))[0]
	if not await _abrir_boveda(_anfitrion, rival) or not await _colocar(ladron, "junto_al_robot", {"distancia": 1.2}):
		return
	await _solicitar(ladron, A.RECLAMAR)
	if not await _robot(E.SIGUIENDO, _ids[ladron], "reclama"):
		return
	await _pedir(ladron, "guiar", {"numero": salida})
	if not await _escapa(_ids[ladron], "llega con el robot detras", 25.0):
		return
	await _a_ritmo(1.0)
	# Con el robot ya parado, por el lado en que no se interpone: el golpe da al mas cercano.
	await _jugar(1.0)
	var robot: Vector3 = (await _pedir(_anfitrion, "situacion"))["robot"]
	var sitio: Vector3 = (await _pedir(rival, "a_salida", {"numero": salida, "lado": 1.3}))["posicion"]
	if sitio.distance_to(robot) < Valores.ALCANCE_GOLPE:
		sitio = (await _pedir(rival, "a_salida", {"numero": salida, "lado": -1.3}))["posicion"]
	if not await _llega(rival, sitio, "a_salida"):
		return
	await _solicitar(rival, A.GOLPEAR)
	if not await _escapa(NADIE, "el golpe cancela la cuenta"):
		return
	# El empujon lo saca de la salida: cuando acaba, vuelve.
	await _jugar(1.0)
	await _pedir(ladron, "a_salida", {"numero": salida})
	if not await _fase(F.RESULTADO, "escapa con la segunda cuenta", Valores.DURACION_ESCAPE + 5.0):
		return
	var historial: Array = await _mismo_historial("golpe a pie")
	igual(_sucesos(historial, "golpe"), [["golpe", _ids[rival], _ids[ladron]]], "golpes")
	# Si el empujon lo saca despacio, puede empezar una y perderla antes de volver.
	var cuentas: Array[float] = await _momentos("escape")
	var canceladas: Array[float] = await _momentos("cancelado")
	if not comprobar(cuentas.size() >= 2 and canceladas.size() == cuentas.size() - 1,
			"cuentas %s, canceladas %s" % [cuentas, canceladas]):
		return
	comprobar(cuentas[1] - canceladas[0] > Valores.DURACION_ATURDIMIENTO - 0.05,
		"aturdido no empieza otra: %.2f s" % (cuentas[1] - canceladas[0]))
	igual(_sucesos(historial, "robot").filter(func(s: Array) -> bool: return s[1] != E.BOVEDA)[-1],
		["robot", E.SIGUIENDO, _ids[ladron]], "conserva al robot")
	var duro: float = (await _momentos("fin"))[-1] - cuentas[-1]
	comprobar(absf(duro - Valores.DURACION_ESCAPE) < 0.1, "la ultima es entera: %.2f s" % duro)

# --- Sin respuesta ---

func _a_ritmo(factor: float) -> void:
	_ritmo = factor
	for instancia: Instancia in _dentro:
		await _pedir(instancia, "ritmo", {"factor": factor})

## Hasta la infiltracion deprisa; despues a velocidad normal, porque el silencio es tiempo real.
func _abrir_a_ritmo_real() -> bool:
	if not await _abrir(2, 0) or not await _empezar() or not await _siguiente_ronda(1):
		return false
	await _a_ritmo(1.0)
	return true

## Suspende el proceso entero, como un tiron del equipo o de la conexion.
func _congelar(instancia: Instancia, milisegundos: int) -> void:
	var guion: String = """$n = Add-Type -Name N -Namespace W -PassThru -MemberDefinition '[DllImport("ntdll.dll")] public static extern int NtSuspendProcess(IntPtr h); [DllImport("ntdll.dll")] public static extern int NtResumeProcess(IntPtr h);'
$p = Get-Process -Id %d
$h = $p.Handle
[void]$n::NtSuspendProcess($h)
Start-Sleep -Milliseconds %d
[void]$n::NtResumeProcess($h)""" % [instancia.pid, milisegundos]
	comprobar(OS.create_process("powershell", ["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden",
		"-EncodedCommand", Marshalls.raw_to_base64(guion.to_utf16_buffer())]) > 0, "congelar " + instancia.nombre)

## Mientras alguna esta congelada solo se pregunta al anfitrion.
func _anfitrion_ve(condicion: Callable, segundos: float, mensaje: String) -> bool:
	var fin: int = Time.get_ticks_msec() + int(segundos * 1000.0)
	while not cancelado and Time.get_ticks_msec() < fin:
		if condicion.call((await _pedir(_anfitrion, "situacion"))["ronda"]):
			return true
		await arbol.process_frame
	return comprobar(false, mensaje)

func prueba_tiron_no_pierde_el_escape() -> void:
	if OS.get_name() != "Windows":
		comprobar(true, "solo se sabe suspender procesos en Windows")
		return
	if not await _abrir_a_ritmo_real():
		return
	var ladron: Instancia = _dentro[1]
	var tercero: Instancia = _dentro[2]
	# Congelado deja la palanca, y otro puede cogerla.
	if not await _colocar(ladron, "a_palanca", {"cual": 0}):
		return
	await _solicitar(ladron, A.PALANCA_USAR)
	if not await _palancas([_ids[ladron], NADIE], "la sostiene"):
		return
	_congelar(ladron, TIRON_MS)
	if not await _anfitrion_ve(func(ronda: Dictionary) -> bool: return ronda["ocupantes"] == [NADIE, NADIE],
			10.0, "congelado, suelta la palanca"):
		return
	await esperar(TIRON_MS / 1000.0)
	if not await _abrir_boveda(ladron, tercero) \
			or not await _colocar(ladron, "junto_al_robot", {"distancia": 1.2}):
		return
	var salida: int = (await _salidas_de(_ids[ladron]))[0]
	if not await _cargar(ladron):
		return
	for instancia: Instancia in _dentro:
		await _pedir(instancia, "limpiar")
	if not await _colocar(ladron, "a_salida", {"numero": salida}):
		return
	_congelar(ladron, TIRON_MS)
	if not await _anfitrion_ve(func(ronda: Dictionary) -> bool: return ronda["fase"] == F.RESULTADO,
			20.0, "escapa tras el tiron"):
		return
	var historial: Array = await _mismo_historial("tiron en el escape")
	igual(_sucesos(historial, "cancelado"), [], "no se cancela")
	igual(_sucesos(historial, "fin").map(func(s: Array) -> Array: return s.slice(1, 3)), [[Fin.ESCAPE, _ids[ladron]]], "gana")
	var cuentas: Array = _sucesos(historial, "escape")
	if igual(cuentas.size(), 2, "empieza y se reanuda"):
		comprobar(cuentas[1][3] < Valores.DURACION_ESCAPE, "se reanuda con lo que quedaba: %.2f s" % cuentas[1][3])
		var duro: float = (await _momentos("fin"))[-1] - (await _momentos("escape"))[0]
		comprobar(duro > Valores.DURACION_ESCAPE + 1.0, "estuvo detenida: %.2f s en total" % duro)

func prueba_corte_no_gana_la_ronda() -> void:
	if not await _abrir_a_ritmo_real():
		return
	var ladron: Instancia = _dentro[1]
	if not await _abrir_boveda(_anfitrion, _dentro[2]) \
			or not await _llevar_a_salida(ladron, (await _salidas_de(_ids[ladron]))[0]):
		return
	OS.kill(ladron.pid)
	_dentro.erase(ladron)
	if not await _todas(func(vista: Dictionary) -> bool: return not vista["jugadores"].has(_ids[ladron]),
			"se le da por perdido", 12.0):
		return
	await _escapa(NADIE, "sin cuenta")
	await _fase(F.PERSECUCION, "la ronda sigue")
	var historial: Array = await _mismo_historial("corte en el escape")
	igual(_sucesos(historial, "fin"), [], "no gana desconectado")
	igual([_sucesos(historial, "escape").size(), _sucesos(historial, "cancelado").size()], [1, 1], "una cuenta y se cancela al irse")
