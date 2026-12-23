extends SceneTree
## Genera mapa_gris.tscn y su malla de navegacion. Sobrescribe ambos archivos:
## los cambios se hacen aqui, no en la escena.
##
##   ../Godot_v4.7.1-stable_win64_console.exe --headless --path . --script res://mapas/generar_mapa_gris.gd
##
## MEDIDAS (de compartido/valores.gd; si cambian, _validar_medidas avisa)
##   altura = impulso^2 / (2 * gravedad); alcance = velocidad * 2 * impulso / gravedad
##                    altura   alcance en llano
##   Sin carga        1,60 m   7,00 * 0,80 = 5,60 m
##   Cargando         1,06 m   4,55 * 0,65 = 2,96 m
##   A 60 pasos/s la altura real baja unos 0,06 m. El borde redondeado de la
##   capsula puede sumar unos 0,12 m de altura y 0,57 m de alcance (0,28 por borde).
##
##   Foso de 4,2 m: sin carga sobran 1,4 m; cargando faltan 1,24 m (0,67 contando bordes).
##   Primer escalon de 1,3 m: sin carga sobran 0,23 m; cargando faltan 0,18 m contando bordes.
##   Escalones siguientes: 1,1 m y 0,6 m.
##   Alturas de 3 m entre niveles: solo por rampa, escalones o trepada.
##   Muros de 5 m: no se suben desde 3 m (3 + 1,6 = 4,6). Desde 6 m se llega a
##   una altura de 5 m a 6,4 m de distancia (3,5 cargando): los muros mas cercanos miden 8 m.
##
## PLANO (x al este, z al sur). Recorrido alto:
##   rampa oeste -> terraza azul (3) -> rampa -> azul alta (6) -> puente -> torre naranja (6)
##   -> rampa -> terraza violeta (3) -> rampa sur -> suelo. El puente deja 5,6 m libres debajo.

const Medidas := preload("res://compartido/valores.gd")
const RUTA_ESCENA := "res://mapas/mapa_gris.tscn"
const RUTA_MALLA := "res://mapas/mapa_gris_navegacion.tres"

const LADO := 25.0
const GROSOR := 0.6
const NIVEL_1 := 3.0
const NIVEL_2 := 6.0
const MURO := 5.0
const MURO_ALTO := 8.0
const ESCALON_1 := 1.3
const ESCALON_2 := 2.4
const FOSO_X1 := -10.0
const FOSO_X2 := 12.0
const FOSO_Z1 := 8.0
const FOSO_Z2 := 12.2

## Recast deja la malla entre 0,3 y 0,4 m por encima del suelo; se baja al guardarla.
const DESFASE_MALLA := 0.3

const COLORES: Dictionary = {
	"suelo": Color(0.62, 0.63, 0.65),
	"muro": Color(0.33, 0.35, 0.39),
	"azul": Color(0.30, 0.52, 0.85),
	"naranja": Color(0.92, 0.52, 0.20),
	"violeta": Color(0.62, 0.42, 0.80),
	"escalon": Color(0.95, 0.82, 0.25),
	"trepable": Color(0.25, 0.75, 0.35),
	"foso": Color(0.75, 0.12, 0.10),
	"norte": Color(0.45, 0.55, 0.72),
	"este": Color(0.74, 0.56, 0.42),
	"sur": Color(0.72, 0.44, 0.44),
	"oeste": Color(0.44, 0.64, 0.62),
}

var _raiz: Node3D
var _region: NavigationRegion3D
var _geometria: Node3D
var _enlaces: Node3D
var _materiales: Dictionary = {}
var _solidos: Array[Dictionary] = []


func _initialize() -> void:
	_generar.call_deferred()


