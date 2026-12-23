extends SceneTree
## Genera mapa_gris.tscn y su malla de navegacion. Sobrescribe ambos archivos:
## los cambios se hacen aqui, no en la escena. Aqui van las colisiones y las rutas;
## el aspecto lo pone generar_vestido.gd, sin tocarlas.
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
##   Tramo ancho del foso, de 7,3 m: solo con carrerilla. Cuenta con el margen de borde y el
##   bordillo del jugador; comprobar_mapa.gd lo mide con el jugador real.
##   Hueco bajo de 1,4 m: pasan el robot y quien se desliza; ni de pie ni cargando.
##
## RECINTO DE LA PLAZA. Hacia el norte se sale por la puerta 1 o el hueco bajo; hacia el oeste,
##   por la puerta 2; hacia el sur, siempre abierto, entre el foso y MuroOeste. Con las dos
##   puertas cerradas todo sigue unido andando por el sur y los pasillos exteriores.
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
## Desde esta x hasta FOSO_X2 el foso es mas ancho y pide carrerilla.
const FOSO_X_ANCHO := 4.0
const FOSO_Z_ANCHO := 15.3
const ALTO_BAJO := 1.4
const ANCHO_BAJO := 2.2
const ALTO_BARRERA := 15.0

## Pie de cada salida, de la 1 a la 8 en el sentido del reloj. La coordenada libre es impar para
## encajar con los paneles de 2 m. comprobar_mapa.gd imprime sus distancias.
const SALIDAS: Array[Vector3] = [
	Vector3(-13, 0, -25), Vector3(15, 0, -25), Vector3(25, 0, -17), Vector3(13, 0, 25),
	Vector3(-7, 0, 25), Vector3(-19, 0, 25), Vector3(-25, 0, 11), Vector3(-25, 0, -17),
]

## Recast deja la malla entre 0,3 y 0,4 m por encima del suelo; se baja al guardarla.
const DESFASE_MALLA := 0.3

const Vestido := preload("res://mapas/generar_vestido.gd")

var _raiz: Node3D
var _region: NavigationRegion3D
var _geometria: Node3D
var _enlaces: Node3D
var _mecanismos: Node3D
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
	# Las puertas se hornean cerradas; cada una aporta despues su propio tramo.
	var tapas: Array[Node] = _crear_mecanismos()
	var bajos: Array[NavigationRegion3D] = _crear_huecos_bajos(tapas)
	await physics_frame
	_region.bake_navigation_mesh(false)
	for tapa: Node in tapas:
		tapa.free()
	_limpiar_malla(_region.navigation_mesh)
	for nodo: Node in _mecanismos.get_children():
		if nodo is Puerta:
			(nodo as Puerta).paso = _tramo((nodo as Puerta).transform, Puerta.ANCHO, _region.navigation_mesh)
	for bajo: NavigationRegion3D in bajos:
		bajo.navigation_mesh = _tramo(bajo.transform, ANCHO_BAJO, _region.navigation_mesh)
	# Despues de hornear: ni la boveda ni las salidas cuentan para la navegacion.
	var huecos: Array[AABB] = _crear_salidas()
	_raiz.add_child((load("res://mapas/boveda.tscn") as PackedScene).instantiate())
	Vestido.new().vestir(_raiz, _solidos, _dentro_de_solido, huecos)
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
	var ancho_mayor: float = FOSO_Z_ANCHO - FOSO_Z1
	if lejos_libre + 1.0 > ancho_mayor or lejos_libre * Medidas.FACTOR_SALTO_CARRERILLA + 0.5 < ancho_mayor:
		push_error("El tramo ancho del foso ya no separa saltar con y sin carrerilla")
		valido = false
	if ALTO_BAJO > Medidas.ALTURA_JUGADOR - 0.2 or ALTO_BAJO < Medidas.ALTURA_ROBOT + 0.1:
		push_error("Los huecos bajos ya no distinguen al robot de un jugador de pie")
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
	_caja("SueloSur", "suelo", -b, FOSO_X_ANCHO, -8, 0, FOSO_Z2, b)
	_caja("SueloSurEste", "suelo", FOSO_X_ANCHO, b, -8, 0, FOSO_Z_ANCHO, b)
	_caja("SueloOeste", "suelo", -b, FOSO_X1, -8, 0, FOSO_Z1, FOSO_Z2)
	_caja("SueloEste", "suelo", FOSO_X2, b, -8, 0, FOSO_Z1, FOSO_Z_ANCHO)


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
	_caja("TrepadaNorte", "trepable", -19.5, -16.5, 0, NIVEL_1, -19.1, -19, true)


