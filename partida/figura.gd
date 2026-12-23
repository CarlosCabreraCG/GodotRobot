extends Node3D
## Personaje hecho con las piezas rigidas de un .glb, movidas por codigo. Solo es aspecto:
## deduce el movimiento de su posicion dibujada, asi que se ve igual en todas las instancias
## sin enviar nada por la red.

const Resalte := preload("res://partida/resalte.gd")

const _RIGIDEZ_REBOTE: float = 260.0
const _FRENO_REBOTE: float = 15.0
## Avance del paso, en radianes: cadencia minima y cuanto crece con la velocidad.
const _CADENCIA: Vector2 = Vector2(5.0, 1.6)

## Altura de la cadera, sobre la que se inclinan el tronco y lo que cuelga de el.
var _cadera: Vector3 = Vector3.ZERO
var _piernas: Array[StringName] = [&"PiernaIzquierda", &"PiernaDerecha"]

# Postura pedida en cada fotograma. Los giros son en radianes.
var _meta: Dictionary[StringName, Vector3] = {}
var _meta_tronco: Vector3 = Vector3.ZERO
var _meta_lugar: Vector3 = Vector3.ZERO
var _meta_giro: Vector3 = Vector3.ZERO

# Movimiento medido.
var _tiempo: float = 0.0
var _velocidad: Vector3 = Vector3.ZERO
## Velocidad horizontal vista por el personaje: x derecha, y adelante.
var _marcha: Vector2 = Vector2.ZERO
var _fase: float = 0.0
var _en_aire: bool = false

var _pose: Dictionary[StringName, Vector3] = {}
var _tronco: Vector3 = Vector3.ZERO
var _lugar: Vector3 = Vector3.ZERO
var _giro: Vector3 = Vector3.ZERO
var _apoyo: float = 1.0
var _aplaste: float = 0.0
var _rapidez_aplaste: float = 0.0
var _posicion_previa: Vector3 = Vector3.INF
var _caida: float = 0.0
var _quieto_en_aire: float = 0.0
var _piezas: Dictionary[StringName, MeshInstance3D] = {}
var _reposo: Dictionary[StringName, Vector3] = {}
var _resalte: Resalte
## Esquinas de la suela respecto a la cadera de cada pierna.
var _suelas: Dictionary[StringName, PackedVector3Array] = {}

@onready var _modelo: Node3D = $Modelo


func _ready() -> void:
	for nodo: Node in _modelo.get_children():
		var pieza := nodo as MeshInstance3D
		if pieza != null:
			_piezas[pieza.name] = pieza
			_reposo[pieza.name] = pieza.position
			_pose[pieza.name] = Vector3.ZERO
	for pierna: StringName in _piernas:
		var caja: AABB = _piezas[pierna].get_aabb()
		var centro: Vector3 = caja.get_center()
		# Algo hacia dentro: la suela es redondeada.
		var medio: Vector3 = caja.size * 0.45
		for x: float in [-medio.x, medio.x]:
			for z: float in [-medio.z, medio.z]:
				_suelas.get_or_add(pierna, PackedVector3Array()).append(
						Vector3(centro.x + x, caja.position.y, centro.z + z))
	_cadera = Vector3(0.0, _reposo[_piernas[0]].y, 0.0)


## A traves de las paredes. La marca y las franjas lo distinguen sin depender del color.
func _resaltar(duracion: float, tinte: Color, altura: float, radar: bool) -> void:
	if _resalte == null:
		_resalte = Resalte.new()
		add_child(_resalte)
		_resalte.preparar(_modelo, tinte, altura, radar)
	_resalte.mostrar(duracion)


## Copia el material con ese nombre y lo pone en todas las superficies que lo usan.
func _material_propio(nombre: String) -> StandardMaterial3D:
	var propio: StandardMaterial3D = null
	for nodo: Node in _modelo.find_children("*", "MeshInstance3D", true, false):
		var pieza := nodo as MeshInstance3D
		for i: int in pieza.mesh.get_surface_count():
			var original := pieza.mesh.surface_get_material(i) as StandardMaterial3D
			if original == null or original.resource_name != nombre:
				continue
			if propio == null:
				propio = original.duplicate()
			pieza.set_surface_override_material(i, propio)
	return propio if propio != null else StandardMaterial3D.new()


func _medir(giro: float, delta: float) -> void:
	_tiempo += delta
	if delta <= 0.0:
		return
	if _posicion_previa.is_finite():
		var paso: Vector3 = global_position - _posicion_previa
		# Un paso enorme es un traslado, no una carrera.
		if paso.length() < 2.0:
			_velocidad = _velocidad.lerp(paso / delta, _peso(14.0, delta))
	_posicion_previa = global_position
	var local: Vector3 = _velocidad.rotated(Vector3.UP, -giro)
	_marcha = Vector2(local.x, -local.z)
	var rapidez: float = _marcha.length()
	if rapidez > 0.3:
		_fase = fmod(_fase + (_CADENCIA.x + _CADENCIA.y * rapidez) * delta, TAU)
	_medir_aire(delta)


