@tool
extends Node3D
## Dibuja muchas copias de una pieza con una sola llamada de dibujo. Solo visual.
## Al entrar funde los materiales del modelo de arte/ en los vertices, asi que un
## cambio en el .glb se ve sin volver a generar el mapa.

enum Forma { MODELO, LOSA, CUBO, CUNA }

const FLOTANTES_POR_COPIA: int = 16
## Materiales de arte/ que toman el tono de la copia, con su brillo relativo.
const TENIDOS: Dictionary = {"Chapa": 1.0, "ChapaClara": 1.15, "Suelo": 1.0}

@export var forma: Forma = Forma.MODELO
@export var modelo: PackedScene
@export var material: Material
## Por copia: 12 de la transformacion por filas, tono, giro, fase y emision.
@export var copias: PackedFloat32Array

static var _mallas: Dictionary = {}


func _ready() -> void:
	var multiple := MultiMesh.new()
	multiple.transform_format = MultiMesh.TRANSFORM_3D
	multiple.use_custom_data = true
	multiple.mesh = _malla()
	multiple.instance_count = copias.size() / FLOTANTES_POR_COPIA
	multiple.buffer = copias
	var dibujo := MultiMeshInstance3D.new()
	dibujo.multimesh = multiple
	dibujo.material_override = material
	# La sombra la proyecta la malla sencilla "Sombra" del mapa.
	dibujo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dibujo, false, Node.INTERNAL_MODE_BACK)


func _malla() -> ArrayMesh:
	var clave: String = "%d %s" % [forma, modelo.resource_path if modelo else ""]
	if not _mallas.has(clave):
		_mallas[clave] = _fundir()
	return _mallas[clave]


func _fundir() -> ArrayMesh:
	var origen: Mesh
	var raiz: Node
	if forma == Forma.CUBO:
		origen = BoxMesh.new()
	elif forma == Forma.CUNA:
		origen = PrismMesh.new()
		(origen as PrismMesh).left_to_right = 1.0
	else:
		raiz = modelo.instantiate()
		var nodos: Array[Node] = raiz.find_children("*", "MeshInstance3D", true, false)
		origen = ((raiz if raiz is MeshInstance3D else nodos[0]) as MeshInstance3D).mesh
	if origen is PrimitiveMesh:
		(origen as PrimitiveMesh).set("size", Vector3.ONE)
	var vertices := PackedVector3Array()
	var normales := PackedVector3Array()
	var colores := PackedFloat32Array()
	var tinte := PackedVector2Array()
	var acabado := PackedVector2Array()
	var indices := PackedInt32Array()
	for i: int in origen.get_surface_count():
		var datos: Array = origen.surface_get_arrays(i)
		var puntos: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
		var base: int = vertices.size()
		vertices.append_array(puntos)
		normales.append_array(datos[Mesh.ARRAY_NORMAL])
		var color := Color.WHITE
		var tinte_superficie := Vector2(1.0, 1.0)
		var acabado_superficie := Vector2(0.75, 0.0)
		var propio := origen.surface_get_material(i) as BaseMaterial3D
		if propio != null:
			color = propio.albedo_color
			tinte_superficie = Vector2(1.0 if TENIDOS.has(propio.resource_name) else 0.0,
					TENIDOS.get(propio.resource_name, 1.0))
			acabado_superficie = Vector2(propio.roughness, 1.0 if propio.emission_enabled else 0.0)
		# Va en CUSTOM0: Compatibility no respeta COLOR si las copias no llevan color.
		var relleno := PackedColorArray()
		relleno.resize(puntos.size())
		relleno.fill(color)
		if modelo != null and modelo.resource_path.ends_with("bloque_suelo.glb"):
			# Los tornillos que se pisan, oscuros: brillantes llenan el suelo de puntos.
			for v: int in puntos.size():
				if puntos[v].y > -0.01 and tinte_superficie.x == 0.0:
					relleno[v] = color.darkened(0.45)
		colores.append_array(relleno.to_byte_array().to_float32_array())
		var parejas := PackedVector2Array()
		parejas.resize(puntos.size())
		parejas.fill(tinte_superficie)
		tinte.append_array(parejas)
		parejas.fill(acabado_superficie)
		acabado.append_array(parejas)
		var caras: PackedInt32Array = datos[Mesh.ARRAY_INDEX]
		for t: int in range(0, caras.size(), 3):
			# La losa es la parte de arriba del bloque: sin cantos ni fondo, que no se ven.
			if forma == Forma.LOSA and minf(puntos[caras[t]].y,
					minf(puntos[caras[t + 1]].y, puntos[caras[t + 2]].y)) < -0.05:
				continue
			for k: int in 3:
				indices.append(base + caras[t + k])
	if raiz != null:
		raiz.free()
	var campos: Array = []
	campos.resize(Mesh.ARRAY_MAX)
	campos[Mesh.ARRAY_VERTEX] = vertices
	campos[Mesh.ARRAY_NORMAL] = normales
	campos[Mesh.ARRAY_CUSTOM0] = colores
	campos[Mesh.ARRAY_TEX_UV] = tinte
	campos[Mesh.ARRAY_TEX_UV2] = acabado
	campos[Mesh.ARRAY_INDEX] = indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, campos, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return malla
