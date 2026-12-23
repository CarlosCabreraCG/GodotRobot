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
	var mecanismos: Array[Mecanismo] = _mecanismos()
	for mecanismo: Mecanismo in mecanismos:
		for i: int in mecanismo.puntos().size():
			puntos["mando %d%s" % [mecanismo.numero, "ab"[i]]] = mecanismo.puntos()[i]
	_comprobar_hueco(mapa, puntos)
	_comprobar_rutas(puntos, "con enlaces")
	_comprobar_islas(mapa)
	_mostrar_distancias("con enlaces (robot)")
	var siguiendo: Array[float] = _distancias(salidas)
	for enlace: Node in _todos_los_enlaces():
		(enlace as NavigationLink3D).enabled = false
	await _esperar_navegacion()
	# Sin enlaces ni huecos bajos solo queda lo que puede hacer quien va cargando.
	_fijar_huecos_bajos(false)
	await _esperar_navegacion()
	_comprobar_rutas(puntos, "solo andando")
	_mostrar_distancias("solo andando (cargando)")
	var andando: Array[float] = _distancias(salidas)
	_comprobar_reparto(salidas, siguiendo, andando)
	_comprobar_sonido(mecanismos)
	await _comprobar_mecanismos(mapa, mecanismos, salidas, boveda)
	await _comprobar_puertas(mapa, mecanismos, salidas, andando, puntos)
	await _comprobar_boveda(mapa, boveda)
	await _comprobar_parkour(mapa)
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


func _capsula(alto: float = Medidas.ALTURA_JUGADOR, radio: float = Medidas.RADIO_JUGADOR) -> CapsuleShape3D:
	var forma := CapsuleShape3D.new()
	forma.radius = radio
	forma.height = alto
	return forma


# --- Mecanismos ---

func _mecanismos() -> Array[Mecanismo]:
	var lista: Array[Mecanismo] = []
	for nodo: Node in get_nodes_in_group("mecanismo"):
		lista.append(nodo as Mecanismo)
	lista.sort_custom(func(a: Mecanismo, b: Mecanismo) -> bool: return a.numero < b.numero)
	return lista


## [activo, restante, si debe sonar]. Se parte del reposo.
func _comprobar_sonido(mecanismos: Array[Mecanismo]) -> void:
	var casos: Dictionary = {
		&"puerta": [[false, 0.0, false], [true, 6.0, false], [false, 0.0, false],
				[true, Medidas.DURACION_PUERTA_CERRADA, true], [false, Medidas.RECARGA_PUERTA, true]],
		&"cinta": [[false, 0.0, false], [true, 0.0, false], [false, 0.0, false],
				[true, Medidas.RECARGA_CINTA, true], [false, Medidas.RECARGA_CINTA, true]],
		&"vapor": [[false, 0.0, false], [true, 2.0, false], [false, 0.0, false],
				[true, Medidas.DURACION_VAPOR, true], [false, Medidas.RECARGA_VAPOR, false]],
	}
	var mal: Array[String] = []
	for mecanismo: Mecanismo in mecanismos:
		var sonido: AudioStreamPlayer3D = mecanismo.get_children(true).filter(
				func(n: Node) -> bool: return n is AudioStreamPlayer3D)[0]
		for caso: Array in casos[mecanismo.tipo]:
			mecanismo.fijar(caso[0], caso[1])
			if sonido.playing != caso[2]:
				mal.append("%s %s" % [mecanismo.name, caso])
			# Repetir el mismo estado, como hace la instantanea, tampoco suena.
			sonido.stop()
			mecanismo.fijar(caso[0], caso[1])
			if sonido.playing:
				mal.append("%s repite %s" % [mecanismo.name, caso])
		mecanismo.fijar(false, 0.0)
		sonido.stop()
	_exigir(mal.is_empty(), "los mecanismos suenan solo al cambiar %s" % [mal])