func _crear_muros() -> void:
	var b: float = LADO + GROSOR
	_caja("LimiteNorte", "norte", -b, b, 0, MURO_ALTO, -b, -LADO)
	_caja("LimiteSur", "sur", -b, b, 0, MURO_ALTO, LADO, b)
	_caja("LimiteOeste", "oeste", -b, -LADO, 0, MURO_ALTO, -LADO, LADO)
	_caja("LimiteEste", "este", LADO, b, 0, MURO_ALTO, -LADO, LADO)
	# Por encima no se ve, pero cierra el paso a quien encadene saltos de pared en una esquina.
	_barrera("BarreraNorte", Vector3(0, 0, -LADO - GROSOR / 2.0), Vector3(b * 2.0, 0, GROSOR))
	_barrera("BarreraSur", Vector3(0, 0, LADO + GROSOR / 2.0), Vector3(b * 2.0, 0, GROSOR))
	_barrera("BarreraOeste", Vector3(-LADO - GROSOR / 2.0, 0, 0), Vector3(GROSOR, 0, b * 2.0))
	_barrera("BarreraEste", Vector3(LADO + GROSOR / 2.0, 0, 0), Vector3(GROSOR, 0, b * 2.0))
	# Plaza central
	_muro("MuroPlazaNorte", Vector2(-6, -5), Vector2(-1, -5))
	_muro("MuroPlazaEste", Vector2(6, -3), Vector2(6, 3))
	_muro("MuroPlazaOeste", Vector2(-12, -2), Vector2(-12, 5))
	# Cierre norte de la plaza: puerta 1 y hueco bajo.
	_muro_con_huecos("CierreNorte", Vector2(-4, -10.3), Vector2(6, -10.3),
			[Vector3(-2.9, -0.7, ALTO_BAJO), Vector3(1.5, 4.5, Puerta.ALTO)])
	# Zona oeste. El cierre sigue junto a la rampa hasta donde ya no se sube de un salto.
	_muro_con_huecos("CierreOeste", Vector2(-14.7, -7), Vector2(-14.7, 2.3), [Vector3(-2.7, 0.3, Puerta.ALTO)])
	_muro("CierreRampa", Vector2(-17, 2), Vector2(-14.4, 2))
	_muro("MuroOeste", Vector2(-17, 2), Vector2(-17, 17))
	_muro("SalienteOeste", Vector2(-25, -12), Vector2(-22.8, -12))
	# Zona sur
	_muro("MuroSurA", Vector2(-14, 16), Vector2(0, 16))
	_muro("MuroSurB", Vector2(-9, 16), Vector2(-9, 21))
	_muro_con_huecos("MuroSurC", Vector2(0, 16), Vector2(0, 25), [Vector3(20.5, 22.7, ALTO_BAJO)])
	_muro("MuroSurD", Vector2(4, 18), Vector2(12, 18))
	_muro("MuroSurE", Vector2(17, 18.5), Vector2(17, 22))
	# Pasillos norte y este. MuroPozo y la torre forman el pozo de salto de pared.
	_muro("MuroPozo", Vector2(7, -21.6), Vector2(11, -21.6), MURO_ALTO)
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
	# Por el tramo ancho el robot no salta: rodea por el estrecho.
	for x: float in [-7.0, 0.0, 3.0]:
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
	_enlace("TrepadaNorte", trepar, Vector3(-18, 0, -19.8), Vector3(-18, NIVEL_1, -18.2))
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


