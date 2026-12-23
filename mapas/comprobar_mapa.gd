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
	var salidas: Array[Salida] = _comprobar_salidas(mapa)
	for salida: Salida in salidas:
		puntos["salida %d" % salida.numero] = _centro(salida)
	var boveda := get_first_node_in_group("boveda") as Boveda
	for i: int in boveda.palancas().size():
		puntos["palanca %d" % (i + 1)] = boveda.palancas()[i].global_position - boveda.palancas()[i].global_basis.z * 0.5
	_comprobar_hueco(mapa, puntos)
	_comprobar_rutas(puntos, "con enlaces")
	_comprobar_islas(mapa)
	_mostrar_distancias("con enlaces (robot)")
	var siguiendo: Array[float] = _distancias(salidas)
	for enlace: Node in _todos_los_enlaces():
		(enlace as NavigationLink3D).enabled = false
	await _esperar_navegacion()
	# Sin enlaces solo queda andar: es lo que puede hacer quien va cargando.
	_comprobar_rutas(puntos, "solo andando")
	_mostrar_distancias("solo andando (cargando)")
	_comprobar_reparto(salidas, siguiendo, _distancias(salidas))
	await _comprobar_boveda(mapa, boveda)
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


# --- Boveda y salidas ---

func _centro(salida: Salida) -> Vector3:
	return salida.to_global(Vector3(0, 0, -Salida.FONDO / 2.0))


func _comprobar_salidas(mapa: Node3D) -> Array[Salida]:
	var salidas: Array[Salida] = []
	for nodo: Node in get_nodes_in_group("salida"):
		salidas.append(nodo as Salida)
	salidas.sort_custom(func(a: Salida, b: Salida) -> bool: return a.numero < b.numero)
	_exigir(range(1, 9) == salidas.map(func(s: Salida) -> int: return s.numero), "salidas de la 1 a la 8")
	_exigir(Salida.ANCHO >= 3.0 and Salida.FONDO >= 3.0, "zonas de al menos 3 x 3 m")
	var consulta := PhysicsShapeQueryParameters3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(Salida.ANCHO - 0.1, 2.4, Salida.FONDO - 0.1)
	consulta.shape = caja
	consulta.collision_mask = Medidas.CAPA_MUNDO
	var libres: int = 0
	var bien: int = 0
	for salida: Salida in salidas:
		consulta.transform = Transform3D(salida.global_basis, _centro(salida) + Vector3.UP * 1.3)
		libres += int(mapa.get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty())
		var x: float = Salida.ANCHO / 2.0
		var z: float = -Salida.FONDO
		var acierta: bool = true
		for dentro: Vector3 in [Vector3(0, 0, z / 2.0), Vector3(x - 0.1, 0, -0.4), Vector3(0.1 - x, 1.5, z + 0.1)]:
			acierta = acierta and salida.contiene(salida.to_global(dentro))
		for fuera: Vector3 in [Vector3(x + 0.1, 0, -1), Vector3(-x - 0.1, 0, -1), Vector3(0, 0, z - 0.1), Vector3(0, 6, -1)]:
			acierta = acierta and not salida.contiene(salida.to_global(fuera))
		bien += int(acierta)
		# Recorre todos los aspectos, repetidos incluidos, y la deja como estaba.
		for dato: Array in [[true, 0, false], [true, 3, false], [true, 3, false], [true, 0, true], [false, 0, false]]:
			salida.fijar(dato[0], dato[1], dato[2])
			salida.fijar_escape(dato[0], Medidas.DURACION_ESCAPE)
	_exigir(libres == 8, "%d de 8 zonas sin obstaculos" % libres)
	_exigir(bien == 8, "contiene() acierta en %d de 8 salidas" % bien)
	return salidas


func _distancias(salidas: Array[Salida]) -> Array[float]:
	var lista: Array[float] = []
	for salida: Salida in salidas:
		var ruta: PackedVector3Array = _ruta(Vector3.ZERO, _centro(salida))
		var largo: float = 0.0
		for i: int in range(1, ruta.size()):
			largo += ruta[i].distance_to(ruta[i - 1])
		lista.append(largo)
	return lista


## Estimacion con la malla: el buscador no siempre da la ruta mas corta, asi que siguiendo se
## toma la menor de las dos. Los tiempos son distancia entre velocidad.
func _comprobar_reparto(salidas: Array[Salida], siguiendo: Array[float], cargando: Array[float]) -> void:
	print("    salida | siguiendo m, s | cargando m, s   (estimado)")
	var mejor: Array[float] = []
	for i: int in salidas.size():
		mejor.append(minf(siguiendo[i], cargando[i]))
		print("    %d | %.1f, %.1f | %.1f, %.1f" % [salidas[i].numero, mejor[i], mejor[i] / Medidas.VELOCIDAD_JUGADOR,
				cargando[i], cargando[i] / (Medidas.VELOCIDAD_JUGADOR * Medidas.FACTOR_CARGANDO)])
	for lista: Array[float] in [mejor, cargando]:
		_exigir(lista.min() > lista.max() * 0.6, "ninguna salida mucho mas facil: de %.1f a %.1f m" % [lista.min(), lista.max()])