func _comprobar_mecanismos(mapa: Node3D, mecanismos: Array[Mecanismo], salidas: Array[Salida], boveda: Boveda) -> void:
	var numeros: Dictionary = {}
	var tipos: Dictionary = {}
	for mecanismo: Mecanismo in mecanismos:
		numeros[mecanismo.numero] = true
		tipos[mecanismo.tipo] = tipos.get(mecanismo.tipo, 0) + 1
	_exigir(numeros.size() == mecanismos.size() and tipos == {&"puerta": 2, &"cinta": 2, &"vapor": 2},
			"mecanismos con numero unico: %s" % tipos)
	var apariciones: Array[Node] = get_nodes_in_group("aparicion_jugador") + get_nodes_in_group("aparicion_robot")
	var cerca_palanca: float = INF
	var estorba: Array[String] = []
	for mecanismo: Mecanismo in mecanismos:
		for punto: Vector3 in mecanismo.puntos():
			for palanca: Node3D in boveda.palancas():
				cerca_palanca = minf(cerca_palanca, palanca.global_position.distance_to(punto))
			for salida: Salida in salidas:
				if salida.contiene(punto):
					estorba.append("mando %d en la salida %d" % [mecanismo.numero, salida.numero])
		mecanismo.fijar(true, 1.0)
		var lugares: Dictionary = {}
		for aparicion: Node in apariciones:
			lugares[(aparicion as Node3D).global_position] = aparicion.name
		for salida: Salida in salidas:
			for x: float in [-1.9, 0.0, 1.9]:
				for z: float in [-0.1, -1.7, -3.4]:
					lugares[salida.to_global(Vector3(x, 0, z))] = "salida %d" % salida.numero
		for lugar: Vector3 in lugares:
			if mecanismo.empuje_en(lugar) != Vector3.ZERO or mecanismo.vapor_en(lugar):
				estorba.append("%s sobre %s" % [mecanismo.name, lugares[lugar]])
		mecanismo.fijar(false, 0.0)
	_exigir(cerca_palanca > Medidas.DISTANCIA_ACCIONAR * 2.0, "ningun mando se confunde con una palanca: minimo %.1f m" % cerca_palanca)
	_exigir(estorba.is_empty(), "salidas y apariciones libres de mecanismos %s" % [estorba])
	for mecanismo: Mecanismo in mecanismos:
		var centro: Vector3 = mecanismo.global_position
		if mecanismo is Cinta:
			var reposo: Vector3 = mecanismo.empuje_en(centro)
			mecanismo.fijar(true, 3.0)
			var inversa: Vector3 = mecanismo.empuje_en(centro)
			mecanismo.fijar(false, 0.0)
			_exigir(is_equal_approx(reposo.length(), Medidas.VELOCIDAD_CINTA) and reposo.is_equal_approx(-inversa)
					and mecanismo.empuje_en(centro + Vector3.UP) == Vector3.ZERO
					and mecanismo.empuje_en(centro + Vector3(0, 0, 3)) == Vector3.ZERO, "%s empuja y se invierte" % mecanismo.name)
		elif mecanismo is Vapor:
			var antes: bool = mecanismo.vapor_en(centro)
			mecanismo.fijar(true, 5.0)
			var durante: bool = mecanismo.vapor_en(centro) and not mecanismo.vapor_en(centro + Vector3(0, 0, 9))
			mecanismo.fijar(false, 0.0)
			_exigir(not antes and durante and not mecanismo.vapor_en(centro), "%s solo tapa activo y dentro" % mecanismo.name)
		else:
			await _comprobar_puerta(mapa, mecanismo as Puerta)


func _comprobar_puerta(mapa: Node3D, puerta: Puerta) -> void:
	var eje: Vector3 = puerta.global_basis.z
	var alguien: CharacterBody3D = _cuerpo(mapa, Medidas.RADIO_JUGADOR, Medidas.ALTURA_JUGADOR,
			puerta.global_position + Vector3.UP * 0.05)
	alguien.collision_layer = Medidas.CAPA_JUGADORES
	await _esperar_navegacion()
	var ocupado: bool = not puerta.despejado()
	# Si aun asi se cierra, no le toca hasta que sale.
	puerta.fijar(true, 10.0)
	await _esperar_navegacion()
	var libre: bool = not alguien.test_move(alguien.transform, eje * 0.5)
	alguien.position += eje * 2.0
	await _esperar_navegacion()
	var cerrada: bool = alguien.test_move(alguien.transform, -eje * 4.0)
	puerta.fijar(false, 5.0)
	await _esperar_navegacion()
	var abierta: bool = not alguien.test_move(alguien.transform, -eje * 4.0)
	_exigir(ocupado and libre and cerrada and abierta and puerta.despejado(),
			"%s no aplasta, bloquea y vuelve a dejar pasar" % puerta.name)
	alguien.free()


func _largo(desde: Vector3, hasta: Vector3) -> float:
	var ruta: PackedVector3Array = _ruta(desde, hasta)
	var largo: float = 0.0
	for i: int in range(1, ruta.size()):
		largo += ruta[i].distance_to(ruta[i - 1])
	return largo


