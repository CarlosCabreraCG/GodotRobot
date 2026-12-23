extends RefCounted
## Junta varios volumenes sencillos en una malla con el color en los vertices.

static var _materiales: Dictionary = {}

var _vertices := PackedVector3Array()
var _normales := PackedVector3Array()
var _colores := PackedColorArray()
var _indices := PackedInt32Array()


func caja(centro: Vector3, medidas: Vector3, color: Color, giro: Basis = Basis.IDENTITY) -> void:
	var malla := BoxMesh.new()
	malla.size = medidas
	unir(malla, Transform3D(giro, centro), color)


func tubo(centro: Vector3, radio: float, alto: float, color: Color, radio_alto: float = -1.0,
		lados: int = 16, giro: Basis = Basis.IDENTITY) -> void:
	var malla := CylinderMesh.new()
	malla.bottom_radius = radio
	malla.top_radius = radio if radio_alto < 0.0 else radio_alto
	malla.height = alto
	malla.radial_segments = lados
	malla.rings = 0
	unir(malla, Transform3D(giro, centro), color)


func aro(centro: Vector3, dentro: float, fuera: float, color: Color) -> void:
	var malla := TorusMesh.new()
	malla.inner_radius = dentro
	malla.outer_radius = fuera
	malla.rings = 24
	malla.ring_segments = 8
	unir(malla, Transform3D(Basis.IDENTITY, centro), color)


func terminar() -> ArrayMesh:
	var campos: Array = []
	campos.resize(Mesh.ARRAY_MAX)
	campos[Mesh.ARRAY_VERTEX] = _vertices
	campos[Mesh.ARRAY_NORMAL] = _normales
	campos[Mesh.ARRAY_COLOR] = _colores
	campos[Mesh.ARRAY_INDEX] = _indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, campos)
	malla.surface_set_material(0, pintura(Color.WHITE))
	return malla


## Material compartido que multiplica el color de los vertices. Con luz, ademas brilla;
## con luz negativa, color plano sin sombrear.
static func pintura(color: Color, luz: float = 0.0) -> StandardMaterial3D:
	var clave: String = "%s %.2f" % [color.to_html(), luz]
	if not _materiales.has(clave):
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.albedo_color = color
		material.roughness = 0.6
		if luz < 0.0:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		elif luz > 0.0:
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = luz
		_materiales[clave] = material
	return _materiales[clave]


func unir(malla: Mesh, lugar: Transform3D, color: Color) -> void:
	var datos: Array = malla.surface_get_arrays(0)
	var base: int = _vertices.size()
	_vertices.append_array(lugar * (datos[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	for normal: Vector3 in datos[Mesh.ARRAY_NORMAL]:
		_normales.append((lugar.basis * normal).normalized())
		_colores.append(color)
	for i: int in datos[Mesh.ARRAY_INDEX]:
		_indices.append(base + i)
