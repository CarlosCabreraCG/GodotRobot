extends SceneTree
## Comprueba mapa_gris.tscn sin ventana. Devuelve 1 si algo falla.
##
##   ../Godot_v4.7.1-stable_win64_console.exe --headless --path . --script res://mapas/comprobar_mapa.gd

const Medidas := preload("res://compartido/valores.gd")
const ZONAS: Dictionary = {
	"plaza": Vector3(2, 0, 3),
	"plaza este": Vector3(9, 0, -2),
	"bajo el puente": Vector3(1, 0, -16),
	"pasillo norte": Vector3(-10, 0, -22),
	"pasillo oeste": Vector3(-22.5, 0, 0),
	"pasillo este": Vector3(22.5, 0, 4),
	"laberinto oeste": Vector3(-14.5, 0, 7),
	"sur oeste": Vector3(-5, 0, 20),
	"sur este": Vector3(8, 0, 21),
	"borde sur del foso": Vector3(4, 0, 14),
	"terraza azul": Vector3(-18, 3, -16),
	"repisa azul": Vector3(-10, 3, -12),
	"azul alta": Vector3(-6.5, 6, -16.5),
	"puente": Vector3(1, 6, -16.5),
	"torre naranja": Vector3(12, 6, -15),
	"terraza violeta": Vector3(15.5, 3, 2),
}

var _fallos: int = 0
var _mapa_nav: RID


func _initialize() -> void:
	_comprobar.call_deferred()


func _comprobar() -> void:
	var recurso: PackedScene = load("res://mapas/mapa_gris.tscn")
	_exigir(recurso != null, "la escena carga")
	if recurso == null:
		quit(1)
		return
	var mapa: Node3D = recurso.instantiate()
	root.add_child(mapa)
	_mapa_nav = mapa.get_world_3d().navigation_map
	await _esperar_navegacion()
	_comprobar_contrato(mapa)
	_comprobar_enlaces()
	var puntos: Dictionary = ZONAS.duplicate()
	for grupo: String in ["aparicion_jugador", "aparicion_robot"]:
		for nodo: Node in get_nodes_in_group(grupo):
			puntos[String(nodo.name)] = (nodo as Node3D).global_position
	_comprobar_hueco(mapa, puntos)
	_comprobar_rutas(puntos, "con enlaces")
	_comprobar_islas(mapa)
	_mostrar_distancias("con enlaces (robot)")
	for enlace: Node in _todos_los_enlaces():
		(enlace as NavigationLink3D).enabled = false
	await _esperar_navegacion()
	# Sin enlaces solo queda andar: es lo que puede hacer quien va cargando.
	_comprobar_rutas(puntos, "solo andando")
	_mostrar_distancias("solo andando (cargando)")
	await _comprobar_saltos(mapa)
	print("RESULTADO: %s (%d fallos)" % ["CORRECTO" if _fallos == 0 else "FALLO", _fallos])
	mapa.queue_free()
	await process_frame
	quit(0 if _fallos == 0 else 1)


func _exigir(condicion: bool, texto: String) -> void:
	if not condicion:
		_fallos += 1
	print("  %s %s" % ["bien " if condicion else "FALLO", texto])


func _esperar_navegacion() -> void:
	for i: int in 10:
		await physics_frame


func _todos_los_enlaces() -> Array[Node]:
	return get_nodes_in_group("enlace_salto") + get_nodes_in_group("enlace_trepar")


func _comprobar_contrato(mapa: Node3D) -> void:
	_exigir(mapa is Mapa, "la raiz es Mapa")
	_exigir(get_nodes_in_group("aparicion_jugador").size() >= Medidas.MAXIMO_JUGADORES, "apariciones de jugador")
	_exigir(get_nodes_in_group("aparicion_robot").size() == 1, "una aparicion de robot")
	_exigir(get_nodes_in_group("enlace_salto").size() > 0, "enlaces de salto")
	_exigir(get_nodes_in_group("enlace_trepar").size() > 0, "enlaces de trepar")
	var fuera: Array[Node] = get_nodes_in_group("fuera_del_mapa")
	_exigir(fuera.size() == 1 and fuera[0] is Area3D, "un Area3D fuera_del_mapa")
	var malla: NavigationMesh = (mapa.get_node("Navegacion") as NavigationRegion3D).navigation_mesh
	_exigir(malla.get_polygon_count() > 0, "malla guardada con %d poligonos" % malla.get_polygon_count())
	_exigir(is_equal_approx(malla.agent_radius, 0.4) and is_equal_approx(malla.agent_height, 1.2), "agente 0,4 x 1,2")
	var trepables: int = 0
	for nodo: Node in mapa.find_children("*", "StaticBody3D", true, false):
		if (nodo as StaticBody3D).collision_layer == Medidas.CAPA_MUNDO | Medidas.CAPA_TREPABLE:
			trepables += 1
	_exigir(trepables == get_nodes_in_group("enlace_trepar").size(), "un panel trepable por enlace")