## Con los enlaces ya apagados: lo mas exigente, ir cargando con todo cerrado.
func _comprobar_puertas(mapa: Node3D, mecanismos: Array[Mecanismo], salidas: Array[Salida], andando: Array[float],
		puntos: Dictionary) -> void:
	var puertas: Array = mecanismos.filter(func(m: Mecanismo) -> bool: return m is Puerta)
	var abiertas: Array[float] = []
	var una: Array[Array] = []
	for puerta: Puerta in puertas:
		puerta.fijar(true, 10.0)
		await _esperar_navegacion()
		una.append(_distancias(salidas))
		puerta.fijar(false, 0.0)
	await _esperar_navegacion()
	for puerta: Puerta in puertas:
		var lado: Vector3 = puerta.global_basis.z * 2.2
		abiertas.append(_largo(puerta.global_position + lado, puerta.global_position - lado))
		puerta.fijar(true, 10.0)
	await _esperar_navegacion()
	for i: int in puertas.size():
		var lado: Vector3 = puertas[i].global_basis.z * 2.2
		var cerrada: float = _largo(puertas[i].global_position + lado, puertas[i].global_position - lado)
		_exigir(abiertas[i] < 5.0 and cerrada > abiertas[i] * 2.0,
				"%s: de lado a lado, %.1f m abierta y %.1f m cerrada" % [puertas[i].name, abiertas[i], cerrada])
	_comprobar_rutas(puntos, "andando con las puertas cerradas")
	var rapidez: float = Medidas.VELOCIDAD_JUGADOR * Medidas.FACTOR_CARGANDO
	var con_puertas: Array[float] = _distancias(salidas)
	for i: int in salidas.size():
		print("    salida %d cargando, segundos: %.1f abiertas | %.1f cerrada la 1 | %.1f cerrada la 2 | %.1f las dos" % [
				salidas[i].numero, andando[i] / rapidez, una[0][i] / rapidez, una[1][i] / rapidez, con_puertas[i] / rapidez])
	# Nadie queda encerrado: el robot, con sus saltos, vuelve desde cualquier sitio.
	_fijar_huecos_bajos(true)
	for enlace: Node in _todos_los_enlaces():
		(enlace as NavigationLink3D).enabled = true
	await _esperar_navegacion()
	_comprobar_islas(mapa)
	for puerta: Puerta in puertas:
		puerta.fijar(false, 0.0)
	await _esperar_navegacion()


func _fijar_huecos_bajos(abiertos: bool) -> void:
	for region: Node in get_nodes_in_group("hueco_bajo"):
		(region as NavigationRegion3D).enabled = abiertos


# --- Parkour con el jugador real ---

## Avanza hacia "rumbo" y pulsa saltar o deslizar tras recorrer "marca" metros; con "parada",
## se detiene ahi. Todos corren a la vez, sin chocar entre si.
func _corredor(mapa: Node3D, inicio: Vector3, rumbo: Vector3, datos: Dictionary) -> Dictionary:
	# Sin nombrar Jugador: con --script no hay autoloads al compilar.
	var jugador: CharacterBody3D = (load("res://jugador/jugador.tscn") as PackedScene).instantiate()
	mapa.add_child(jugador)
	jugador.collision_layer = 0
	jugador.collision_mask = Medidas.CAPA_MUNDO
	# Local despues de entrar: sin teclado ni camara.
	jugador.es_local = true
	jugador.set_process(false)
	jugador.colocar(inicio, atan2(-rumbo.x, -rumbo.z), 0)
	jugador.cargando = datos.get("cargando", false)
	var corredor: Dictionary = {"jugador": jugador, "inicio": inicio, "rumbo": rumbo, "marca": INF, "parada": INF,
			"deslizar": false, "pozo": false, "fin": Vector3(NAN, NAN, NAN), "saltado": false, "alto": -INF}
	corredor.merge(datos, true)
	return corredor