## Ocho salidas en los limites. Devuelve los huecos que el vestido deja libres.
func _crear_salidas() -> Array[AABB]:
	var padre: Node3D = _grupo("Salidas", _raiz)
	var escena: PackedScene = load("res://mapas/salida.tscn")
	var huecos: Array[AABB] = []
	for i: int in SALIDAS.size():
		var salida := escena.instantiate() as Salida
		var lugar: Vector3 = SALIDAS[i]
		salida.name = "Salida%d" % (i + 1)
		salida.numero = i + 1
		salida.position = lugar
		var hacia_dentro := (Vector3(-signf(lugar.x), 0, 0) if absf(lugar.x) == LADO
				else Vector3(0, 0, -signf(lugar.z)))
		salida.basis = Basis.looking_at(hacia_dentro)
		padre.add_child(salida)
		var ancho: Vector3 = salida.basis.x.abs() * Salida.ANCHO + hacia_dentro.abs() * 2.0
		ancho.y = Salida.ALTO_HUECO
		huecos.append(AABB(lugar - Vector3(ancho.x, 0, ancho.z) / 2.0, ancho).grow(-0.05))
	return huecos


## Devuelve los cuerpos provisionales que cierran las puertas al hornear.
func _crear_mecanismos() -> Array[Node]:
	_mecanismos = _grupo("Mecanismos", _raiz)
	var norte := Vector3.FORWARD
	var sur := Vector3.BACK
	var este := Vector3.RIGHT
	var oeste := Vector3.LEFT
	# La cara visible del mando es la normal de su pared.
	var tapas: Array[Node] = [
		_puerta(1, Vector3(3, 0, -10.3), 0.0, [[Vector3(0.4, 0, -10), sur], [Vector3(0.4, 0, -10.6), norte]]),
		_puerta(2, Vector3(-14.7, 0, -1.2), PI / 2.0, [[Vector3(-14.4, 0, 1.2), este], [Vector3(-15, 0, 1), oeste]]),
	]
	# Hacia el este, junto al foso: ayuda a quien va a la salida 4, la mas larga cargando.
	_cinta(3, Vector3(-3.5, 0, 14.1), -PI / 2.0, Vector2(2.2, 11),
			[[Vector3(-10.1, 0, 15.7), norte], [Vector3(-0.95, 0, 15.7), norte]])
	# Hacia el oeste, por el pasillo norte: ayuda a ir a la 1 y la 8 y estorba para volver.
	_cinta(4, Vector3(-10, 0, -20.45), PI / 2.0, Vector2(2, 9),
			[[Vector3(-15.5, 0, -19), norte], [Vector3(-4.8, 0, -19), norte]])
	_vapor(5, Vector3(1, 0, -16), Vector3(9.6, 3.6, 6),
			[[Vector3(6, 0, -11.8), oeste], [Vector3(0.7, 0, -22.8), oeste]])
	_vapor(6, Vector3(-13.6, 0, 12.6), Vector3(6.1, 3.6, 6.1),
			[[Vector3(-16.7, 0, 8), este], [Vector3(-17.3, 0, 14), oeste]])
	return tapas


func _mecanismo(escena: String, numero: int, lugar: Vector3, giro: float, mandos: Array) -> Mecanismo:
	var nodo := (load("res://mapas/%s.tscn" % escena) as PackedScene).instantiate() as Mecanismo
	nodo.name = "%s%d" % [escena.capitalize(), numero]
	nodo.numero = numero
	nodo.transform = Transform3D(Basis(Vector3.UP, giro), lugar)
	var lista: Array[Transform3D] = []
	for mando: Array in mandos:
		lista.append(nodo.transform.affine_inverse() * Transform3D(Basis.looking_at(mando[1]), mando[0]))
	nodo.mandos = lista
	return nodo


func _puerta(numero: int, lugar: Vector3, giro: float, mandos: Array) -> Node:
	var puerta: Mecanismo = _mecanismo("puerta", numero, lugar, giro, mandos)
	_mecanismos.add_child(puerta)
	return _tapa(puerta.transform, Vector3(Puerta.ANCHO + 0.1, Puerta.ALTO, GROSOR))


func _tapa(lugar: Transform3D, medidas: Vector3) -> Node:
	var tapa := StaticBody3D.new()
	tapa.collision_layer = Medidas.CAPA_MUNDO
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = medidas
	forma.shape = caja
	tapa.add_child(forma)
	tapa.transform = lugar.translated(Vector3.UP * medidas.y / 2.0)
	_geometria.add_child(tapa)
	return tapa


