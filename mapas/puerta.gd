@tool
class_name Puerta
extends Mecanismo
## Persiana que cae en un vano. Origen en el suelo, en el centro del vano; x a lo ancho.
## El muro y el dintel son del mapa. Activa = cerrada.

const ANCHO: float = 3.0
const ALTO: float = 2.7
const _GRUESO: float = 0.3
const _ASOMA: float = 0.16

## Tramo de malla que cruza el vano, en coordenadas locales. Lo calcula generar_mapa_gris.gd.
@export var paso: NavigationMesh

var _forma: CollisionShape3D
var _region: NavigationRegion3D
var _hoja: MeshInstance3D
var _movimiento: Tween


func _init() -> void:
	tipo = &"puerta"


func _ready() -> void:
	super()
	var cuerpo := StaticBody3D.new()
	cuerpo.collision_layer = Valores.CAPA_MUNDO
	cuerpo.collision_mask = 0
	add_child(cuerpo, false, Node.INTERNAL_MODE_BACK)
	var caja := BoxShape3D.new()
	caja.size = Vector3(ANCHO, ALTO, _GRUESO)
	_forma = CollisionShape3D.new()
	_forma.shape = caja
	_forma.position.y = ALTO / 2.0
	_forma.disabled = true
	cuerpo.add_child(_forma)
	_region = NavigationRegion3D.new()
	_region.navigation_mesh = paso
	add_child(_region, false, Node.INTERNAL_MODE_BACK)
	_hoja = _dibujar(_crear_hoja())
	_hoja.material_override = _franjas()
	_hoja.position.y = ALTO - _ASOMA
	set_physics_process(false)


func despejado() -> bool:
	var consulta := PhysicsShapeQueryParameters3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(ANCHO, ALTO, _GRUESO + 0.1)
	consulta.shape = caja
	consulta.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * ALTO / 2.0)
	consulta.collision_mask = Valores.CAPA_JUGADORES | Valores.CAPA_ROBOT
	return get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty()


func _al_cambiar() -> void:
	_region.enabled = not activo
	if activo:
		# En esta instancia puede quedar alguien en el hueco: cae cuando salga.
		set_physics_process(true)
	else:
		set_physics_process(false)
		_forma.set_deferred("disabled", true)
		_mover(ALTO - _ASOMA, 0.35)


func _physics_process(_delta: float) -> void:
	if despejado():
		set_physics_process(false)
		_forma.disabled = false
		_mover(0.0, 0.18)


func _mover(altura: float, duracion: float) -> void:
	if _movimiento != null:
		_movimiento.kill()
	_movimiento = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_movimiento.tween_property(_hoja, "position:y", altura, duracion)


func _duracion_entera() -> float:
	return Valores.DURACION_PUERTA_CERRADA if activo else Valores.RECARGA_PUERTA


func _nombre() -> String:
	return "PUERTA"


func _crear_tirador() -> Mesh:
	var obra := Piezas.new()
	var tumbado := Basis(Vector3.RIGHT, PI / 2.0)
	obra.tubo(Vector3(0, 0, 0.0), 0.24, 0.08, _PETROLEO, -1.0, 16, tumbado)
	obra.tubo(Vector3(0, 0, -0.05), 0.18, 0.1, Color("d8432c"), -1.0, 16, tumbado)
	return obra.terminar()


func _crear_hoja() -> Mesh:
	var obra := Piezas.new()
	for i: int in 9:
		var paso_lama: float = ALTO / 9.0
		obra.caja(Vector3(0, (i + 0.5) * paso_lama, 0), Vector3(ANCHO - 0.02, paso_lama * 0.92, 0.22), Color.WHITE)
	obra.caja(Vector3(0, ALTO / 2.0, 0), Vector3(ANCHO - 0.04, ALTO - 0.02, 0.16), Color.WHITE)
	return obra.terminar()


func _franjas() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://mapas/franjas.gdshader")
	return material
