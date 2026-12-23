@tool
class_name Cinta
extends Mecanismo
## Cinta al ras del suelo. Origen en su centro; en reposo empuja hacia -Z local.
## Activa = invertida.

@export var ancho: float = 2.4
@export var largo: float = 10.0

var _banda: ShaderMaterial


func _init() -> void:
	tipo = &"cinta"


func _ready() -> void:
	super()
	var plano := PlaneMesh.new()
	plano.size = Vector2(ancho, largo)
	_banda = ShaderMaterial.new()
	_banda.shader = load("res://mapas/cinta.gdshader")
	_banda.set_shader_parameter("medidas", plano.size)
	_banda.set_shader_parameter("rapidez", Valores.VELOCIDAD_CINTA)
	var nodo: MeshInstance3D = _dibujar(plano)
	nodo.material_override = _banda
	nodo.position.y = 0.016
	var obra := Piezas.new()
	for lado: float in [-1.0, 1.0]:
		obra.caja(Vector3(lado * (ancho / 2.0 - 0.05), 0.0, 0), Vector3(0.1, 0.05, largo), _LATON)
		obra.caja(Vector3(0, 0.0, lado * (largo / 2.0 - 0.05)), Vector3(ancho, 0.052, 0.1), _PETROLEO)
	_dibujar(obra.terminar())


## Solo a quien la pisa: en el aire no empuja.
func empuje_en(posicion: Vector3) -> Vector3:
	var local: Vector3 = to_local(posicion)
	if absf(local.x) > ancho / 2.0 or absf(local.z) > largo / 2.0 or local.y < -0.2 or local.y > 0.25:
		return Vector3.ZERO
	return global_basis.z.normalized() * Valores.VELOCIDAD_CINTA * (1.0 if activo else -1.0)


func _al_cambiar() -> void:
	_banda.set_shader_parameter("sentido", -1.0 if activo else 1.0)


func _duracion_entera() -> float:
	return Valores.RECARGA_CINTA


func _nombre() -> String:
	return "CINTA"


## Palanca con pomo; al invertir la cinta gira un cuarto de vuelta.
func _crear_tirador() -> Mesh:
	var obra := Piezas.new()
	obra.caja(Vector3(0, 0.1, -0.02), Vector3(0.09, 0.44, 0.07), _PETROLEO)
	obra.caja(Vector3(0, 0.3, -0.05), Vector3(0.3, 0.13, 0.12), Color("e06c2a"))
	return obra.terminar()