func _comprobar_enlaces() -> void:
	var peor: float = 0.0
	for nodo: Node in _todos_los_enlaces():
		var enlace := nodo as NavigationLink3D
		for extremo: Vector3 in [enlace.get_global_start_position(), enlace.get_global_end_position()]:
			var cercano: Vector3 = NavigationServer3D.map_get_closest_point(_mapa_nav, extremo)
			var lateral: float = Vector2(cercano.x - extremo.x, cercano.z - extremo.z).length()
			peor = maxf(peor, lateral)
			if lateral > 0.05 or absf(cercano.y - extremo.y) > 0.15:
				_exigir(false, "%s: extremo %s fuera de la malla (%s)" % [enlace.name, extremo, cercano])
	_exigir(peor <= 0.05, "extremos de %d enlaces sobre la malla (desvio maximo %.3f m)" % [_todos_los_enlaces().size(), peor])


## Un jugador cabe de pie en cada punto.
func _comprobar_hueco(mapa: Node3D, puntos: Dictionary) -> void:
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = _capsula()
	consulta.collision_mask = Medidas.CAPA_MUNDO
	for nombre: String in puntos:
		consulta.transform.origin = puntos[nombre] + Vector3.UP * (Medidas.ALTURA_JUGADOR / 2.0 + 0.05)
		if not mapa.get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty():
			_exigir(false, "%s esta dentro de un solido" % nombre)