func _generar() -> void:
	if not _validar_medidas():
		quit(1)
		return
	_raiz = Node3D.new()
	_raiz.name = "MapaGris"
	_raiz.set_script(load("res://mapas/mapa.gd"))
	_region = NavigationRegion3D.new()
	_region.name = "Navegacion"
	_region.navigation_mesh = _crear_malla()
	_raiz.add_child(_region)
	_geometria = _grupo("Geometria", _region)
	_enlaces = _grupo("Enlaces", _raiz)
	_crear_suelo()
	_crear_alturas()
	_crear_muros()
	_crear_escalones()
	_crear_enlaces()
	_crear_apariciones()
	_crear_fuera_del_mapa()
	_crear_ambiente()

	root.add_child(_raiz)
	await physics_frame
	_region.bake_navigation_mesh(false)
	_limpiar_malla(_region.navigation_mesh)
	var malla: NavigationMesh = _region.navigation_mesh
	var error: Error = ResourceSaver.save(malla, RUTA_MALLA)
	malla.take_over_path(RUTA_MALLA)
	_asignar_dueno(_raiz)
	var escena := PackedScene.new()
	if error == OK:
		error = escena.pack(_raiz)
	if error == OK:
		error = ResourceSaver.save(escena, RUTA_ESCENA)
	print("Mapa generado: %s, %d poligonos" % [error_string(error), malla.get_polygon_count()])
	_raiz.queue_free()
	await process_frame
	quit(0 if error == OK and malla.get_polygon_count() > 0 else 1)


## Comprueba que las cotas siguen siendo validas con los valores actuales.
func _validar_medidas() -> bool:
	var g: float = Medidas.GRAVEDAD
	var alto_libre: float = pow(Medidas.IMPULSO_SALTO, 2) / (2.0 * g)
	var alto_carga: float = pow(Medidas.IMPULSO_SALTO_CARGANDO, 2) / (2.0 * g)
	var lejos_libre: float = Medidas.VELOCIDAD_JUGADOR * 2.0 * Medidas.IMPULSO_SALTO / g
	var lejos_carga: float = (Medidas.VELOCIDAD_JUGADOR * Medidas.FACTOR_CARGANDO
			* 2.0 * Medidas.IMPULSO_SALTO_CARGANDO / g)
	var ancho: float = FOSO_Z2 - FOSO_Z1
	print("Salto libre %.2f x %.2f m, cargando %.2f x %.2f m, foso %.2f m"
			% [alto_libre, lejos_libre, alto_carga, lejos_carga, ancho])
	var valido: bool = true
	if lejos_libre < ancho + 1.0:
		push_error("El foso queda demasiado ancho para saltarlo sin carga")
		valido = false
	if lejos_carga + 0.57 > ancho - 0.4:
		push_error("El foso queda demasiado estrecho: se cruzaria cargando")
		valido = false
	if alto_libre < ESCALON_1 + 0.2 or alto_carga + 0.12 > ESCALON_1:
		push_error("El primer escalon ya no separa ir libre de ir cargando")
		valido = false
	if NIVEL_1 + alto_libre > MURO - 0.2 or NIVEL_2 + alto_libre > MURO_ALTO - 0.2:
		push_error("Se podria subir a los muros")
		valido = false
	return valido


func _crear_malla() -> NavigationMesh:
	var malla := NavigationMesh.new()
	malla.cell_size = 0.2
	malla.cell_height = 0.2
	malla.agent_radius = 0.4
	malla.agent_height = 1.2
	malla.agent_max_climb = 0.2
	malla.agent_max_slope = 40.0
	malla.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	malla.geometry_collision_mask = Medidas.CAPA_MUNDO
	return malla


func _crear_suelo() -> void:
	var b: float = LADO + GROSOR
	_caja("SueloNorte", "suelo", -b, b, -8, 0, -b, FOSO_Z1)
	_caja("SueloSur", "suelo", -b, b, -8, 0, FOSO_Z2, b)
	_caja("SueloOeste", "suelo", -b, FOSO_X1, -8, 0, FOSO_Z1, FOSO_Z2)
	_caja("SueloEste", "suelo", FOSO_X2, b, -8, 0, FOSO_Z1, FOSO_Z2)
	# Fondo solo visual: quien cae sigue hasta la zona fuera_del_mapa.
	_franja("FondoFoso", FOSO_X1, FOSO_X2, FOSO_Z1, FOSO_Z2, -7.9)
	# Borde pintado para ver el foso desde la altura del jugador.
	_franja("BordeFosoNorte", FOSO_X1 - 0.4, FOSO_X2, FOSO_Z1 - 0.4, FOSO_Z1, 0.01)
	_franja("BordeFosoSur", FOSO_X1 - 0.4, FOSO_X2, FOSO_Z2, FOSO_Z2 + 0.4, 0.01)
	_franja("BordeFosoOeste", FOSO_X1 - 0.4, FOSO_X1, FOSO_Z1, FOSO_Z2, 0.01)