## Cada hueco bajo tiene su propia region, en el grupo "hueco_bajo": el robot pasa, pero
## quien va cargando no cabe y su ruta no debe contar con ella.
func _crear_huecos_bajos(tapas: Array[Node]) -> Array[NavigationRegion3D]:
	var grupo: Node3D = _grupo("HuecosBajos", _raiz)
	var regiones: Array[NavigationRegion3D] = []
	for lugar: Transform3D in [Transform3D(Basis.IDENTITY, Vector3(-1.8, 0, -10.3)),
			Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 0, 21.6))]:
		var region := NavigationRegion3D.new()
		region.name = "HuecoBajo%d" % (regiones.size() + 1)
		region.transform = lugar
		region.add_to_group("hueco_bajo", true)
		grupo.add_child(region)
		regiones.append(region)
		tapas.append(_tapa(lugar, Vector3(ANCHO_BAJO + 0.1, ALTO_BAJO, GROSOR)))
	return regiones


func _cinta(numero: int, lugar: Vector3, giro: float, medidas: Vector2, mandos: Array) -> void:
	var cinta := _mecanismo("cinta", numero, lugar, giro, mandos) as Cinta
	cinta.ancho = medidas.x
	cinta.largo = medidas.y
	_mecanismos.add_child(cinta)


func _vapor(numero: int, lugar: Vector3, medidas: Vector3, mandos: Array) -> void:
	var vapor := _mecanismo("vapor", numero, lugar, 0.0, mandos) as Vapor
	vapor.medidas = medidas
	_mecanismos.add_child(vapor)


## Rectangulo que une los bordes de la malla a los dos lados del vano. Sus lados coinciden con
## ellos, y el mapa de navegacion une las regiones que se tocan.
func _tramo(lugar: Transform3D, ancho: float, malla: NavigationMesh) -> NavigationMesh:
	var vertices: PackedVector3Array = malla.get_vertices()
	var a_local: Transform3D = lugar.affine_inverse()
	# El mas cercano por cada lado: (z, y).
	var antes := Vector2(-INF, 0)
	var despues := Vector2(INF, 0)
	for i: int in malla.get_polygon_count():
		var poligono: PackedInt32Array = malla.get_polygon(i)
		for k: int in poligono.size():
			var p: Vector3 = a_local * vertices[poligono[k]]
			var q: Vector3 = a_local * vertices[poligono[(k + 1) % poligono.size()]]
			if absf(p.y) > 0.5 or absf(q.y) > 0.5 or p.x * q.x > 0.0 or is_equal_approx(p.x, q.x):
				continue
			var corte: Vector3 = p.lerp(q, p.x / (p.x - q.x))
			if corte.z < 0.0 and corte.z > antes.x:
				antes = Vector2(corte.z, corte.y)
			elif corte.z > 0.0 and corte.z < despues.x:
				despues = Vector2(corte.z, corte.y)
	if antes.x < -2.0 or despues.x > 2.0:
		push_error("La malla no llega al vano en %s" % lugar.origin)
	var medio: float = ancho / 2.0 - malla.agent_radius
	var tramo := NavigationMesh.new()
	tramo.cell_size = malla.cell_size
	tramo.cell_height = malla.cell_height
	tramo.set_vertices(PackedVector3Array([Vector3(-medio, antes.y, antes.x), Vector3(medio, antes.y, antes.x),
			Vector3(medio, despues.y, despues.x), Vector3(-medio, despues.y, despues.x)]))
	tramo.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	return tramo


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
	# Nave cerrada: fondo oscuro, relleno neutro en toda sombra y claraboyas calidas.
	ajustes.background_mode = Environment.BG_COLOR
	ajustes.background_color = Color("0f242b")
	ajustes.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ajustes.ambient_light_color = Color(0.86, 0.88, 0.92)
	ajustes.ambient_light_energy = 0.46
	entorno.environment = ajustes
	_raiz.add_child(entorno)
	var sol := DirectionalLight3D.new()
	sol.name = "Sol"
	sol.rotation_degrees = Vector3(-58, -35, 0)
	sol.light_color = Color("ffe4b8")
	sol.light_energy = 0.44
	sol.shadow_enabled = true
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_max_distance = 60.0
	_raiz.add_child(sol)


# --- Piezas ---

func _grupo(nombre: String, padre: Node) -> Node3D:
	var nodo := Node3D.new()
	nodo.name = nombre
	padre.add_child(nodo)
	return nodo


