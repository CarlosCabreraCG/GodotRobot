class_name Jugador
extends CharacterBody3D
## Jugador movido por OrdenesJugador en su instancia duena e interpolado en las demas.
## Las reglas las decide Partida en el anfitrion.

const Visual := preload("res://jugador/visual_jugador.gd")
const EntradaTeclado := preload("res://jugador/entrada_teclado.gd")

const _ACELERACION_SUELO: float = 80.0
const _ACELERACION_AIRE: float = 40.0
const _FRENADO_ATURDIDO: float = 9.0
const _ELEVACION_GOLPE: float = 3.0
const _CAIDA_MAXIMA: float = 30.0
## Salto permitido justo despues de dejar el suelo. No se aplica al cargar: el mapa
## cuenta con que los fosos no se cruzan con el robot en brazos.
const _MARGEN_BORDE: float = 0.1
## Una pulsacion un poco antes de aterrizar tambien salta.
const _MARGEN_PULSACION: float = 0.12
const ALTURA_OJOS: float = 1.6
const _DISTANCIA_CAMARA: float = 4.0
## Desvio del brazo en tercera persona: la camara queda por encima del hombro derecho y
## el cuerpo no tapa lo que hay delante. La direccion de la vista no cambia.
const _DESVIO_CAMARA: Vector3 = Vector3(deg_to_rad(-14.0), deg_to_rad(11.0), 0.0)
## Con la camara mas cerca, el propio cuerpo taparia la vista.
const _DISTANCIA_OCULTAR: float = 1.0

var id_jugador: int = Tipos.NADIE
## Puesto de 0 a 3 asignado por el anfitrion: decide color y aparicion.
var indice: int = 0
var es_local: bool = false
var ordenes: OrdenesJugador = OrdenesJugador.new()
var cargando: bool = false
## No se mueve ni salta, pero puede mirar alrededor.
var quieto: bool = false
var aturdido: bool:
	get:
		return _aturdido_restante > 0.0
var primera_persona: bool = false
## Cuenta las reapariciones para descartar estados enviados antes de la ultima.
var serie: int = 0

var _aturdido_restante: float = 0.0
var _sin_suelo: float = INF
var _pulsacion_salto: float = INF
var _saltar_antes: bool = false
var _posicion_anterior: Vector3 = Vector3.ZERO
var _interpolador: InterpoladorRed = InterpoladorRed.new()
var _posicion_recibida: Vector3 = Vector3.ZERO
var _giro_recibido: float = 0.0

@onready var _visual: Visual = $Visual
@onready var _brazo_camara: SpringArm3D = $BrazoCamara
@onready var _camara: Camera3D = $BrazoCamara/Extremo/Camara


## Debe llamarse antes de anadirlo al arbol.
func configurar(id: int, nuevo_indice: int, local: bool) -> void:
	id_jugador = id
	indice = nuevo_indice
	es_local = local
	name = "Jugador%d" % id


func _ready() -> void:
	add_to_group(&"jugadores")
	collision_layer = Valores.CAPA_JUGADORES
	# Un robot no estorba: solo chocan entre si los jugadores.
	collision_mask = Valores.CAPA_MUNDO | Valores.CAPA_JUGADORES
	_visual.pintar(indice)
	_brazo_camara.collision_mask = Valores.CAPA_MUNDO
	_actualizar_camara()
	_brazo_camara.process_mode = Node.PROCESS_MODE_INHERIT if es_local else Node.PROCESS_MODE_DISABLED
	_camara.current = es_local
	if es_local:
		var entrada := EntradaTeclado.new()
		entrada.name = "EntradaTeclado"
		entrada.jugador = self
		add_child(entrada)


func _physics_process(delta: float) -> void:
	_aturdido_restante = maxf(_aturdido_restante - delta, 0.0)
	if es_local:
		_posicion_anterior = global_position
		_mover(delta)


func _process(delta: float) -> void:
	if not es_local and _interpolador.muestrear():
		global_position = _interpolador.posicion
		ordenes.giro = _interpolador.giro
		ordenes.inclinacion = _interpolador.inclinacion
	var desfase: Vector3 = posicion_visual() - global_position
	_visual.position = desfase
	_visual.animar(self, delta)
	if es_local:
		_brazo_camara.position = desfase + Vector3.UP * ALTURA_OJOS
		var vista: Basis = Basis.from_euler(Vector3(ordenes.inclinacion, ordenes.giro, 0.0))
		_brazo_camara.basis = vista if primera_persona else vista * Basis.from_euler(_DESVIO_CAMARA)
		# En primera persona, Visual deja a la vista solo los brazos que hacen algo.
		_visual.visible = primera_persona or _brazo_camara.get_hit_length() > _DISTANCIA_OCULTAR


## Posicion dibujada: suaviza los pasos de fisica en pantallas de mas de 60 Hz.
func posicion_visual() -> Vector3:
	if not es_local or _posicion_anterior.distance_to(global_position) > 2.0:
		return global_position
	return _posicion_anterior.lerp(global_position, Engine.get_physics_interpolation_fraction())


## Tronco dibujado, con el balanceo de la animacion. El robot en brazos lo acompana.
func soporte_visual() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, ordenes.giro), posicion_visual()) * _visual.soporte()


