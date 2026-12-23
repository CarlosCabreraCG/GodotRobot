class_name Partida
extends Node3D
## Une mapa, jugadores, robot y red. El anfitrion valida las solicitudes y difunde
## eventos; todas las instancias, tambien la suya, aplican los cambios al recibirlos.

const ESCENA_MAPA: String = "res://mapas/mapa_gris.tscn"
const ESCENA_HUD: String = "res://interfaz/hud.tscn"
const ESCENA_MENU: String = "res://interfaz/menu.tscn"
const EscenaJugador: PackedScene = preload("res://jugador/jugador.tscn")
const EscenaRobot: PackedScene = preload("res://robot/robot.tscn")
const CoordinadorRonda := preload("res://partida/coordinador_ronda.gd")

const CoordinadorMecanismos := preload("res://partida/coordinador_mecanismos.gd")
const CoordinadorPactos := preload("res://partida/coordinador_pactos.gd")

const _ALTURA_APARICION: float = 0.05
## Margen de alcance para clientes: el anfitrion ve su posicion con retraso.
const _TOLERANCIA_CLIENTE: float = 0.75
## Entre dos solicitudes de palanca con la tecla mantenida, en segundos.
const _ENTRE_SOLICITUDES_PALANCA: float = 0.25
## Coseno del medio angulo del golpe (60 grados a cada lado).
const _COSENO_GOLPE: float = 0.5

var robot: Robot
## id -> Jugador
var jugadores: Dictionary = {}
var mecanismos: CoordinadorMecanismos = CoordinadorMecanismos.new()
var pactos: CoordinadorPactos = CoordinadorPactos.new()

var _ronda: CoordinadorRonda = CoordinadorRonda.new()
var _recargas: Recargas = Recargas.new({Tipos.Accion.ESCANEAR: Valores.RECARGA_ESCANEO})
## Solo anfitrion. id -> {"accion": APAGAR o CARGAR, "restante": segundos}, por orden de inicio.
var _apagados: Dictionary = {}
var _tiempo_envio: float = 0.0
## Ultimo [estado, poseedor] anunciado en Eventos.robot_cambio.
var _robot_anunciado: Array = []
## Ultima lista anunciada en Eventos.jugadores_cambio.
var _lista_anunciada: Array[Dictionary] = []
## Solo anfitrion. Cambia en cada ronda, y con el la aparicion de cada jugador.
var _desplazamiento: int = 0
## Mantiene pulsada la tecla de la palanca, y como estaba el raton al pulsarla.
var _palanca_pulsada: bool = false
var _raton_al_pulsar: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
## Hasta que puede volver a pedir la palanca.
var _espera_palanca: float = 0.0


func _ready() -> void:
	add_to_group(&"partida")
	add_child((load(ESCENA_MAPA) as PackedScene).instantiate())
	robot = EscenaRobot.instantiate()
	robot.jugadores = jugadores
	add_child(robot)
	robot.colocar(_aparicion_robot())
	add_child((load(ESCENA_HUD) as PackedScene).instantiate())
	for coordinador: Node in [mecanismos, pactos]:
		coordinador.partida = self
		add_child(coordinador)
	mecanismos.name = "CoordinadorMecanismos"
	pactos.name = "CoordinadorPactos"
	_ronda.name = "CoordinadorRonda"
	_ronda.partida = self
	add_child(_ronda)

	Red.jugador_listo.connect(_al_estar_listo)
	Red.jugador_salio.connect(_al_salir_jugador)
	Red.solicitud_recibida.connect(_al_recibir_solicitud)
	Red.evento_recibido.connect(_al_recibir_evento)
	Red.estado_jugador_recibido.connect(_al_recibir_estado_jugador)
	Red.estado_robot_recibido.connect(robot.aplicar_estado_red)
	Red.partida_terminada.connect(_al_terminar)
	if Red.es_anfitrion():
		robot.maquina.estado_cambiado.connect(_al_cambiar_robot)
		robot.maquina.llamada_resuelta.connect(_al_resolver_llamada)
		for zona: Node in get_tree().get_nodes_in_group(&"fuera_del_mapa"):
			(zona as Area3D).body_entered.connect(_al_caer)
		# En la sala se juega libremente. El estado inicial llega con la instantanea.
		robot.maquina.abrir_boveda()
	Red.avisar_listo()