## Plano horizontal rojo sin colision.
func _franja(nombre: String, x1: float, x2: float, z1: float, z2: float, y: float) -> void:
	var franja := MeshInstance3D.new()
	franja.name = nombre
	var plano := PlaneMesh.new()
	plano.size = Vector2(x2 - x1, z2 - z1)
	franja.mesh = plano
	franja.material_override = _material("foso")
	franja.position = Vector3((x1 + x2) / 2.0, y, (z1 + z2) / 2.0)
	_geometria.add_child(franja)


func _crear_alturas() -> void:
	_rampa("RampaOeste", "azul", -20, -15, 0, NIVEL_1, -10, -3, true)
	_caja("TerrazaAzul", "azul", -20, -4, 0, NIVEL_1, -19, -10)
	_rampa("RampaAzul", "azul", -16, -9, NIVEL_1, NIVEL_2, -19, -14, false)
	_caja("AzulAlta", "azul", -9, -4, NIVEL_1, NIVEL_2, -19, -14)
	_caja("Puente", "naranja", -4, 6, NIVEL_2 - 0.4, NIVEL_2, -19, -14)
	_caja("TorreNaranja", "naranja", 6, 19, 0, NIVEL_2, -19, -10)
	_caja("BaseRampaTorre", "naranja", 12, 19, 0, NIVEL_1, -10, -3)
	_rampa("RampaTorre", "naranja", 12, 19, NIVEL_1, NIVEL_2, -10, -3, true)
	_caja("TerrazaVioleta", "violeta", 12, 19, 0, NIVEL_1, -3, 8)
	_rampa("RampaSur", "violeta", 12, 19, 0, NIVEL_1, 8, 15, true)
	# Paneles trepables: sobresalen 0,1 m de la pared.
	_caja("TrepadaAzul", "trepable", -8, -5, NIVEL_1, NIVEL_2, -14, -13.9, true)
	_caja("TrepadaTorre", "trepable", 7, 10, 0, NIVEL_2, -10, -9.9, true)
	_caja("TrepadaVioleta", "trepable", 19, 19.1, 0, NIVEL_1, 4.5, 7.5, true)


func _crear_muros() -> void:
	var b: float = LADO + GROSOR
	_caja("LimiteNorte", "norte", -b, b, 0, MURO_ALTO, -b, -LADO)
	_caja("LimiteSur", "sur", -b, b, 0, MURO_ALTO, LADO, b)
	_caja("LimiteOeste", "oeste", -b, -LADO, 0, MURO_ALTO, -LADO, LADO)
	_caja("LimiteEste", "este", LADO, b, 0, MURO_ALTO, -LADO, LADO)
	# Plaza central
	_muro("MuroPlazaNorte", Vector2(-6, -5), Vector2(-1, -5))
	_muro("MuroPlazaEste", Vector2(6, -3), Vector2(6, 3))
	_muro("MuroPlazaOeste", Vector2(-12, -2), Vector2(-12, 5))
	# Zona oeste
	_muro("MuroOeste", Vector2(-17, 2), Vector2(-17, 12))
	_muro("SalienteOeste", Vector2(-25, -12), Vector2(-22.8, -12))
	# Zona sur
	_muro("MuroSurA", Vector2(-14, 16), Vector2(-4, 16))
	_muro("MuroSurB", Vector2(-9, 16), Vector2(-9, 21))
	_muro("MuroSurC", Vector2(0, 19), Vector2(0, 25))
	_muro("MuroSurD", Vector2(4, 17), Vector2(12, 17))
	_muro("MuroSurE", Vector2(17, 18.5), Vector2(17, 22))
	# Pasillos norte y este
	_muro("SalienteNorte", Vector2(1, -25), Vector2(1, -21.5), MURO_ALTO)
	_muro("SalienteTorre", Vector2(19, -8), Vector2(21.8, -8), MURO_ALTO)
	_muro("SalienteEste", Vector2(22, 10), Vector2(25, 10))


