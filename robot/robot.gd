class_name Robot
extends CharacterBody3D
## Cuerpo del robot. El anfitrion lo mueve segun su maquina de estados; los clientes
## lo interpolan. En brazos, cada instancia lo pega a su copia del cargador.

const Visual := preload("res://robot/visual_robot.gd")

const _DISTANCIA_SEGUIR: float = 1.6
const _DESNIVEL_SEGUIR: float = 1.0
const _ACELERACION: float = 50.0
## La malla da por transitables los bordes de hasta 0,2 m. Con el limite normal de 45
## grados, el fondo redondeado de la capsula los trataria como un muro.
const _ANGULO_SUELO: float = deg_to_rad(66.0)
const _CAIDA_LENTA: float = 4.0
const _CAIDA_MAXIMA: float = 30.0
const _VELOCIDAD_TREPAR: float = 5.0
const _VELOCIDAD_BAJAR: float = 5.0
const _DURACION_SALTO_MINIMA: float = 0.45
const _ALTURA_SALTO: float = 0.7
## Sin avanzar esta distancia en este tiempo, esta atascado.
const _TIEMPO_ATASCO: float = 2.0
const _AVANCE_ATASCO: float = 0.6
const _INTERVALO_RUTA: float = 0.2
const _INTERVALO_RUMBO: float = 0.8
const _DISTANCIA_RUMBO: float = 5.0
## Respecto al cargador: hacia delante y hacia arriba.
const _BRAZOS: Vector2 = Vector2(0.5, 0.3)
## Al trepar va a la espalda, para no meterse en la pared.
const _ESPALDA: Vector2 = Vector2(-0.45, 0.5)

var maquina: MaquinaRobot = MaquinaRobot.new()
var estado: Tipos.EstadoRobot:
	get:
		return maquina.estado
var poseedor_id: int:
	get:
		return maquina.poseedor_id
## id -> Jugador. Es el mismo diccionario de Partida.
var jugadores: Dictionary = {}
## Los pone Partida en cada paso, en el anfitrion: lo que lo arrastran las cintas y si lo frena el vapor.
var empuje: Vector3 = Vector3.ZERO
var en_vapor: bool = false

var _giro: float = 0.0
var _posicion_anterior: Vector3 = Vector3.ZERO
var _interpolador: InterpoladorRed = InterpoladorRed.new()
## 0 en brazos, 1 a la espalda. Solo el dibujo.
var _a_la_espalda: float = 0.0
var _cargador_id: int = Tipos.NADIE
var _tiempo_ruta: float = 0.0
var _tiempo_rumbo: float = 0.0
var _rumbo: Vector3 = Vector3.ZERO
var _tiempo_atasco: float = 0.0
var _referencia_atasco: Vector3 = Vector3.ZERO
## Enlace que recorre ahora. Vacio si anda por la malla.
var _cruce: PackedVector3Array = []
var _cruce_trepa: bool = false
var _cruce_duracion: float = 0.0
var _cruce_tiempo: float = 0.0

var _en_brazos := Transform3D(Basis.IDENTITY, Vector3(0.0, _BRAZOS.y, -_BRAZOS.x))
var _en_espalda := Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, _ESPALDA.y, -_ESPALDA.x))

@onready var _agente: NavigationAgent3D = $Agente
@onready var _visual: Visual = $Visual


func _ready() -> void:
	add_to_group(&"robot")
	collision_layer = Valores.CAPA_ROBOT
	collision_mask = Valores.CAPA_MUNDO
	floor_max_angle = _ANGULO_SUELO
	_agente.link_reached.connect(_al_alcanzar_enlace)
	maquina.estado_cambiado.connect(_al_cambiar_estado)


func _physics_process(delta: float) -> void:
	_posicion_anterior = global_position
	if estado == Tipos.EstadoRobot.CARGADO:
		_pegar_al_cargador()
	elif Red.es_anfitrion():
		if _cruce.is_empty():
			_decidir_movimiento(delta)
		else:
			_avanzar_cruce(delta)