## Solo anfitrion. Desde la sala y con jugadores suficientes.
func empezar_partida() -> bool:
	return Red.es_anfitrion() and _ronda.empezar()


## Solo anfitrion. Tras la clasificacion final.
func volver_a_sala() -> void:
	if Red.es_anfitrion():
		_ronda.volver_a_sala()


func _physics_process(delta: float) -> void:
	_vigilar_tecla_palanca(delta)
	mecanismos.avanzar(delta)
	var local: Jugador = jugadores.get(Red.id_local())
	if local != null:
		local.empuje = mecanismos.empuje_en(local.global_position)
		mecanismos.anunciar_cercano(local, _ronda.permite_accionar())
	if Red.es_anfitrion():
		_recargas.avanzar(delta)
		_avanzar_apagados(delta)
		robot.empuje = mecanismos.empuje_en(robot.global_position)
		robot.en_vapor = mecanismos.vapor_en(robot.global_position)
		robot.maquina.avanzar(delta)
		pactos.avanzar(delta)
		_ronda.avanzar(delta)
	_tiempo_envio += delta
	var intervalo: float = 1.0 / Valores.ENVIOS_POR_SEGUNDO
	if _tiempo_envio >= intervalo - 0.001:
		_tiempo_envio = maxf(_tiempo_envio - intervalo, 0.0)
		_enviar_estados()


func _enviar_estados() -> void:
	var local: Jugador = jugadores.get(Red.id_local())
	if local != null:
		Red.enviar_estado_jugador(local.obtener_estado_red())
	if Red.es_anfitrion() and robot.estado != Tipos.EstadoRobot.CARGADO:
		Red.enviar_estado_robot(robot.obtener_estado_red())


# --- Entrada local ---