func _crear_escalones() -> void:
	_caja("EscalonAzul1", "escalon", -11.5, -9.5, 0, ESCALON_1, -10, -8)
	_caja("EscalonAzul2", "escalon", -8, -6, 0, ESCALON_2, -10, -8)
	_caja("EscalonVioleta1", "escalon", 10, 12, 0, ESCALON_1, 4.5, 6.5)
	_caja("EscalonVioleta2", "escalon", 10, 12, 0, ESCALON_2, 1, 3)
	_caja("EscalonEste1", "escalon", 19, 21, 0, ESCALON_1, -2, 0)
	_caja("EscalonEste2", "escalon", 19, 21, 0, ESCALON_2, 1.5, 3.5)


func _crear_enlaces() -> void:
	var salto := "enlace_salto"
	for x: float in [-7.0, 0.0, 8.0]:
		_enlace("Foso%d" % int(x), salto, Vector3(x, 0, FOSO_Z1 - 0.6), Vector3(x, 0, FOSO_Z2 + 0.6))
	_enlace("Azul1", salto, Vector3(-10.5, 0, -7), Vector3(-10.5, ESCALON_1, -9))
	_enlace("Azul2", salto, Vector3(-10.1, ESCALON_1, -9), Vector3(-7.4, ESCALON_2, -9))
	_enlace("Azul3", salto, Vector3(-7, ESCALON_2, -9.2), Vector3(-7, NIVEL_1, -10.8))
	_enlace("Violeta1", salto, Vector3(9, 0, 5.5), Vector3(11, ESCALON_1, 5.5))
	_enlace("Violeta2", salto, Vector3(11, ESCALON_1, 5.1), Vector3(11, ESCALON_2, 2.4))
	_enlace("Violeta3", salto, Vector3(11.2, ESCALON_2, 2), Vector3(12.8, NIVEL_1, 2))
	_enlace("Este1", salto, Vector3(22, 0, -1), Vector3(20, ESCALON_1, -1))
	_enlace("Este2", salto, Vector3(20, ESCALON_1, -0.6), Vector3(20, ESCALON_2, 2.1))
	_enlace("Este3", salto, Vector3(19.8, ESCALON_2, 2.5), Vector3(18.2, NIVEL_1, 2.5))
	# Bajadas de un solo sentido, para seguir a quien se deja caer.
	_enlace("BajadaAzulSur", salto, Vector3(-13.5, NIVEL_1, -10.8), Vector3(-13.5, 0, -8.6), false)
	_enlace("BajadaAzulEste", salto, Vector3(-4.8, NIVEL_1, -12), Vector3(-2.6, 0, -12), false)
	_enlace("BajadaTorre", salto, Vector3(6.8, NIVEL_2, -12), Vector3(4.4, 0, -12), false)
	_enlace("BajadaVioleta", salto, Vector3(12.8, NIVEL_1, -1), Vector3(10.6, 0, -1), false)

	var trepar := "enlace_trepar"
	_enlace("TrepadaAzul", trepar, Vector3(-6.5, NIVEL_1, -13.2), Vector3(-6.5, NIVEL_2, -14.8))
	_enlace("TrepadaTorre", trepar, Vector3(8.5, 0, -9.2), Vector3(8.5, NIVEL_2, -10.8))
	_enlace("TrepadaVioleta", trepar, Vector3(19.8, 0, 6), Vector3(18.2, NIVEL_1, 6))


func _crear_apariciones() -> void:
	var padre: Node3D = _grupo("Apariciones", _raiz)
	var esquinas: Dictionary = {
		"JugadorNoroeste": Vector3(-22, 0, -22),
		"JugadorNoreste": Vector3(22, 0, -22),
		"JugadorSuroeste": Vector3(-22, 0, 22),
		"JugadorSureste": Vector3(22, 0, 22),
	}
	for nombre: String in esquinas:
		var lugar: Vector3 = esquinas[nombre]
		_marcador(nombre, "aparicion_jugador", lugar, padre).basis = Basis.looking_at(-lugar)
	_marcador("Robot", "aparicion_robot", Vector3.ZERO, padre)


