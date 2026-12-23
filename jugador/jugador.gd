class_name Jugador
extends CharacterBody3D
## Jugador movido por OrdenesJugador en su instancia duena e interpolado en las demas.
## Las reglas las decide Partida en el anfitrion.

const Visual := preload("res://jugador/visual_jugador.gd")
const Movimiento := preload("res://jugador/movimiento_jugador.gd")
const EntradaTeclado := preload("res://jugador/entrada_teclado.gd")

const _ELEVACION_GOLPE: float = 3.0
const ALTURA_OJOS: float = 1.6
const _OJOS_DESLIZANDO: float = 0.65
## Hueco que la camara deja con el techo, mayor que su plano cercano.
const _MARGEN_TECHO: float = 0.12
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
var postura: Tipos.Postura:
	get:
		return _movimiento.postura
## Velocidad de la cinta que pisa. La pone Partida en cada paso, solo al local.
var empuje: Vector3 = Vector3.ZERO
## Cuenta las reapariciones para descartar estados enviados antes de la ultima.
var serie: int = 0

var _aturdido_restante: float = 0.0
var _movimiento: Movimiento = Movimiento.new(self)
var _altura_ojos: float = ALTURA_OJOS
var _posicion_anterior: Vector3 = Vector3.ZERO
var _interpolador: InterpoladorRed = InterpoladorRed.new()
var _posicion_recibida: Vector3 = Vector3.ZERO
var _giro_recibido: float = 0.0

@onready var _forma: CollisionShape3D = $Forma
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
	# Cada uno cambia la suya al deslizarse.
	_forma.shape = _forma.shape.duplicate()
	_visual.pintar(indice)
	_brazo_camara.collision_mask = Valores.CAPA_MUNDO
	_actualizar_camara()
	_brazo_camara.process_mode = Node.PROCESS_MODE_INHERIT if es_local else Node.PROCESS_MODE_DISABLED
	_camara.current = es_local
	if es_local:
		_movimiento.usado.connect(func(movimiento: StringName) -> void: Eventos.movimiento_usado.emit(movimiento))
		var entrada := EntradaTeclado.new()
		entrada.name = "EntradaTeclado"
		entrada.jugador = self
		add_child(entrada)


func _physics_process(delta: float) -> void:
	_aturdido_restante = maxf(_aturdido_restante - delta, 0.0)
	if es_local:
		_posicion_anterior = global_position
		_movimiento.avanzar(delta)
		ajustar_forma()


func _process(delta: float) -> void:
	if not es_local and _interpolador.muestrear():
		global_position = _interpolador.posicion
		ordenes.giro = _interpolador.giro
		ordenes.inclinacion = _interpolador.inclinacion
	var desfase: Vector3 = posicion_visual() - global_position
	_visual.position = desfase
	_visual.animar(self, delta)
	if es_local:
		_mover_ojos(delta)
		_brazo_camara.position = desfase + Vector3.UP * _altura_ojos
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
	_movimiento.interrumpir()
	if es_local:
		velocity = direccion * Valores.EMPUJE_GOLPE + Vector3.UP * _ELEVACION_GOLPE


func recuperarse() -> void:
	_aturdido_restante = 0.0


func animar_golpe() -> void:
	_visual.golpear()


## Silueta visible a traves de las paredes, solo en esta instancia.
func resaltar(duracion: float) -> void:
	_visual.resaltar(duracion)


func colocar(posicion: Vector3, giro: float, nueva_serie: int) -> void:
	serie = nueva_serie
	global_position = posicion
	velocity = Vector3.ZERO
	ordenes.giro = giro
	_movimiento.reiniciar()
	if is_node_ready():
		ajustar_forma()
	_posicion_anterior = posicion
	_posicion_recibida = posicion
	_giro_recibido = giro
	_interpolador.reiniciar(posicion, giro)


func obtener_estado_red() -> Dictionary:
	return {"posicion": global_position, "giro": ordenes.giro,
			"inclinacion": ordenes.inclinacion, "serie": serie, "postura": postura}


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
	var nueva: Variant = estado.get("postura")
	if nueva is int and Tipos.Postura.values().has(nueva):
		_movimiento.postura = nueva
		ajustar_forma()
	_interpolador.agregar(posicion, giro, inclinacion)


## La capsula de cada postura, con los pies siempre en el mismo sitio.
func ajustar_forma() -> void:
	var alto: float = (Valores.ALTURA_DESLIZANDO if postura == Tipos.Postura.DESLIZANDO
			else Valores.ALTURA_JUGADOR)
	var capsula := _forma.shape as CapsuleShape3D
	if capsula.height != alto:
		capsula.height = alto
		_forma.position.y = alto * 0.5


## Baja y sube con suavidad, pero nunca por encima del techo que tenga.
func _mover_ojos(delta: float) -> void:
	var meta: float = _OJOS_DESLIZANDO if postura == Tipos.Postura.DESLIZANDO else ALTURA_OJOS
	_altura_ojos = lerpf(_altura_ojos, meta, 1.0 - exp(-18.0 * delta))
	var desde: Vector3 = posicion_visual() + Vector3.UP * _OJOS_DESLIZANDO * 0.8
	var techo: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			desde, desde + Vector3.UP * (ALTURA_OJOS + _MARGEN_TECHO), Valores.CAPA_MUNDO))
	if not techo.is_empty():
		_altura_ojos = minf(_altura_ojos, techo["position"].y - posicion_visual().y - _MARGEN_TECHO)


func _actualizar_camara() -> void:
	_camara.basis = Basis.IDENTITY if primera_persona else Basis.from_euler(_DESVIO_CAMARA).inverse()
	_brazo_camara.spring_length = 0.0 if primera_persona else _DISTANCIA_CAMARA