func _unhandled_input(evento: InputEvent) -> void:
	var local: Jugador = jugadores.get(Red.id_local())
	if local == null:
		return
	if evento.is_action_pressed(&"golpear"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Red.solicitar(Tipos.Accion.GOLPEAR)
	elif evento.is_action_pressed(&"cargar"):
		Red.solicitar(Tipos.Accion.SOLTAR if local.cargando else Tipos.Accion.CARGAR)
	elif evento.is_action_pressed(&"robot"):
		match robot.estado:
			Tipos.EstadoRobot.ESPERA, Tipos.EstadoRobot.APAGADO:
				Red.solicitar(Tipos.Accion.RECLAMAR)
			Tipos.EstadoRobot.SIGUIENDO, Tipos.EstadoRobot.LLAMADO:
				Red.solicitar(Tipos.Accion.APAGAR)
	elif evento.is_action_pressed(&"llamar"):
		Red.solicitar(Tipos.Accion.LLAMAR)
	elif evento.is_action_pressed(&"usar") and not _palanca_pulsada:
		_palanca_pulsada = true
		_raton_al_pulsar = Input.mouse_mode
		_espera_palanca = _ENTRE_SOLICITUDES_PALANCA
		var hay_mecanismo: bool = (_ronda.permite_accionar() and not _ronda.puede_usar_palanca(local)
				and mecanismos.mas_cercano(local) >= 0)
		Red.solicitar(Tipos.Accion.ACCIONAR if hay_mecanismo else Tipos.Accion.PALANCA_USAR)
	elif evento.is_action_pressed(&"escanear"):
		Red.solicitar(Tipos.Accion.ESCANEAR)
	elif evento.is_action_pressed(&"pactar"):
		Red.solicitar(Tipos.Accion.PACTAR)


## Se consulta en cada paso: el evento de soltar no llega si lo consume un boton, si se
## abren las opciones o si la ventana pierde el foco. Mientras siga pulsada y no sostenga
## ninguna, insiste ante una libre: vale con mantenerla al llegar, tras un golpe o en espera.
func _vigilar_tecla_palanca(delta: float) -> void:
	if not _palanca_pulsada:
		return
	if not Input.is_action_pressed(&"usar") or Input.mouse_mode != _raton_al_pulsar:
		_dejar_palanca()
		return
	_espera_palanca = maxf(_espera_palanca - delta, 0.0)
	var local: Jugador = jugadores.get(Red.id_local())
	if _espera_palanca == 0.0 and local != null and _ronda.puede_usar_palanca(local):
		_espera_palanca = _ENTRE_SOLICITUDES_PALANCA
		Red.solicitar(Tipos.Accion.PALANCA_USAR)


func _dejar_palanca() -> void:
	if _palanca_pulsada:
		_palanca_pulsada = false
		Red.solicitar(Tipos.Accion.PALANCA_DEJAR)


func _notification(aviso: int) -> void:
	if aviso == NOTIFICATION_APPLICATION_FOCUS_OUT or aviso == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_dejar_palanca()


# --- Reglas en el anfitrion ---

func _al_recibir_solicitud(id: int, accion: Tipos.Accion) -> void:
	var jugador: Jugador = jugadores.get(id)
	if accion == Tipos.Accion.PALANCA_DEJAR:
		_ronda.soltar_palanca(id)
		return
	if jugador != null and accion == Tipos.Accion.PACTAR:
		pactos.pactar(jugador, _ronda.fase)
		return
	if jugador == null or jugador.aturdido:
		return
	match accion:
		Tipos.Accion.PALANCA_USAR:
			_ronda.usar_palanca(jugador)
			return
		Tipos.Accion.GOLPEAR:
			if _ronda.permite_golpe():
				_golpear(jugador)
			return
		Tipos.Accion.ACCIONAR:
			if _ronda.permite_accionar():
				mecanismos.accionar(jugador)
			return
	if not _ronda.permite_robot():
		return
	var maquina: MaquinaRobot = robot.maquina
	match accion:
		Tipos.Accion.RECLAMAR:
			if _alcanza_robot(jugador):
				maquina.reclamar(id)
		Tipos.Accion.APAGAR:
			if maquina.encendido() and _alcanza_robot(jugador):
				_iniciar_apagado(id, accion)
		Tipos.Accion.CARGAR:
			if not _alcanza_robot(jugador):
				return
			if maquina.encendido():
				_iniciar_apagado(id, accion)
			else:
				maquina.cargar(id)
		Tipos.Accion.SOLTAR:
			maquina.soltar(id)
		Tipos.Accion.LLAMAR:
			_llamar(id)
		Tipos.Accion.ESCANEAR:
			if _recargas.disponible(id, accion):
				_gastar(id, accion)
				Red.difundir_evento(&"escaneo", {"id": id, "duracion": Valores.DURACION_ESCANEO})


func al_alcance(jugador: Jugador, pies: Vector3, altura: float, alcance: float) -> bool:
	var limite: float = alcance if jugador.es_local else alcance + _TOLERANCIA_CLIENTE
	return (jugador.posicion_confirmada().distance_to(pies) <= limite
			and jugador.ve_libre(pies, altura))


func _alcanza_robot(jugador: Jugador) -> bool:
	return al_alcance(jugador, robot.global_position, Valores.ALTURA_ROBOT, Valores.DISTANCIA_INTERACCION)


func _llamar(id: int) -> void:
	if not _recargas.disponible(id, Tipos.Accion.LLAMAR) or not robot.maquina.iniciar_llamada(id):
		return
	_gastar(id, Tipos.Accion.LLAMAR)
	# Si ha chocado con otra llamada ya esta resuelta y no queda aviso que mostrar.
	if robot.maquina.obtener_avisos().has(id):
		Red.difundir_evento(&"aviso", {"id": id, "duracion": Valores.DURACION_AVISO_LLAMADA})


## Un golpe al aire tambien gasta la recarga. El companero de pacto no es un objetivo.
func _golpear(atacante: Jugador) -> void:
	var id: int = atacante.id_jugador
	if not _recargas.disponible(id, Tipos.Accion.GOLPEAR) or _carga(id):
		return
	_gastar(id, Tipos.Accion.GOLPEAR)
	var victima: int = Tipos.NADIE
	var al_robot: bool = false
	var mejor: float = INF
	for otro: Jugador in jugadores.values():
		if otro == atacante or otro.id_jugador == pactos.companero(id):
			continue
		var valor: float = _valorar_golpe(atacante, otro.posicion_confirmada(), Valores.ALTURA_JUGADOR)
		if valor < mejor:
			mejor = valor
			victima = otro.id_jugador
	if robot.estado == Tipos.EstadoRobot.SIGUIENDO or robot.estado == Tipos.EstadoRobot.LLAMADO:
		if _valorar_golpe(atacante, robot.global_position, Valores.ALTURA_ROBOT) < mejor:
			al_robot = true
			victima = Tipos.NADIE
	var direccion: Vector3 = atacante.direccion_vista()
	if al_robot:
		robot.maquina.golpear_robot()
	elif victima != Tipos.NADIE:
		var separacion: Vector3 = (jugadores[victima] as Jugador).posicion_confirmada() \
				- atacante.posicion_confirmada()
		separacion.y = 0.0
		if separacion.length() > 0.1:
			direccion = separacion.normalized()
		# Antes de empujarlo, para que el robot caiga donde estaba.
		robot.maquina.golpear_jugador(victima)
		_terminar_apagado(victima, false)
		_ronda.soltar_palanca(victima)
	Red.difundir_evento(&"golpe", {"atacante": id, "victima": victima, "direccion": direccion})


## Menor es mejor: premia lo cercano y centrado. INF si no lo alcanza.
func _valorar_golpe(atacante: Jugador, pies: Vector3, altura: float) -> float:
	if not al_alcance(atacante, pies, altura, Valores.ALCANCE_GOLPE):
		return INF
	var separacion: Vector3 = pies - atacante.posicion_confirmada()
	separacion.y = 0.0
	var centrado: float = 1.0
	if separacion.length() > 0.1:
		centrado = separacion.normalized().dot(atacante.direccion_vista())
	return INF if centrado < _COSENO_GOLPE else separacion.length() * (2.0 - centrado)


func _gastar(id: int, accion: Tipos.Accion) -> void:
	_recargas.gastar(id, accion)
	Red.enviar_evento_a(id, &"recarga", {"accion": accion, "duracion": _recargas.duracion(accion)})


func _carga(id: int) -> bool:
	return robot.estado == Tipos.EstadoRobot.CARGADO and robot.poseedor_id == id


func _iniciar_apagado(id: int, accion: Tipos.Accion) -> void:
	if _apagados.has(id):
		return
	_apagados[id] = {"accion": accion, "restante": Valores.DURACION_APAGAR}
	Red.enviar_evento_a(id, &"apagado_iniciado", {"duracion": Valores.DURACION_APAGAR})


func _terminar_apagado(id: int, completado: bool) -> void:
	if _apagados.erase(id):
		Red.enviar_evento_a(id, &"apagado_terminado", {"completado": completado})


## Si dos terminan en el mismo paso gana quien empezo antes.
func _avanzar_apagados(delta: float) -> void:
	var maquina: MaquinaRobot = robot.maquina
	for id: int in _apagados.keys():
		var apagado: Dictionary = _apagados[id]
		var quiere_cargar: bool = apagado["accion"] == Tipos.Accion.CARGAR
		apagado["restante"] -= delta
		if not _alcanza_robot(jugadores[id]):
			_terminar_apagado(id, false)
		elif maquina.encendido():
			if apagado["restante"] <= 0.0:
				_terminar_apagado(id, maquina.cargar(id) if quiere_cargar else maquina.apagar())
		else:
			# Otro lo apago antes: quien queria cargarlo ya puede hacerlo.
			_terminar_apagado(id, quiere_cargar and maquina.cargar(id))


## Lo que estaba a medias no pasa de una fase a otra.
func cancelar_pendientes() -> void:
	for id: int in _apagados.keys():
		_terminar_apagado(id, false)
	robot.maquina.descartar_avisos()


## Deja al robot en su aparicion, dentro de la boveda o en Espera, y las recargas a cero.
func reiniciar_robot(encerrado: bool) -> void:
	if encerrado:
		robot.maquina.encerrar()
	elif not robot.maquina.abrir_boveda():
		robot.maquina.devolver_a_espera()
	robot.colocar(_aparicion_robot())
	_recargas.reiniciar()
	for accion: Tipos.Accion in [Tipos.Accion.LLAMAR, Tipos.Accion.GOLPEAR, Tipos.Accion.ESCANEAR]:
		Red.difundir_evento(&"recarga", {"accion": accion, "duracion": 0.0})


func preparar_ronda() -> void:
	reiniciar_robot(true)
	mecanismos.reiniciar()
	var sitios: int = get_tree().get_nodes_in_group(&"aparicion_jugador").size()
	_desplazamiento = (_desplazamiento + randi_range(1, maxi(sitios - 1, 1))) % sitios
	for jugador: Jugador in jugadores.values():
		_reaparecer(jugador)


func _al_cambiar_robot(_anterior: Tipos.EstadoRobot, _nuevo: Tipos.EstadoRobot) -> void:
	Red.difundir_evento(&"robot", _datos_robot())


func _al_resolver_llamada(id: int, resultado: Tipos.ResultadoLlamada) -> void:
	Red.difundir_evento(&"llamada", {"id": id, "resultado": resultado})


func _datos_robot() -> Dictionary:
	return {"estado": robot.estado, "poseedor": robot.poseedor_id,
			"llamador": robot.maquina.llamador_id, "posicion": robot.global_position}


func _al_caer(cuerpo: Node3D) -> void:
	if cuerpo == robot:
		_devolver_robot()
	elif cuerpo is Jugador and jugadores.get(cuerpo.id_jugador) == cuerpo:
		var jugador: Jugador = cuerpo
		if _carga(jugador.id_jugador):
			_devolver_robot()
		_reaparecer(jugador)


func _reaparecer(jugador: Jugador) -> void:
	var marca: Transform3D = _aparicion_jugador(jugador.indice)
	Red.difundir_evento(&"reaparicion", {"id": jugador.id_jugador, "posicion": marca.origin,
			"giro": marca.basis.get_euler().y, "serie": jugador.serie + 1})


func _devolver_robot() -> void:
	robot.maquina.devolver_a_espera()
	robot.colocar(_aparicion_robot())


# --- Altas y bajas en el anfitrion ---

func _al_estar_listo(id: int) -> void:
	var usados: Array = jugadores.values().map(func(otro: Jugador) -> int: return otro.indice)
	var indice: int = 0
	while usados.has(indice):
		indice += 1
	var marca: Transform3D = _aparicion_jugador(indice)
	Red.difundir_evento(&"alta", {"id": id, "indice": indice, "posicion": marca.origin,
			"giro": marca.basis.get_euler().y, "serie": 0})
	Red.enviar_evento_a(id, &"instantanea", _instantanea())


func _al_salir_jugador(id: int) -> void:
	_apagados.erase(id)
	_recargas.retirar_jugador(id)
	pactos.retirar_jugador(id)
	# Con el jugador aun presente, para que el robot caiga donde lo llevaba.
	robot.maquina.retirar_jugador(id)
	Red.difundir_evento(&"baja", {"id": id})
	_ronda.retirar_jugador(id)


func _instantanea() -> Dictionary:
	var altas: Array[Dictionary] = []
	for jugador: Jugador in jugadores.values():
		altas.append({"id": jugador.id_jugador, "indice": jugador.indice, "serie": jugador.serie,
				"posicion": jugador.posicion_confirmada(), "giro": jugador.ordenes.giro})
	return {"jugadores": altas, "robot": _datos_robot(), "avisos": robot.maquina.obtener_avisos(),
			"ronda": _ronda.instantanea(), "mecanismos": mecanismos.instantanea()}


# --- Eventos en todas las instancias ---

func _al_recibir_evento(nombre: StringName, datos: Dictionary) -> void:
	if _ronda.recibir(nombre, datos) or mecanismos.recibir(nombre, datos) or pactos.recibir(nombre, datos):
		return
	match nombre:
		&"alta":
			_dar_de_alta(datos)
			_anunciar_jugadores()
		&"baja":
			_dar_de_baja(datos["id"])
			_anunciar_jugadores()
		&"instantanea":
			_aplicar_instantanea(datos)
		&"robot":
			_aplicar_robot(datos)
		&"aviso":
			Eventos.aviso_llamada.emit(datos["id"], datos["duracion"])
		&"llamada":
			Eventos.llamada_resuelta.emit(datos["id"], datos["resultado"])
		&"golpe":
			_aplicar_golpe(datos)
		&"reaparicion":
			var caido: Jugador = jugadores.get(datos["id"])
			if caido != null:
				caido.colocar(datos["posicion"], datos["giro"], datos["serie"])
		&"recarga":
			Eventos.recarga_iniciada.emit(datos["accion"], datos["duracion"])
		&"escaneo":
			_aplicar_escaneo(datos["id"], datos["duracion"])
		&"apagado_iniciado":
			Eventos.apagado_iniciado.emit(datos["duracion"])
		&"apagado_terminado":
			Eventos.apagado_terminado.emit(datos["completado"])


## El nuevo recibe su alta y despues la instantanea: la repeticion no hace nada.
func _dar_de_alta(datos: Dictionary) -> void:
	var id: int = datos["id"]
	if jugadores.has(id):
		return
	var jugador: Jugador = EscenaJugador.instantiate()
	jugador.configurar(id, datos["indice"], id == Red.id_local())
	jugadores[id] = jugador
	add_child(jugador)
	jugador.colocar(datos["posicion"], datos["giro"], datos["serie"])
	jugador.quieto = _ronda.fase == Tipos.FaseRonda.PREPARACION


func _dar_de_baja(id: int) -> void:
	var jugador: Jugador = jugadores.get(id)
	if jugador != null:
		jugadores.erase(id)
		jugador.queue_free()


func _aplicar_instantanea(datos: Dictionary) -> void:
	var presentes: Array[int] = []
	for alta: Dictionary in datos["jugadores"]:
		presentes.append(alta["id"])
		_dar_de_alta(alta)
	for id: int in jugadores.keys():
		if not presentes.has(id):
			_dar_de_baja(id)
	_anunciar_jugadores()
	if not Red.es_anfitrion():
		robot.colocar(datos["robot"]["posicion"])
	_aplicar_robot(datos["robot"])
	for id: int in datos["avisos"]:
		Eventos.aviso_llamada.emit(id, datos["avisos"][id])
	_ronda.aplicar_instantanea(datos["ronda"])
	for mecanismo: Dictionary in datos["mecanismos"]:
		mecanismos.aplicar(mecanismo)


func _anunciar_jugadores() -> void:
	var lista: Array[Dictionary] = []
	for jugador: Jugador in jugadores.values():
		lista.append({"id": jugador.id_jugador, "indice": jugador.indice,
				"es_anfitrion": jugador.id_jugador == Red.ID_ANFITRION})
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["indice"] < b["indice"])
	if lista != _lista_anunciada:
		_lista_anunciada = lista
		Eventos.jugadores_cambio.emit(lista.duplicate(true))