func _crear_fuera_del_mapa() -> void:
	var zona := Area3D.new()
	zona.name = "FueraDelMapa"
	zona.add_to_group("fuera_del_mapa", true)
	zona.collision_layer = Medidas.CAPA_ZONAS
	zona.collision_mask = Medidas.CAPA_JUGADORES | Medidas.CAPA_ROBOT
	zona.position.y = -15.0
	var forma := CollisionShape3D.new()
	forma.name = "Forma"
	var caja := BoxShape3D.new()
	caja.size = Vector3(200, 20, 200)
	forma.shape = caja
	zona.add_child(forma)
	_raiz.add_child(zona)


func _crear_ambiente() -> void:
	var entorno := WorldEnvironment.new()
	entorno.name = "Entorno"
	var ajustes := Environment.new()
	ajustes.background_mode = Environment.BG_SKY
	ajustes.sky = Sky.new()
	ajustes.sky.sky_material = ProceduralSkyMaterial.new()
	ajustes.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ajustes.ambient_light_color = Color(0.80, 0.85, 0.95)
	ajustes.ambient_light_energy = 0.4
	entorno.environment = ajustes
	_raiz.add_child(entorno)
	var sol := DirectionalLight3D.new()
	sol.name = "Sol"
	sol.rotation_degrees = Vector3(-58, -35, 0)
	sol.light_energy = 0.6
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 70.0
	_raiz.add_child(sol)


# --- Piezas ---

func _grupo(nombre: String, padre: Node) -> Node3D:
	var nodo := Node3D.new()
	nodo.name = nombre
	padre.add_child(nodo)
	return nodo


func _material(tipo: String) -> ShaderMaterial:
	if not _materiales.has(tipo):
		var material := ShaderMaterial.new()
		material.shader = load("res://mapas/cuadricula.gdshader")
		material.set_shader_parameter("color", COLORES[tipo])
		_materiales[tipo] = material
	return _materiales[tipo]


func _caja(nombre: String, tipo: String, x1: float, x2: float, y1: float, y2: float,
		z1: float, z2: float, trepable: bool = false) -> void:
	var tamano := Vector3(x2 - x1, y2 - y1, z2 - z1)
	var malla := BoxMesh.new()
	malla.size = tamano
	var forma := BoxShape3D.new()
	forma.size = tamano
	var centro := Vector3(x1 + x2, y1 + y2, z1 + z2) / 2.0
	_solido(nombre, tipo, malla, forma, Transform3D(Basis.IDENTITY, centro), trepable)
	_solidos.append({"caja": AABB(Vector3(x1, y1, z1), tamano), "rampa": ""})


## Cuna maciza. Sube hacia el norte (-z) o, si no, hacia el este (+x).
func _rampa(nombre: String, tipo: String, x1: float, x2: float, y1: float, y2: float,
		z1: float, z2: float, al_norte: bool) -> void:
	var largo: float = z2 - z1 if al_norte else x2 - x1
	var ancho: float = x2 - x1 if al_norte else z2 - z1
	var alto: float = y2 - y1
	var malla := PrismMesh.new()
	malla.size = Vector3(largo, alto, ancho)
	malla.left_to_right = 1.0
	var forma := ConvexPolygonShape3D.new()
	var puntos := PackedVector3Array()
	for lado: float in [-ancho / 2.0, ancho / 2.0]:
		puntos.append(Vector3(-largo / 2.0, -alto / 2.0, lado))
		puntos.append(Vector3(largo / 2.0, -alto / 2.0, lado))
		puntos.append(Vector3(largo / 2.0, alto / 2.0, lado))
	forma.points = puntos
	var base := Basis(Vector3.UP, PI / 2.0 if al_norte else 0.0)
	var centro := Vector3(x1 + x2, y1 + y2, z1 + z2) / 2.0
	_solido(nombre, tipo, malla, forma, Transform3D(base, centro), false)
	_solidos.append({"caja": AABB(Vector3(x1, y1, z1), Vector3(x2 - x1, alto, z2 - z1)),
			"rampa": "norte" if al_norte else "este"})