func _ruta(desde: Vector3, hasta: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(_mapa_nav, desde, hasta, true)


func _llega(ruta: PackedVector3Array, hasta: Vector3) -> bool:
	return not ruta.is_empty() and ruta[-1].distance_to(hasta) < 0.4


func _comprobar_rutas(puntos: Dictionary, modo: String) -> void:
	var malas: int = 0
	var total: int = 0
	for origen: String in puntos:
		for destino: String in puntos:
			if origen == destino:
				continue
			total += 1
			if not _llega(_ruta(puntos[origen], puntos[destino]), puntos[destino]):
				malas += 1
				print("    sin ruta %s: %s -> %s" % [modo, origen, destino])
	_exigir(malas == 0, "%d rutas %s entre apariciones y zonas" % [total, modo])


## Desde cualquier poligono se vuelve a la aparicion del robot, y al reves.
func _comprobar_islas(mapa: Node3D) -> void:
	var malla: NavigationMesh = (mapa.get_node("Navegacion") as NavigationRegion3D).navigation_mesh
	var vertices: PackedVector3Array = malla.get_vertices()
	var malos: int = 0
	for i: int in malla.get_polygon_count():
		var centro := Vector3.ZERO
		var poligono: PackedInt32Array = malla.get_polygon(i)
		for v: int in poligono:
			centro += vertices[v]
		centro /= poligono.size()
		if not _llega(_ruta(centro, Vector3.ZERO), Vector3.ZERO) or not _llega(_ruta(Vector3.ZERO, centro), centro):
			malos += 1
			print("    isla en %s" % centro)
	_exigir(malos == 0, "ningun poligono aislado")


func _mostrar_distancias(modo: String) -> void:
	for nodo: Node in get_nodes_in_group("aparicion_jugador"):
		var ruta: PackedVector3Array = _ruta((nodo as Node3D).global_position, Vector3.ZERO)
		var largo: float = 0.0
		for i: int in range(1, ruta.size()):
			largo += ruta[i].distance_to(ruta[i - 1])
		print("    %s -> robot, %s: %.1f m" % [nodo.name, modo, largo])


# --- Saltos con fisica real ---

func _capsula() -> CapsuleShape3D:
	var forma := CapsuleShape3D.new()
	forma.radius = Medidas.RADIO_JUGADOR
	forma.height = Medidas.ALTURA_JUGADOR
	return forma


func _comprobar_saltos(mapa: Node3D) -> void:
	var libre_bien: int = 0
	var carga_bien: int = 0
	# Se salta entre 0 y 1 m antes del borde norte del foso (z = 8).
	for i: int in 11:
		var margen: float = i * 0.1
		var inicio := Vector3(0, 0.05, 4)
		var libre: Vector3 = await _saltar(mapa, inicio, Vector3.BACK, 8.0 - margen, false)
		var carga: Vector3 = await _saltar(mapa, inicio, Vector3.BACK, 8.0 - margen, true)
		if libre.y > -0.1 and libre.z > 12.2:
			libre_bien += 1
		if carga.y > -0.1:
			carga_bien += 1
	_exigir(libre_bien == 11, "foso sin carga: %d de 11 saltos llegan (0 a 1 m antes del borde)" % libre_bien)
	_exigir(carga_bien == 0, "foso cargando: %d de 11 saltos llegan" % carga_bien)
	# Apurando al maximo: ultimo paso con apoyo del borde redondeado.
	var extremo: Vector3 = await _saltar(mapa, Vector3(0, 0.05, 4), Vector3.BACK, 8.25, true)
	_exigir(extremo.y < -0.1, "foso cargando, apurando el borde: cae")

	# Escalones: se salta cerca de cada uno y se comprueba la altura final.
	var escalones: Array[Array] = [
		["azul 1", Vector3(-10.5, 0.05, -5), Vector3.FORWARD, -7.0, 1.3, false],
		["azul 1 cargando", Vector3(-10.5, 0.05, -5), Vector3.FORWARD, -7.0, 0.0, true],
		["azul 2", Vector3(-11, 1.35, -9), Vector3.RIGHT, -9.7, 2.4, false, -7.0],
		["azul 3", Vector3(-7, 2.45, -8.4), Vector3.FORWARD, -9.0, 3.0, false],
		["violeta 1", Vector3(7, 0.05, 5.5), Vector3.RIGHT, 9.0, 1.3, false],
		["violeta 2", Vector3(11, 1.35, 6), Vector3.FORWARD, 4.7, 2.4, false, 2.0],
		["violeta 3", Vector3(10.5, 2.45, 2), Vector3.RIGHT, 11.0, 3.0, false],
		["este 1", Vector3(24, 0.05, -1), Vector3.LEFT, 22.0, 1.3, false],
		["este 2", Vector3(20, 1.35, -1.5), Vector3.BACK, -0.2, 2.4, false, 2.5],
		["este 3", Vector3(20.5, 2.45, 2.5), Vector3.LEFT, 20.0, 3.0, false],
	]
	for dato: Array in escalones:
		var fin: Vector3 = await _saltar(mapa, dato[1], dato[2], dato[3], dato[5],
				dato[6] if dato.size() > 6 else INF)
		_exigir(absf(fin.y - dato[4]) < 0.15, "escalon %s: altura final %.2f, esperada %.2f" % [dato[0], fin.y, dato[4]])


## Corre desde un punto y salta al pasar la coordenada dada. Devuelve donde aterriza
## o por donde va al caer. Con parada, deja de avanzar al llegar a esa coordenada.
## El movimiento es el del diseno: velocidad y gravedad de Valores.
func _saltar(mapa: Node3D, inicio: Vector3, rumbo: Vector3, marca: float, cargando: bool,
		parada: float = INF) -> Vector3:
	var cuerpo := CharacterBody3D.new()
	cuerpo.collision_layer = 0
	cuerpo.collision_mask = Medidas.CAPA_MUNDO
	var colision := CollisionShape3D.new()
	colision.shape = _capsula()
	colision.position.y = Medidas.ALTURA_JUGADOR / 2.0
	cuerpo.add_child(colision)
	cuerpo.position = inicio
	mapa.add_child(cuerpo)
	var eje: int = 0 if rumbo.x != 0.0 else 2
	var signo: float = rumbo[eje]
	var rapidez: float = Medidas.VELOCIDAD_JUGADOR * (Medidas.FACTOR_CARGANDO if cargando else 1.0)
	var impulso: float = Medidas.IMPULSO_SALTO_CARGANDO if cargando else Medidas.IMPULSO_SALTO
	var ha_saltado: bool = false
	var paso: float = 1.0 / Engine.physics_ticks_per_second
	for i: int in 240:
		await physics_frame
		if parada != INF and cuerpo.position[eje] * signo >= parada * signo:
			rapidez = 0.0
		cuerpo.velocity.x = rumbo.x * rapidez
		cuerpo.velocity.z = rumbo.z * rapidez
		cuerpo.velocity.y -= Medidas.GRAVEDAD * paso
		# Salta en el ultimo paso que no rebasa la marca.
		var siguiente: float = (cuerpo.position[eje] + rumbo[eje] * rapidez * paso) * signo
		if not ha_saltado and cuerpo.is_on_floor() and siguiente >= marca * signo:
			ha_saltado = true
			cuerpo.velocity.y = impulso
		cuerpo.move_and_slide()
		if ha_saltado and cuerpo.velocity.y <= 0.0 and cuerpo.is_on_floor():
			break
		if cuerpo.position.y < -2.0:
			break
	var fin: Vector3 = cuerpo.position
	if not ha_saltado:
		fin = Vector3(NAN, NAN, NAN)
	cuerpo.free()
	return fin