func _process(delta: float) -> void:
	var dibujada: Vector3 = global_position
	var cargador: Jugador = _jugador(poseedor_id) if estado == Tipos.EstadoRobot.CARGADO else null
	if estado == Tipos.EstadoRobot.CARGADO:
		if cargador != null:
			dibujada = cargador.posicion_visual() + _desfase_en_brazos(cargador)
			_giro = cargador.ordenes.giro
	elif not Red.es_anfitrion():
		if _interpolador.muestrear():
			global_position = _interpolador.posicion
			_giro = _interpolador.giro
		dibujada = global_position
	elif _posicion_anterior.distance_to(global_position) < 2.0:
		dibujada = _posicion_anterior.lerp(global_position, Engine.get_physics_interpolation_fraction())
	_visual.global_position = dibujada
	_visual.animar(estado, _giro, delta)
	if cargador != null:
		var meta: float = 1.0 if cargador.postura == Tipos.Postura.TREPANDO else 0.0
		_a_la_espalda = lerpf(_a_la_espalda, meta, 1.0 - exp(-16.0 * delta))
		# Solo el dibujo: acompana el vaiven de quien lo lleva, para no cruzarse con sus brazos.
		_visual.global_transform = (cargador.soporte_visual()
				* _en_brazos.interpolate_with(_en_espalda, _a_la_espalda))


func colocar(posicion: Vector3) -> void:
	global_position = posicion
	velocity = Vector3.ZERO
	_posicion_anterior = posicion
	_cruce.clear()
	_interpolador.reiniciar(posicion, _giro)


## Silueta visible a traves de las paredes, solo en esta instancia.
func resaltar(duracion: float) -> void:
	_visual.resaltar(duracion)


func obtener_estado_red() -> Dictionary:
	return {"posicion": global_position, "giro": _giro}


func aplicar_estado_red(datos: Dictionary) -> void:
	if estado != Tipos.EstadoRobot.CARGADO:
		_interpolador.agregar(datos["posicion"], datos["giro"])


## Estado confirmado por el anfitrion, con la posicion que tenia al cambiar.
func sincronizar(nuevo: Tipos.EstadoRobot, poseedor: int, llamador: int, posicion: Vector3) -> void:
	var estaba_cargado: bool = estado == Tipos.EstadoRobot.CARGADO
	maquina.sincronizar(nuevo, poseedor, llamador)
	if estaba_cargado:
		colocar(posicion)


func _jugador(id: int) -> Jugador:
	return jugadores.get(id) as Jugador


func _al_cambiar_estado(anterior: Tipos.EstadoRobot, nuevo: Tipos.EstadoRobot) -> void:
	_tiempo_ruta = 0.0
	_tiempo_rumbo = 0.0
	_reiniciar_atasco()
	if nuevo == Tipos.EstadoRobot.CARGADO:
		_cargador_id = poseedor_id
	# En brazos no choca ni activa zonas: manda el cargador.
	collision_layer = 0 if nuevo == Tipos.EstadoRobot.CARGADO else Valores.CAPA_ROBOT
	# Los demas estados terminan el salto para no caer a mitad de un foso.
	if nuevo == Tipos.EstadoRobot.CARGADO or nuevo == Tipos.EstadoRobot.APAGADO:
		_cruce.clear()
		velocity = Vector3.ZERO
	if anterior == Tipos.EstadoRobot.CARGADO and Red.es_anfitrion():
		_dejar_en_el_suelo()


# --- En brazos ---

func _desfase_en_brazos(cargador: Jugador) -> Vector3:
	var lugar: Vector2 = _ESPALDA if cargador.postura == Tipos.Postura.TREPANDO else _BRAZOS
	return (Vector3.FORWARD.rotated(Vector3.UP, cargador.ordenes.giro) * lugar.x
			+ Vector3.UP * lugar.y)


func _pegar_al_cargador() -> void:
	var cargador: Jugador = _jugador(poseedor_id)
	if cargador != null:
		global_position = cargador.global_position + _desfase_en_brazos(cargador)


## Sale del hueco del cargador hacia delante, sin atravesar muros.
func _dejar_en_el_suelo() -> void:
	var cargador: Jugador = _jugador(_cargador_id)
	if cargador == null:
		return
	colocar(cargador.posicion_confirmada() + Vector3.UP * 0.05)
	move_and_collide(cargador.direccion_vista() * _BRAZOS.x)


# --- Movimiento en el anfitrion ---