func _correr(corredores: Array[Dictionary], segundos: float) -> void:
	for paso: int in int(segundos * Engine.physics_ticks_per_second):
		for c: Dictionary in corredores:
			var j: CharacterBody3D = c["jugador"]
			if is_finite((c["fin"] as Vector3).x):
				continue
			c["alto"] = maxf(c["alto"], j.global_position.y)
			var hecho: float = (j.global_position - (c["inicio"] as Vector3)).dot(c["rumbo"])
			if c["pozo"]:
				_guiar_pozo(c, paso)
			else:
				j.ordenes.movimiento = Vector2.ZERO if hecho >= c["parada"] else Vector2(0, 1)
				var toca: bool = hecho + j.velocity.dot(c["rumbo"]) / 60.0 >= c["marca"]
				if c["deslizar"]:
					j.ordenes.deslizar = toca
				else:
					j.ordenes.saltar = toca and not c["saltado"]
					c["saltado"] = c["saltado"] or j.velocity.y > 3.0
			var cae: bool = j.global_position.y < -1.5
			var posado: bool = j.is_on_floor() and j.velocity.y <= 0.1 and (c["saltado"] or c["pozo"] and j.global_position.y > 5.8)
			if cae or posado:
				c["fin"] = j.global_position
				j.set_physics_process(false)
		await physics_frame
	for c: Dictionary in corredores:
		if not is_finite((c["fin"] as Vector3).x):
			c["fin"] = (c["jugador"] as CharacterBody3D).global_position


## Va de un muro al otro pulsando saltar al tocarlos, como haria una persona.
func _guiar_pozo(c: Dictionary, paso: int) -> void:
	var j: CharacterBody3D = c["jugador"]
	var al_sur: bool = c.get("al_sur", false)
	var z: float = j.global_position.z
	var toca: bool = z > -19.6 if al_sur else z < -20.7
	j.ordenes.saltar = j.is_on_floor() and j.global_position.y < 1.0 or toca and paso % 2 == 0
	# El salto lo despega hacia el otro muro.
	if absf(j.velocity.z) > 5.0 and j.velocity.y > 5.0:
		al_sur = j.velocity.z > 0.0
	if j.global_position.y > 6.0:
		al_sur = true
	c["al_sur"] = al_sur
	j.ordenes.movimiento = Vector2(0, -1 if al_sur else 1)