## Posicion para validar reglas: la ultima conocida, sin el retraso de la interpolacion.
func posicion_confirmada() -> Vector3:
	return global_position if es_local else _posicion_recibida


## Hacia donde mira, en horizontal y con el ultimo giro conocido. Giro 0 es -Z.
func direccion_vista() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, ordenes.giro if es_local else _giro_recibido)


## Si no hay un muro entre el jugador y algo de esa altura apoyado en "pies".
func ve_libre(pies: Vector3, altura: float) -> bool:
	var espacio: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for parte: float in [0.5, 0.9]:
		var rayo := PhysicsRayQueryParameters3D.create(
				posicion_confirmada() + Vector3.UP * Valores.ALTURA_JUGADOR * parte,
				pies + Vector3.UP * altura * parte, Valores.CAPA_MUNDO)
		if espacio.intersect_ray(rayo).is_empty():
			return true
	return false


func alternar_camara() -> void:
	primera_persona = not primera_persona
	_actualizar_camara()
	if es_local:
		Eventos.camara_cambiada.emit(primera_persona)


## Todas las instancias lo aturden; solo la duena aplica el empuje.
func recibir_golpe(direccion: Vector3) -> void:
	_aturdido_restante = Valores.DURACION_ATURDIMIENTO
	if es_local:
		velocity = direccion * Valores.EMPUJE_GOLPE + Vector3.UP * _ELEVACION_GOLPE


func recuperarse() -> void:
	_aturdido_restante = 0.0


func animar_golpe() -> void:
	_visual.golpear()


func colocar(posicion: Vector3, giro: float, nueva_serie: int) -> void:
	serie = nueva_serie
	global_position = posicion
	velocity = Vector3.ZERO
	ordenes.giro = giro
	_posicion_anterior = posicion
	_posicion_recibida = posicion
	_giro_recibido = giro
	_interpolador.reiniciar(posicion, giro)


func obtener_estado_red() -> Dictionary:
	return {"posicion": global_position, "giro": ordenes.giro,
			"inclinacion": ordenes.inclinacion, "serie": serie}


func aplicar_estado_red(estado: Dictionary) -> void:
	var posicion: Variant = estado.get("posicion")
	var giro: Variant = estado.get("giro")
	var inclinacion: Variant = estado.get("inclinacion")
	if es_local or not estado.get("serie") is int or estado["serie"] != serie:
		return
	if not (posicion is Vector3 and giro is float and inclinacion is float):
		return
	if not (posicion.is_finite() and is_finite(giro) and is_finite(inclinacion)):
		return
	_posicion_recibida = posicion
	_giro_recibido = giro
	_interpolador.agregar(posicion, giro, inclinacion)


func _mover(delta: float) -> void:
	var en_suelo: bool = is_on_floor()
	var plano := Vector3(velocity.x, 0.0, velocity.z)
	if aturdido:
		plano = plano.move_toward(Vector3.ZERO, _FRENADO_ATURDIDO * delta)
	else:
		var pedido: Vector2 = Vector2.ZERO if quieto else ordenes.movimiento.limit_length(1.0)
		var rapidez: float = Valores.VELOCIDAD_JUGADOR * (Valores.FACTOR_CARGANDO if cargando else 1.0)
		var objetivo: Vector3 = Vector3(pedido.x, 0.0, -pedido.y).rotated(Vector3.UP, ordenes.giro) * rapidez
		plano = plano.move_toward(objetivo,
				(_ACELERACION_SUELO if en_suelo else _ACELERACION_AIRE) * delta)
	velocity.x = plano.x
	velocity.z = plano.z
	velocity.y = maxf(velocity.y - Valores.GRAVEDAD * delta, -_CAIDA_MAXIMA)
	_saltar_si_procede(en_suelo, delta)
	move_and_slide()


## Mantener pulsado salta en cada aterrizaje.
func _saltar_si_procede(en_suelo: bool, delta: float) -> void:
	_sin_suelo = 0.0 if en_suelo else _sin_suelo + delta
	_pulsacion_salto = 0.0 if ordenes.saltar and not _saltar_antes else _pulsacion_salto + delta
	_saltar_antes = ordenes.saltar
	var quiere: bool = _pulsacion_salto <= _MARGEN_PULSACION or (ordenes.saltar and en_suelo)
	var puede: bool = en_suelo or (not cargando and _sin_suelo <= _MARGEN_BORDE)
	if quieto or aturdido or not quiere or not puede:
		return
	velocity.y = Valores.IMPULSO_SALTO_CARGANDO if cargando else Valores.IMPULSO_SALTO
	# Medio paso de gravedad: la altura es la de la formula con cualquier paso de fisica.
	velocity.y -= Valores.GRAVEDAD * delta * 0.5
	_sin_suelo = INF
	_pulsacion_salto = INF


func _actualizar_camara() -> void:
	_camara.basis = Basis.IDENTITY if primera_persona else Basis.from_euler(_DESVIO_CAMARA).inverse()
	_brazo_camara.spring_length = 0.0 if primera_persona else _DISTANCIA_CAMARA