func _decidir_movimiento(delta: float) -> void:
	var deseada: Vector3 = Vector3.ZERO
	match estado:
		Tipos.EstadoRobot.SIGUIENDO:
			deseada = _seguir(delta)
		Tipos.EstadoRobot.LLAMADO:
			deseada = _acudir(delta)
		Tipos.EstadoRobot.CONFUNDIDO:
			deseada = _vagar(delta)
	if not _cruce.is_empty():
		return
	var plano: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(deseada, _ACELERACION * delta)
	var caida: float = _CAIDA_MAXIMA if estado == Tipos.EstadoRobot.APAGADO else _CAIDA_LENTA
	velocity = Vector3(plano.x, maxf(velocity.y - Valores.GRAVEDAD * delta, -caida), plano.z)
	_mirar_hacia(plano, delta)
	var arrastre: Vector3 = empuje if is_on_floor() else Vector3.ZERO
	velocity += arrastre
	move_and_slide()
	velocity -= arrastre


func _seguir(delta: float) -> Vector3:
	var dueno: Jugador = _jugador(poseedor_id)
	if dueno == null:
		return Vector3.ZERO
	var destino: Vector3 = dueno.posicion_confirmada()
	if global_position.distance_to(destino) > Valores.DISTANCIA_PERDER_ROBOT:
		maquina.perder_seguimiento()
		return Vector3.ZERO
	var separacion: Vector3 = destino - global_position
	if Vector2(separacion.x, separacion.z).length() < _DISTANCIA_SEGUIR \
			and absf(separacion.y) < _DESNIVEL_SEGUIR and dueno.ve_libre(global_position, Valores.ALTURA_ROBOT):
		_reiniciar_atasco()
		return Vector3.ZERO
	# Tambien cuenta como atasco que el poseedor este donde no hay ruta.
	if _vigilar_atasco(delta):
		maquina.perder_seguimiento()
		return Vector3.ZERO
	return _hacia(destino, Valores.VELOCIDAD_ROBOT_SIGUIENDO, delta)


func _acudir(delta: float) -> Vector3:
	var llamador: Jugador = _jugador(maquina.llamador_id)
	if llamador == null:
		return Vector3.ZERO
	var destino: Vector3 = llamador.posicion_confirmada()
	if global_position.distance_to(destino) <= Valores.DISTANCIA_LLEGADA_LLAMADA:
		maquina.llegar_a_llamador()
		return Vector3.ZERO
	# Una puerta cerrada o cualquier otro corte sin rodeo posible.
	if _vigilar_atasco(delta):
		maquina.devolver_a_espera()
		return Vector3.ZERO
	return _hacia(destino, Valores.VELOCIDAD_ROBOT_LLAMADO, delta)


## Cambia de rumbo a menudo, siempre hacia puntos de la malla.
func _vagar(delta: float) -> Vector3:
	_tiempo_rumbo -= delta
	if _tiempo_rumbo <= 0.0:
		_tiempo_rumbo = _INTERVALO_RUMBO
		_tiempo_ruta = 0.0
		var mapa: RID = _agente.get_navigation_map()
		if NavigationServer3D.map_get_iteration_id(mapa) == 0:
			return Vector3.ZERO
		for intento: int in 5:
			var lado: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * _DISTANCIA_RUMBO
			_rumbo = NavigationServer3D.map_get_closest_point(mapa, global_position + lado)
			if _rumbo.distance_to(global_position) > _DISTANCIA_RUMBO * 0.5:
				break
	return _hacia(_rumbo, Valores.VELOCIDAD_ROBOT_CONFUNDIDO, delta)


## Velocidad horizontal para acercarse al destino por la malla. Puede iniciar un cruce.
func _hacia(destino: Vector3, rapidez: float, delta: float) -> Vector3:
	_tiempo_ruta -= delta
	if _tiempo_ruta <= 0.0:
		_tiempo_ruta = _INTERVALO_RUTA
		_agente.target_position = destino
	if en_vapor:
		rapidez *= Valores.FACTOR_ROBOT_VAPOR
	var siguiente: Vector3 = _agente.get_next_path_position()
	if not _cruce.is_empty() or _agente.is_navigation_finished():
		return Vector3.ZERO
	var separacion: Vector3 = siguiente - global_position
	separacion.y = 0.0
	return separacion.normalized() * minf(rapidez, separacion.length() / delta)


