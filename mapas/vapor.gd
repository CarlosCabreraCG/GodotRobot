@tool
class_name Vapor
extends Mecanismo
## Rejilla que suelta una nube. Origen en el suelo, en el centro de la nube.
## Activo = saliendo. La nube es un solo volumen calculado por pixel, no particulas: cuesta
## lo mismo desde fuera que desde dentro.

const _SUBIDA: float = 0.5

@export var medidas: Vector3 = Vector3(6, 3.6, 6)

var _nube: MeshInstance3D
var _material: ShaderMaterial
var _movimiento: Tween
var _cantidad: float = 0.0


func _init() -> void:
	tipo = &"vapor"


func _ready() -> void:
	super()
	_dibujar(_crear_rejilla())
	var caja := BoxMesh.new()
	caja.size = medidas
	# Se dibujan las caras de atras, asi que tambien vale con la camara dentro.
	_material = ShaderMaterial.new()
	_material.shader = load("res://mapas/vapor.gdshader")
	_material.set_shader_parameter("media", medidas / 2.0)
	_material.render_priority = 10
	_nube = _dibujar(caja)
	_nube.material_override = _material
	_nube.position.y = medidas.y / 2.0
	_nube.visible = false


func vapor_en(posicion: Vector3) -> bool:
	if not activo:
		return false
	var local: Vector3 = to_local(posicion)
	return (absf(local.x) <= medidas.x / 2.0 and absf(local.z) <= medidas.z / 2.0
			and local.y >= -0.2 and local.y <= medidas.y)


func _al_cambiar() -> void:
	if _movimiento != null:
		_movimiento.kill()
	_nube.visible = true
	_movimiento = create_tween()
	_movimiento.tween_method(_espesar, _cantidad, 1.0 if activo else 0.0, _SUBIDA)
	if not activo:
		_movimiento.tween_property(_nube, "visible", false, 0.0)


func _espesar(cantidad: float) -> void:
	_cantidad = cantidad
	_material.set_shader_parameter("cantidad", cantidad)


func _duracion_entera() -> float:
	return Valores.DURACION_VAPOR if activo else 0.0


func _nombre() -> String:
	return "VAPOR"


## Volante de valvula.
func _crear_tirador() -> Mesh:
	var obra := Piezas.new()
	var tumbado := Basis(Vector3.RIGHT, PI / 2.0)
	var rojo := Color("d8432c")
	for i: int in 12:
		var giro := Basis(Vector3.BACK, TAU * i / 12.0)
		obra.caja(giro * Vector3(0, 0.25, -0.06), Vector3(0.145, 0.06, 0.06), rojo, giro)
	for i: int in 2:
		obra.caja(Vector3(0, 0, -0.06), Vector3(0.5, 0.06, 0.05), rojo, Basis(Vector3.BACK, PI / 2.0 * i))
	obra.tubo(Vector3(0, 0, -0.04), 0.08, 0.12, _LATON, -1.0, 12, tumbado)
	return obra.terminar()


## Rejilla de laton y contorno punteado que marca hasta donde llega la nube.
func _crear_rejilla() -> Mesh:
	var obra := Piezas.new()
	obra.caja(Vector3(0, 0.004, 0), Vector3(2.4, 0.016, 2.4), _LATON)
	obra.caja(Vector3(0, 0.006, 0), Vector3(2.16, 0.018, 2.16), Color("0b1a1f"))
	for i: int in 7:
		obra.caja(Vector3((i - 3) * 0.3, 0.008, 0), Vector3(0.11, 0.022, 2.16), Color("4d666b"))
	var blanco := Color("b9c8c6")
	for eje: int in 2:
		var largo: float = medidas.x if eje == 0 else medidas.z
		var fondo: float = medidas.z if eje == 0 else medidas.x
		var tramos: int = roundi(largo)
		for i: int in tramos:
			var t: float = (i + 0.5) * largo / tramos - largo / 2.0
			for lado: float in [-1.0, 1.0]:
				var centro := Vector3(t, 0.005, lado * (fondo / 2.0 - 0.04))
				var tam := Vector3(0.5, 0.014, 0.08)
				if eje == 1:
					centro = Vector3(centro.z, centro.y, t)
					tam = Vector3(0.08, 0.014, 0.5)
				obra.caja(centro, tam, blanco)
	return obra.terminar()
