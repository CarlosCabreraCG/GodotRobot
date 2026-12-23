extends Node3D
## Resalta a un personaje a traves de las paredes durante el escaneo. Solo es aspecto.

const _Silueta: Shader = preload("res://partida/silueta.gdshader")
const _Marca: Shader = preload("res://partida/marca_resalte.gdshader")
const _APAGADO: float = 0.4

var _restante: float = 0.0
var _materiales: Array[ShaderMaterial] = []
var _mallas: Array[GeometryInstance3D] = []


## "altura" es la de la marca. "radar" la distingue: ondas para quien escanea, diana para el robot.
func preparar(modelo: Node3D, tinte: Color, altura: float, radar: bool) -> void:
	for nodo: Node in modelo.find_children("*", "GeometryInstance3D", true, false):
		_mallas.append(nodo as GeometryInstance3D)
	var marca := MeshInstance3D.new()
	marca.mesh = QuadMesh.new()
	marca.position.y = altura
	# El tamano lo decide el sombreador, que tambien la dibuja fuera de su caja.
	marca.extra_cull_margin = 16.0
	marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marca.material_override = _material(_Marca, tinte, 11)
	(marca.material_override as ShaderMaterial).set_shader_parameter(&"radar", radar)
	add_child(marca)
	_material(_Silueta, tinte, 10)
	hide()


func mostrar(duracion: float) -> void:
	_restante = maxf(duracion, 0.0)
	visible = _restante > 0.0
	for malla: GeometryInstance3D in _mallas:
		malla.material_overlay = _materiales[1] if visible else null


func _process(delta: float) -> void:
	if not visible:
		return
	_restante -= delta
	for material: ShaderMaterial in _materiales:
		material.set_shader_parameter(&"fuerza", clampf(_restante / _APAGADO, 0.0, 1.0))
	if _restante <= 0.0:
		mostrar(0.0)


func _material(sombreador: Shader, tinte: Color, prioridad: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = sombreador
	material.render_priority = prioridad
	material.set_shader_parameter(&"tinte", tinte)
	_materiales.append(material)
	return material