func _solido(nombre: String, tipo: String, malla: Mesh, forma: Shape3D,
		lugar: Transform3D, trepable: bool) -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = nombre
	cuerpo.transform = lugar
	cuerpo.collision_layer = Medidas.CAPA_MUNDO | (Medidas.CAPA_TREPABLE if trepable else 0)
	cuerpo.collision_mask = 0
	var visible_3d := MeshInstance3D.new()
	visible_3d.name = "Malla"
	visible_3d.mesh = malla
	visible_3d.material_override = _material(tipo)
	cuerpo.add_child(visible_3d)
	var colision := CollisionShape3D.new()
	colision.name = "Forma"
	colision.shape = forma
	cuerpo.add_child(colision)
	_geometria.add_child(cuerpo)


## Muro recto alineado con un eje, entre dos puntos (x, z).
func _muro(nombre: String, desde: Vector2, hasta: Vector2, alto: float = MURO) -> void:
	var m: float = GROSOR / 2.0
	if is_equal_approx(desde.x, hasta.x):
		_caja(nombre, "muro", desde.x - m, desde.x + m, 0, alto, desde.y, hasta.y)
	else:
		_caja(nombre, "muro", desde.x, hasta.x, 0, alto, desde.y - m, desde.y + m)


func _enlace(nombre: String, grupo: String, inicio: Vector3, fin: Vector3,
		ida_y_vuelta: bool = true) -> void:
	var enlace := NavigationLink3D.new()
	enlace.name = nombre
	enlace.add_to_group(grupo, true)
	enlace.start_position = inicio
	enlace.end_position = fin
	enlace.bidirectional = ida_y_vuelta
	_enlaces.add_child(enlace)


func _marcador(nombre: String, grupo: String, lugar: Vector3, padre: Node3D) -> Marker3D:
	var marcador := Marker3D.new()
	marcador.name = nombre
	marcador.add_to_group(grupo, true)
	marcador.position = lugar
	padre.add_child(marcador)
	return marcador


# --- Malla ---

## Recast trata los bloques como huecos y crea suelo transitable en su interior.
## Se descartan esos poligonos, que ningun personaje puede pisar, y se baja el resto
## hasta el suelo real.
func _limpiar_malla(malla: NavigationMesh) -> void:
	var vertices: PackedVector3Array = malla.get_vertices()
	var indices: Dictionary = {}
	var nuevos := PackedVector3Array()
	var poligonos: Array[PackedInt32Array] = []
	for i: int in malla.get_polygon_count():
		var poligono: PackedInt32Array = malla.get_polygon(i)
		var centro := Vector3.ZERO
		for v: int in poligono:
			centro += vertices[v]
		centro /= poligono.size()
		if _dentro_de_solido(centro + Vector3.UP * 0.5):
			continue
		var copia := PackedInt32Array()
		for v: int in poligono:
			if not indices.has(v):
				indices[v] = nuevos.size()
				nuevos.append(vertices[v] + Vector3.DOWN * DESFASE_MALLA)
			copia.append(indices[v])
		poligonos.append(copia)
	malla.clear_polygons()
	malla.set_vertices(nuevos)
	for poligono: PackedInt32Array in poligonos:
		malla.add_polygon(poligono)


func _dentro_de_solido(punto: Vector3) -> bool:
	for solido: Dictionary in _solidos:
		var caja: AABB = solido["caja"]
		if not caja.has_point(punto):
			continue
		var avance: float = 1.0
		if solido["rampa"] == "norte":
			avance = (caja.end.z - punto.z) / caja.size.z
		elif solido["rampa"] == "este":
			avance = (punto.x - caja.position.x) / caja.size.x
		if punto.y < caja.position.y + caja.size.y * avance:
			return true
	return false


func _asignar_dueno(nodo: Node) -> void:
	for hijo: Node in nodo.get_children():
		hijo.owner = _raiz
		_asignar_dueno(hijo)