## Sin suelo bajo los pies y subiendo o bajando. Quieto en un borde no cuenta.
func _medir_aire(delta: float) -> void:
	var estaba: bool = _en_aire
	var rayo := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3,
			global_position + Vector3.DOWN * 0.25, Valores.CAPA_MUNDO)
	if not get_world_3d().direct_space_state.intersect_ray(rayo).is_empty():
		_en_aire = false
	elif absf(_velocidad.y) > 1.0:
		_en_aire = true
		_quieto_en_aire = 0.0
	else:
		_quieto_en_aire += delta
		_en_aire = _en_aire and _quieto_en_aire < 0.2
	if _en_aire:
		_caida = _velocidad.y
	elif estaba:
		_botar(clampf(-_caida * 0.45, 0.0, 5.0))


## Aplasta y estira el modelo un instante: aterrizajes, golpes y cambios de estado.
func _botar(fuerza: float) -> void:
	_rapidez_aplaste += fuerza


## Giros de una zancada para las dos piernas, segun hacia donde se mueve.
func _dar_zancada(amplitud: float) -> void:
	var rapidez: float = _marcha.length()
	if rapidez < 0.3:
		return
	var hacia: Vector2 = _marcha / rapidez
	var tamano: float = amplitud * smoothstep(0.0, 1.0, rapidez / 4.0)
	var vaiven: float = sin(_fase) * tamano
	# De lado, las piernas se abren y se juntan en vez de cruzarse.
	var abre: float = (0.5 + 0.5 * sin(_fase)) * tamano * 0.6 * absf(hacia.x)
	var largo: float = hacia.y if absf(hacia.y) > 0.4 else 0.4
	_meta[_piernas[0]] = Vector3(vaiven * largo, 0.0, -abre)
	_meta[_piernas[1]] = Vector3(-vaiven * largo, 0.0, abre)


func _limpiar_metas() -> void:
	for pieza: StringName in _piezas:
		_meta[pieza] = Vector3.ZERO
	_meta_tronco = Vector3.ZERO
	_meta_lugar = Vector3.ZERO
	_meta_giro = Vector3.ZERO


## Acerca la figura a la postura pedida. "de_pie" apoya la suela mas baja en el suelo.
func _aplicar(delta: float, de_pie: bool, rapidez: float = 22.0) -> void:
	var peso: float = _peso(rapidez, delta)
	for pieza: StringName in _piezas:
		_pose[pieza] = _pose[pieza].lerp(_meta[pieza], peso)
	_tronco = _tronco.lerp(_meta_tronco, peso)
	_lugar = _lugar.lerp(_meta_lugar, peso * 0.7)
	_giro = _giro.lerp(_meta_giro, peso * 0.7)
	_apoyo = lerpf(_apoyo, 1.0 if de_pie else 0.0, peso)

	var paso: float = minf(delta, 0.03)
	_rapidez_aplaste -= (_RIGIDEZ_REBOTE * _aplaste + _FRENO_REBOTE * _rapidez_aplaste) * paso
	_aplaste = clampf(_aplaste + _rapidez_aplaste * paso, -0.2, 0.25)

	var tronco: Transform3D = _transformar_tronco()
	for pieza: StringName in _piezas:
		var propia := Transform3D(Basis.from_euler(_pose[pieza]), _reposo[pieza])
		_piezas[pieza].transform = propia if _piernas.has(pieza) else tronco * propia
	var escala := Vector3(1.0 + _aplaste * 0.4, 1.0 - _aplaste, 1.0 + _aplaste * 0.4)
	_modelo.basis = Basis.from_scale(escala) * Basis.from_euler(_giro)
	_modelo.position = _lugar + Vector3.UP * _altura_de_apoyo() * _apoyo


func _transformar_tronco() -> Transform3D:
	var base: Basis = Basis.from_euler(_tronco)
	return Transform3D(base, _cadera - base * _cadera)


func _altura_de_apoyo() -> float:
	var minimo: float = INF
	for pierna: StringName in _piernas:
		for esquina: Vector3 in _suelas[pierna]:
			minimo = minf(minimo, (_piezas[pierna].transform * esquina).y)
	return -minimo


## Peso de un suavizado que no depende de los FPS.
func _peso(rapidez: float, delta: float) -> float:
	return 1.0 - exp(-rapidez * delta)