func _mirar_hacia(direccion: Vector3, delta: float) -> void:
	if Vector2(direccion.x, direccion.z).length() > 0.3:
		_giro = rotate_toward(_giro, atan2(-direccion.x, -direccion.z), 12.0 * delta)


func _reiniciar_atasco() -> void:
	_tiempo_atasco = 0.0
	_referencia_atasco = global_position


func _vigilar_atasco(delta: float) -> bool:
	if global_position.distance_to(_referencia_atasco) > _AVANCE_ATASCO:
		_reiniciar_atasco()
	_tiempo_atasco += delta
	return _tiempo_atasco >= _TIEMPO_ATASCO


# --- Enlaces de salto y trepada ---

func _al_alcanzar_enlace(detalles: Dictionary) -> void:
	var inicio: Vector3 = global_position
	var fin: Vector3 = detalles["link_exit_position"]
	var enlace: Node = detalles.get("owner") as Node
	_cruce_trepa = enlace != null and enlace.is_in_group(&"enlace_trepar")
	_cruce_tiempo = 0.0
	velocity = Vector3.ZERO
	var rapidez: float = Valores.VELOCIDAD_ROBOT_SIGUIENDO
	match estado:
		Tipos.EstadoRobot.LLAMADO:
			rapidez = Valores.VELOCIDAD_ROBOT_LLAMADO
		Tipos.EstadoRobot.CONFUNDIDO:
			rapidez = Valores.VELOCIDAD_ROBOT_CONFUNDIDO
	if _cruce_trepa:
		# Sube o baja pegado a la pared, que esta junto al extremo inferior.
		var abajo: Vector3 = inicio if inicio.y < fin.y else fin
		var arriba: Vector3 = fin if inicio.y < fin.y else inicio
		var hacia_pared := Vector3(arriba.x - abajo.x, 0.0, arriba.z - abajo.z).limit_length(0.3)
		var pie: Vector3 = abajo + hacia_pared
		var cima := Vector3(pie.x, arriba.y + 0.1, pie.z)
		_cruce = [abajo, pie, cima, arriba]
		if inicio.y >= fin.y:
			_cruce.reverse()
		_cruce_duracion = _largo(_cruce) / _VELOCIDAD_TREPAR
	else:
		_cruce = [inicio, fin]
		var horizontal: float = Vector2(fin.x - inicio.x, fin.z - inicio.z).length()
		_cruce_duracion = maxf(maxf(horizontal / rapidez, _DURACION_SALTO_MINIMA),
				(inicio.y - fin.y) / _VELOCIDAD_BAJAR)


func _avanzar_cruce(delta: float) -> void:
	_cruce_tiempo += delta
	var avance: float = minf(_cruce_tiempo / _cruce_duracion, 1.0)
	_mirar_hacia(_cruce[-1] - _cruce[0], delta)
	global_position = _punto_trepada(avance) if _cruce_trepa else _punto_salto(avance)
	if avance >= 1.0:
		_cruce.clear()
		_tiempo_ruta = 0.0
		_reiniciar_atasco()


## Al subir gana antes la altura y al bajar se separa antes del borde, para no atravesarlo.
func _punto_salto(avance: float) -> Vector3:
	var inicio: Vector3 = _cruce[0]
	var fin: Vector3 = _cruce[1]
	var pronto: float = 1.0 - (1.0 - avance) * (1.0 - avance)
	var baja: bool = fin.y < inicio.y - 0.5
	var punto: Vector3 = inicio.lerp(fin, pronto if baja else avance)
	punto.y = lerpf(inicio.y, fin.y, avance * avance if baja else pronto) + 4.0 * _ALTURA_SALTO * avance * (1.0 - avance)
	return punto


func _punto_trepada(avance: float) -> Vector3:
	var falta: float = _largo(_cruce) * avance
	for i: int in range(1, _cruce.size()):
		var tramo: float = _cruce[i - 1].distance_to(_cruce[i])
		if falta <= tramo and tramo > 0.0:
			return _cruce[i - 1].lerp(_cruce[i], falta / tramo)
		falta -= tramo
	return _cruce[-1]


func _largo(puntos: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in range(1, puntos.size()):
		total += puntos[i - 1].distance_to(puntos[i])
	return total