func _caja(nombre: String, tipo: String, x1: float, x2: float, y1: float, y2: float,
		z1: float, z2: float, trepable: bool = false) -> void:
	var tamano := Vector3(x2 - x1, y2 - y1, z2 - z1)
	var forma := BoxShape3D.new()
	forma.size = tamano
	var centro := Vector3(x1 + x2, y1 + y2, z1 + z2) / 2.0
	_solido(nombre, forma, Transform3D(Basis.IDENTITY, centro), trepable)
	_solidos.append({"tipo": tipo, "caja": AABB(Vector3(x1, y1, z1), tamano), "rampa": ""})


## Cuna maciza. Sube hacia el norte (-z) o, si no, hacia el este (+x).
func _rampa(nombre: String, tipo: String, x1: float, x2: float, y1: float, y2: float,
		z1: float, z2: float, al_norte: bool) -> void:
	var largo: float = z2 - z1 if al_norte else x2 - x1
	var ancho: float = x2 - x1 if al_norte else z2 - z1
	var alto: float = y2 - y1
	var forma := ConvexPolygonShape3D.new()
	var puntos := PackedVector3Array()
	for lado: float in [-ancho / 2.0, ancho / 2.0]:
		puntos.append(Vector3(-largo / 2.0, -alto / 2.0, lado))
		puntos.append(Vector3(largo / 2.0, -alto / 2.0, lado))
		puntos.append(Vector3(largo / 2.0, alto / 2.0, lado))
	forma.points = puntos
	var base := Basis(Vector3.UP, PI / 2.0 if al_norte else 0.0)
	var centro := Vector3(x1 + x2, y1 + y2, z1 + z2) / 2.0
	_solido(nombre, forma, Transform3D(base, centro), false)
	_solidos.append({"tipo": tipo, "caja": AABB(Vector3(x1, y1, z1), Vector3(x2 - x1, alto, z2 - z1)),
			"rampa": "norte" if al_norte else "este"})


func _solido(nombre: String, forma: Shape3D, lugar: Transform3D, trepable: bool) -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = nombre
	cuerpo.transform = lugar
	cuerpo.collision_layer = Medidas.CAPA_MUNDO | (Medidas.CAPA_TREPABLE if trepable else 0)
	cuerpo.collision_mask = 0
	var colision := CollisionShape3D.new()
	colision.name = "Forma"
	colision.shape = forma
	cuerpo.add_child(colision)
	_geometria.add_child(cuerpo)


## Muro recto alineado con un eje, entre dos puntos (x, z).
func _muro(nombre: String, desde: Vector2, hasta: Vector2, alto: float = MURO,
		bajo: float = 0.0) -> void:
	var m: float = GROSOR / 2.0
	if is_equal_approx(desde.x, hasta.x):
		_caja(nombre, "muro", desde.x - m, desde.x + m, bajo, alto, desde.y, hasta.y)
	else:
		_caja(nombre, "muro", desde.x, hasta.x, bajo, alto, desde.y - m, desde.y + m)


## Muro con vanos. Cada hueco: (desde, hasta, alto) sobre el eje del muro.
func _muro_con_huecos(nombre: String, desde: Vector2, hasta: Vector2, huecos: Array[Vector3]) -> void:
	var en_x: bool = is_equal_approx(desde.y, hasta.y)
	var fijo: float = desde.y if en_x else desde.x
	var punto := func(t: float) -> Vector2: return Vector2(t, fijo) if en_x else Vector2(fijo, t)
	var inicio: float = desde.x if en_x else desde.y
	var fin: float = hasta.x if en_x else hasta.y
	var i: int = 1
	for hueco: Vector3 in huecos:
		_muro("%s%d" % [nombre, i], punto.call(inicio), punto.call(hueco.x))
		_muro("%sDintel%d" % [nombre, i], punto.call(hueco.x), punto.call(hueco.y), MURO, hueco.z)
		inicio = hueco.y
		i += 1
	_muro("%s%d" % [nombre, i], punto.call(inicio), punto.call(fin))


## Solo colision, sobre los muros exteriores.
func _barrera(nombre: String, lugar: Vector3, medidas: Vector3) -> void:
	var forma := BoxShape3D.new()
	forma.size = medidas + Vector3.UP * (ALTO_BARRERA - MURO_ALTO)
	_solido(nombre, forma, Transform3D(Basis.IDENTITY, lugar + Vector3.UP * (ALTO_BARRERA + MURO_ALTO) / 2.0), false)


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