func _comprobar_parkour(mapa: Node3D) -> void:
	# Se salta desde 1 m antes del borde norte del foso hasta 0,8 m despues (margen de borde).
	var estrecho: Array[Dictionary] = []
	var cargado: Array[Dictionary] = []
	var sin_carrerilla: Array[Dictionary] = []
	var con_carrerilla: Array[Dictionary] = []
	for i: int in 19:
		var borde: float = i * 0.1 - 1.0
		var corto := Vector3(8, 0.05, 4.2)
		var largo := Vector3(8, 0.05, -4)
		if borde <= 0.0:
			estrecho.append(_corredor(mapa, Vector3(0, 0.05, 4), Vector3.BACK, {"marca": 4.0 + borde}))
		cargado.append(_corredor(mapa, Vector3(0, 0.05, 4), Vector3.BACK, {"marca": 4.0 + borde, "cargando": true}))
		sin_carrerilla.append(_corredor(mapa, corto, Vector3.BACK, {"marca": 8.0 + borde - corto.z}))
		con_carrerilla.append(_corredor(mapa, largo, Vector3.BACK, {"marca": 8.0 + borde - largo.z, "borde": borde}))
	var otros: Array[Dictionary] = []
	for dato: Array in [
		["azul 1", Vector3(-10.5, 0.05, -5), Vector3.FORWARD, 2.0, 1.3, false],
		["azul 1 cargando", Vector3(-10.5, 0.05, -5), Vector3.FORWARD, 2.0, 0.0, true],
		["azul 2", Vector3(-11, 1.35, -9), Vector3.RIGHT, 1.3, 2.4, false, 4.0],
		["azul 3", Vector3(-7, 2.45, -8.4), Vector3.FORWARD, 0.6, 3.0, false, 2.5],
		["violeta 1", Vector3(7, 0.05, 5.5), Vector3.RIGHT, 2.0, 1.3, false],
		["violeta 2", Vector3(11, 1.35, 6), Vector3.FORWARD, 1.3, 2.4, false, 4.0],
		["violeta 3", Vector3(10.5, 2.45, 2), Vector3.RIGHT, 0.5, 3.0, false],
		["este 1", Vector3(24, 0.05, -1), Vector3.LEFT, 2.0, 1.3, false],
		["este 2", Vector3(20, 1.35, -1.5), Vector3.BACK, 1.3, 2.4, false, 4.0],
		["este 3", Vector3(20.5, 2.45, 2.5), Vector3.LEFT, 0.5, 3.0, false],
	]:
		otros.append(_corredor(mapa, dato[1], dato[2], {"altura": "escalon " + dato[0], "marca": dato[3], "sube": dato[4],
				"cargando": dato[5], "parada": dato[6] if dato.size() > 6 else INF}))
	# Trepar: andando contra el panel.
	for dato: Array in [["azul", Vector3(-6.5, 3.05, -11.5), Vector3.FORWARD, 6.0], ["torre", Vector3(8.5, 0.05, -8), Vector3.FORWARD, 6.0],
			["violeta", Vector3(21, 0.05, 6), Vector3.LEFT, 3.0], ["norte", Vector3(-18, 0.05, -21), Vector3.BACK, 3.0]]:
		for carga: bool in [false, true]:
			otros.append(_corredor(mapa, dato[1], dato[2], {"altura": "trepada %s%s" % [dato[0], " cargando" if carga else ""],
					"cargando": carga, "sube": dato[3], "parada": 4.0}))
	# Huecos bajos, por los dos lados.
	for dato: Array in [["norte", Vector3(-1.8, 0.05, -10.3), Vector3.BACK], ["sur", Vector3(0, 0.05, 21.6), Vector3.RIGHT]]:
		for lado: float in [-1.0, 1.0]:
			var normal: Vector3 = dato[2] * lado
			for modo: String in ["deslizando", "de pie", "cargando"]:
				otros.append(_corredor(mapa, dato[1] + normal * 3.4, -normal, {"hueco": "%s %s" % [dato[0], modo], "centro": dato[1],
						"pasa": modo == "deslizando", "deslizar": true, "marca": 1.8 if modo == "deslizando" else INF,
						"cargando": modo == "cargando", "parada": 6.0}))
	for x: float in [8.0, 9.0, 10.0]:
		otros.append(_corredor(mapa, Vector3(x, 0.05, -20.2), Vector3.FORWARD, {"pozo": true}))
	var todos: Array[Dictionary] = estrecho + cargado + sin_carrerilla + con_carrerilla + otros
	await _correr(todos, 6.0)

	var cruza := func(c: Dictionary) -> bool: return c["fin"].y > -0.1 and c["fin"].z > 11.0
	_exigir(estrecho.all(cruza), "foso estrecho: %d de %d saltos llegan" % [estrecho.filter(cruza).size(), estrecho.size()])
	_exigir(not cargado.any(cruza), "foso cargando: %d de %d llegan" % [cargado.filter(cruza).size(), cargado.size()])
	_exigir(not sin_carrerilla.any(cruza), "foso ancho sin carrerilla: %d de %d llegan" % [sin_carrerilla.filter(cruza).size(), sin_carrerilla.size()])
	var bien: Array = con_carrerilla.filter(cruza)
	_exigir(bien.size() >= 8, "foso ancho con carrerilla: %d de %d llegan, desde %.1f m respecto al borde" % [bien.size(),
			con_carrerilla.size(), bien[0]["borde"] if not bien.is_empty() else NAN])
	var pozos: int = 0
	for c: Dictionary in otros:
		var fin: Vector3 = c["fin"]
		if c.has("altura"):
			_exigir(absf(fin.y - c["sube"]) < 0.15, "%s: altura final %.2f, esperada %.2f" % [c["altura"], fin.y, c["sube"]])
		elif c.has("hueco"):
			var ha_pasado: bool = (fin - (c["centro"] as Vector3)).dot(c["rumbo"]) > 0.6
			_exigir(ha_pasado == c["pasa"], "hueco %s: %s" % [c["hueco"], "pasa" if ha_pasado else "no pasa"])
		elif fin.y > 5.8:
			pozos += 1
		else:
			print("    pozo: sube hasta %.2f m, acaba en %s" % [c["alto"], fin])
	_exigir(pozos == 3, "pozo de salto de pared: %d de 3 suben a la torre" % pozos)
	for c: Dictionary in todos:
		c["jugador"].free()
	# El robot, de pie, cabe por los huecos bajos.
	for tramo: Array in [[Vector3(-1.8, 0.05, -9), Vector3(0, 0, -2.6)], [Vector3(1.3, 0.05, 21.6), Vector3(-2.6, 0, 0)]]:
		var robot: CharacterBody3D = _cuerpo(mapa, Medidas.RADIO_ROBOT, Medidas.ALTURA_ROBOT, tramo[0])
		await physics_frame
		_exigir(not robot.test_move(robot.transform, tramo[1]), "el robot cabe por el hueco en %s" % tramo[0])
		robot.free()