func _aplicar_robot(datos: Dictionary) -> void:
	# El anfitrion ya lo cambio en su maquina.
	if not Red.es_anfitrion():
		robot.sincronizar(datos["estado"], datos["poseedor"], datos["llamador"], datos["posicion"])
	for jugador: Jugador in jugadores.values():
		jugador.cargando = (datos["estado"] == Tipos.EstadoRobot.CARGADO
				and datos["poseedor"] == jugador.id_jugador)
	var anuncio: Array = [datos["estado"], datos["poseedor"]]
	if anuncio != _robot_anunciado:
		_robot_anunciado = anuncio
		Eventos.robot_cambio.emit(datos["estado"], datos["poseedor"])


func _aplicar_golpe(datos: Dictionary) -> void:
	var atacante: Jugador = jugadores.get(datos["atacante"])
	var victima: Jugador = jugadores.get(datos["victima"])
	if atacante != null:
		atacante.animar_golpe()
	if victima != null:
		victima.recibir_golpe(datos["direccion"])
		Eventos.jugador_golpeado.emit(datos["atacante"], datos["victima"])


## Quien escanea ve al robot; los demas lo ven a el.
func _aplicar_escaneo(id: int, duracion: float) -> void:
	if id == Red.id_local():
		robot.resaltar(duracion)
	elif jugadores.has(id):
		(jugadores[id] as Jugador).resaltar(duracion)
	Eventos.escaneo_iniciado.emit(id, duracion)


func _al_recibir_estado_jugador(id: int, estado: Dictionary) -> void:
	var jugador: Jugador = jugadores.get(id)
	if jugador != null:
		jugador.aplicar_estado_red(estado)


func _al_terminar(motivo: String) -> void:
	Red.ultimo_motivo = motivo
	get_tree().change_scene_to_file(ESCENA_MENU)


# --- Apariciones ---

func _aparicion_jugador(indice: int) -> Transform3D:
	var marcas: Array[Node] = get_tree().get_nodes_in_group(&"aparicion_jugador")
	return (marcas[(indice + _desplazamiento) % marcas.size()] as Node3D).global_transform.translated(
			Vector3.UP * _ALTURA_APARICION)


func _aparicion_robot() -> Vector3:
	return (get_tree().get_first_node_in_group(&"aparicion_robot") as Node3D).global_position \
			+ Vector3.UP * _ALTURA_APARICION