func _cuerpo(mapa: Node3D, radio: float, alto: float, lugar: Vector3) -> CharacterBody3D:
	var cuerpo := CharacterBody3D.new()
	cuerpo.collision_layer = 0
	cuerpo.collision_mask = Medidas.CAPA_MUNDO
	var forma := CapsuleShape3D.new()
	forma.radius = radio
	forma.height = alto
	var colision := CollisionShape3D.new()
	colision.shape = forma
	colision.position.y = alto / 2.0
	cuerpo.add_child(colision)
	cuerpo.position = lugar
	mapa.add_child(cuerpo)
	return cuerpo


func _restos(mapa: Node3D) -> bool:
	var consulta := PhysicsShapeQueryParameters3D.new()
	var forma := CylinderShape3D.new()
	forma.radius = Boveda.RADIO + 0.5
	forma.height = 4.0
	consulta.shape = forma
	consulta.transform.origin = Vector3.UP * 2.05
	consulta.collision_mask = 0x7FFFFFFF & ~Medidas.CAPA_ZONAS
	return not mapa.get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty()


func _comprobar_boveda(mapa: Node3D, boveda: Boveda) -> void:
	var palancas: Array[Node3D] = boveda.palancas()
	var separadas: float = palancas[0].global_position.distance_to(palancas[1].global_position)
	_exigir(palancas.size() == 2 and separadas > 8.0, "dos palancas a %.1f m" % separadas)
	_exigir(not (mapa.get_node("Navegacion") as Node).is_ancestor_of(boveda), "la boveda no cuenta para la navegacion")
	_exigir(not _restos(mapa), "empieza abierta y sin restos")
	boveda.fijar_abierta(false)
	for i: int in 3:
		await physics_frame
	var ojos: Vector3 = Vector3.UP * 1.5
	var rayo := PhysicsRayQueryParameters3D.create(palancas[0].global_position + ojos,
			palancas[1].global_position + ojos, Medidas.CAPA_MUNDO)
	_exigir(mapa.get_world_3d().direct_space_state.intersect_ray(rayo).is_empty(), "palancas a la vista con la boveda cerrada")
	# Desde fuera se corre y se salta sin parar hacia el centro, tambien desde encima; desde
	# dentro, el robot empuja hacia todos los lados.
	var fuera: Array[CharacterBody3D] = []
	var dentro: Array[CharacterBody3D] = []
	for i: int in 24:
		var rumbo := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0)
		fuera.append(_cuerpo(mapa, Medidas.RADIO_JUGADOR, Medidas.ALTURA_JUGADOR, rumbo * 3.0 + Vector3.UP * 0.05))
		fuera.append(_cuerpo(mapa, Medidas.RADIO_JUGADOR, Medidas.ALTURA_JUGADOR, rumbo * 0.8 + Vector3.UP * 3.5))
		dentro.append(_cuerpo(mapa, Medidas.RADIO_ROBOT, Medidas.ALTURA_ROBOT, Vector3.UP * 0.05))
	for paso: int in 100:
		await physics_frame
		for i: int in fuera.size():
			_empujar(fuera[i], -fuera[i].position * Vector3(1, 0, 1))
		for i: int in dentro.size():
			_empujar(dentro[i], Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 24.0))
	var entran: int = 0
	var salen: int = 0
	for cuerpo: CharacterBody3D in fuera:
		var plano := Vector2(cuerpo.position.x, cuerpo.position.z)
		entran += int(plano.length() < Boveda.RADIO and cuerpo.position.y < Boveda.ALTO - 0.1)
	for cuerpo: CharacterBody3D in dentro:
		salen += int(Vector2(cuerpo.position.x, cuerpo.position.z).length() > Boveda.RADIO or cuerpo.position.y > Boveda.ALTO)
	_exigir(entran == 0, "cerrada: entran %d de %d" % [entran, fuera.size()])
	_exigir(salen == 0, "cerrada: salen %d de %d" % [salen, dentro.size()])
	# Quien esta pegado a la pared no se mueve al abrirse.
	var vecino: CharacterBody3D = fuera[0]
	vecino.position = Vector3(Boveda.RADIO + 0.1 + Medidas.RADIO_JUGADOR + 0.02, 0.05, 0)
	vecino.velocity = Vector3.ZERO
	for i: int in range(1, fuera.size()):
		fuera[i].free()
	for cuerpo: CharacterBody3D in dentro:
		cuerpo.free()
	var antes: Vector3 = vecino.position
	boveda.fijar_abierta(true)
	for i: int in 60:
		await physics_frame
		vecino.velocity.y -= Medidas.GRAVEDAD / 60.0
		vecino.move_and_slide()
	_exigir(Vector2(vecino.position.x - antes.x, vecino.position.z - antes.z).length() < 0.01, "al abrirse no empuja a quien esta al lado")
	vecino.free()
	await physics_frame
	_exigir(not _restos(mapa), "abierta de nuevo y sin restos")


func _empujar(cuerpo: CharacterBody3D, rumbo: Vector3) -> void:
	var avance: Vector3 = rumbo.normalized() * Medidas.VELOCIDAD_JUGADOR
	cuerpo.velocity = Vector3(avance.x, cuerpo.velocity.y - Medidas.GRAVEDAD / 60.0, avance.z)
	if cuerpo.is_on_floor():
		cuerpo.velocity.y = Medidas.IMPULSO_SALTO
	cuerpo.move_and_slide()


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
