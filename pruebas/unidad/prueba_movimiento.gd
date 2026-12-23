extends "res://pruebas/caso.gd"
## Parkour (ADICIONAL.md 1; CONTRATO.md "Parkour") con el jugador real y geometria propia,
## lejos del origen para no tocar lo de otros casos.

const LEJOS: Vector3 = Vector3(3000.0, 0.0, 3000.0)
const P = Tipos.Postura

var _zona: Node3D
var _yo: Node3D
var _usados: Array = []

func _init() -> void:
	limite_segundos = 40.0

func antes() -> void:
	# Mas pasos por segundo real, cada uno igual de largo en el juego.
	Engine.time_scale = 6.0
	Engine.physics_ticks_per_second = 360
	Engine.max_physics_steps_per_frame = 48
	arbol.root.get_node("Eventos").movimiento_usado.connect(_al_usar)
	_montar()

func despues() -> void:
	arbol.root.get_node("Eventos").movimiento_usado.disconnect(_al_usar)
	_zona.free()
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8

func _al_usar(movimiento: StringName) -> void:
	_usados.append(movimiento)

func _montar(con_suelo: bool = true) -> void:
	if _zona != null:
		_zona.free()
	_zona = Node3D.new()
	_zona.position = LEJOS
	arbol.root.add_child(_zona)
	if con_suelo:
		_caja(Vector3(0.0, -0.5, 0.0), Vector3(80.0, 1.0, 80.0))
	_yo = (load("res://jugador/jugador.tscn") as PackedScene).instantiate()
	_yo.configurar(1, 0, true)
	_zona.add_child(_yo)
	_usados.clear()

func _caja(centro: Vector3, medidas: Vector3, trepable: bool = false) -> void:
	var cuerpo: StaticBody3D = StaticBody3D.new()
	cuerpo.collision_layer = Valores.CAPA_MUNDO | (Valores.CAPA_TREPABLE if trepable else 0)
	var forma: CollisionShape3D = CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	forma.shape.size = medidas
	cuerpo.add_child(forma)
	cuerpo.position = centro
	_zona.add_child(cuerpo)

func _pasos(cuantos: int) -> void:
	for i: int in cuantos:
		await arbol.physics_frame

## Relativo a la zona. Mira a -Z y no se mueve.
func _poner(sitio: Vector3) -> void:
	_yo.ordenes.movimiento = Vector2.ZERO
	_yo.ordenes.saltar = false
	_yo.ordenes.deslizar = false
	_yo.colocar(LEJOS + sitio + Vector3.UP * 0.02, 0.0, 0)
	await _pasos(4)

func _sitio() -> Vector3:
	return _yo.global_position - LEJOS

func _tocar_salto() -> void:
	_yo.ordenes.saltar = true
	await _pasos(2)
	_yo.ordenes.saltar = false

## Distancia horizontal de un salto tras correr esos pasos.
func _salto(correr: int, giro_brusco: bool = false) -> float:
	await _poner(Vector3.ZERO)
	_yo.ordenes.movimiento = Vector2(0.0, 1.0)
	await _pasos(correr)
	if giro_brusco:
		_yo.ordenes.giro = PI * 0.6
		await _pasos(8)
	var antes_de_saltar: Vector3 = _sitio()
	await _tocar_salto()
	while not _yo.is_on_floor() and not cancelado:
		await arbol.physics_frame
	return _sitio().distance_to(antes_de_saltar)

func prueba_carrerilla() -> void:
	var normal: float = await _salto(45)
	igual(_usados, [], "antes de 1 s no hay")
	var largo: float = await _salto(75)
	igual(_usados, [&"carrerilla"], "se anuncia una vez")
	comprobar(largo > normal * 1.2, "llega mas lejos: %.2f y %.2f m" % [normal, largo])
	_usados.clear()
	var girado: float = await _salto(75, true)
	igual(_usados, [], "un giro brusco la pierde")
	comprobar(girado < largo - 1.0, "salto normal: %.2f m" % girado)
	_yo.cargando = true
	await _salto(100)
	igual(_usados, [], "cargando no hay")

func prueba_carrerilla_aguanta_una_curva_suave() -> void:
	await _poner(Vector3.ZERO)
	_yo.ordenes.movimiento = Vector2(0.0, 1.0)
	for i: int in 80:
		_yo.ordenes.giro += deg_to_rad(90.0) / 60.0
		await arbol.physics_frame
	await _tocar_salto()
	igual(_usados, [&"carrerilla"], "curva de 90 grados por segundo")

func prueba_deslizarse_bajo_un_techo() -> void:
	_caja(Vector3(0.0, 2.0, -12.0), Vector3(6.0, 2.0, 14.0))
	await _poner(Vector3(0.0, 0.0, 0.0))
	_yo.ordenes.movimiento = Vector2(0.0, 1.0)
	await _pasos(80)
	comprobar(_sitio().z > -5.0, "de pie no cabe bajo un techo de 1 m")
	await _poner(Vector3(0.0, 0.0, 0.0))
	_yo.ordenes.movimiento = Vector2(0.0, 1.0)
	await _pasos(25)
	_yo.ordenes.deslizar = true
	await _pasos(10)
	igual([_yo.postura, _usados], [P.DESLIZANDO, [&"deslizar"]], "se desliza")
	igual(_yo._forma.shape.height, Valores.ALTURA_DESLIZANDO, "capsula baja")
	await _pasos(50)
	# Pasada la duracion y con la tecla suelta sigue debajo.
	_yo.ordenes.deslizar = false
	await _pasos(10)
	comprobar(_sitio().z < -6.0 and _sitio().z > -18.0, "esta debajo: %s" % _sitio())
	igual(_yo.postura, P.DESLIZANDO, "no se levanta bajo el techo")
	comprobar(_yo._camara.global_position.y < 1.0 or not _yo.primera_persona, "camara bajo el techo")
	await _tocar_salto()
	comprobar(_sitio().y < 0.1, "ni salta")
	_yo.recibir_golpe(Vector3.ZERO)
	await _pasos(10)
	igual(_yo.postura, P.DESLIZANDO, "ni aturdido")
	await _pasos(260)
	igual([_yo.postura, _yo._forma.shape.height], [P.NORMAL, Valores.ALTURA_JUGADOR], "fuera se levanta")
	comprobar(_sitio().z < -19.0, "no se queda atrapado: %s" % _sitio())

func prueba_deslizarse_exige_correr_y_recarga() -> void:
	await _poner(Vector3.ZERO)
	_yo.ordenes.deslizar = true
	await _pasos(10)
	igual(_yo.postura, P.NORMAL, "quieto no")
	_yo.ordenes.deslizar = false
	_yo.ordenes.movimiento = Vector2(0.0, 1.0)
	await _pasos(20)
	_yo.ordenes.deslizar = true
	await _pasos(5)
	_yo.ordenes.deslizar = false
	await _pasos(3)
	igual(_yo.postura, P.NORMAL, "soltar la tecla lo termina")
	_yo.ordenes.deslizar = true
	await _pasos(20)
	igual(_yo.postura, P.NORMAL, "recarga")
	_yo.ordenes.deslizar = false
	await _pasos(30)
	_yo.ordenes.deslizar = true
	await _pasos(3)
	igual(_yo.postura, P.DESLIZANDO, "recuperado")
	_yo.recibir_golpe(Vector3.ZERO)
	await _pasos(3)
	igual(_yo.postura, P.NORMAL, "aturdirse lo corta")
	_yo.recuperarse()
	_yo.cargando = true
	_yo.ordenes.deslizar = false
	await _pasos(60)
	_yo.ordenes.deslizar = true
	await _pasos(5)
	igual(_yo.postura, P.NORMAL, "cargando no")

func _trepar(cargando: bool) -> float:
	_montar()
	_caja(Vector3(0.0, 3.0, -4.0), Vector3(4.0, 6.0, 4.0), true)
	_yo.cargando = cargando
	await _poner(Vector3(0.0, 0.0, -1.2))
	_yo.ordenes.movimiento = Vector2(0.0, 1.0)
	var pasos: int = 0
	while pasos < 600 and not (_sitio().y > 5.9 and _yo.is_on_floor()):
		await arbol.physics_frame
		pasos += 1
	igual([_yo.postura, _sitio().y > 5.9], [P.NORMAL, true], "acaba de pie arriba, cargando %s: %s" % [cargando, _sitio()])
	return pasos / 60.0

func prueba_trepar() -> void:
	var libre: float = await _trepar(false)
	igual(_usados, [&"trepar"], "se anuncia una vez")
	var lento: float = await _trepar(true)
	comprobar(absf(lento / libre - 2.0) < 0.3, "cargando tarda el doble: %.2f y %.2f s" % [libre, lento])

func prueba_trepar_se_suelta() -> void:
	_caja(Vector3(0.0, 3.0, -4.0), Vector3(4.0, 6.0, 4.0), true)
	await _poner(Vector3(0.0, 0.0, -1.2))
	_yo.ordenes.movimiento = Vector2(0.0, 1.0)
	await _pasos(50)
	igual(_yo.postura, P.TREPANDO, "trepa")
	_yo.recibir_golpe(Vector3.ZERO)
	await _pasos(30)
	igual(_yo.postura, P.NORMAL, "el golpe lo suelta")
	comprobar(_sitio().y < 1.5, "y cae: %.2f m" % _sitio().y)
	_yo.recuperarse()
	await _pasos(30)
	igual(_yo.postura, P.TREPANDO, "vuelve a agarrarse")
	_yo.ordenes.movimiento = Vector2.ZERO
	await _pasos(3)
	igual(_yo.postura, P.NORMAL, "sin avanzar se suelta")

func prueba_solo_se_trepa_lo_trepable() -> void:
	_caja(Vector3(0.0, 3.0, -4.0), Vector3(4.0, 6.0, 4.0))
	await _poner(Vector3(0.0, 0.0, -1.2))
	_yo.ordenes.movimiento = Vector2(0.0, 1.0)
	await _pasos(60)
	igual([_yo.postura, _sitio().y < 0.1], [P.NORMAL, true], "muro liso")

## Salta hacia el muro de la derecha y vuelve a pulsar al tocarlo.
func _contra_el_muro() -> void:
	await _poner(Vector3(0.0, 0.0, 0.0))
	_yo.ordenes.movimiento = Vector2(1.0, 0.0)
	await _tocar_salto()
	await _pasos(18)
	await _tocar_salto()

func prueba_salto_de_pared() -> void:
	_caja(Vector3(2.0, 5.0, 0.0), Vector3(2.0, 10.0, 10.0))
	await _contra_el_muro()
	igual(_usados, [&"pared"], "salta del muro")
	comprobar(_yo.velocity.x < -3.0 and _yo.velocity.y > 5.0, "hacia fuera y arriba: %s" % _yo.velocity)
	# Vuelve al mismo muro sin tocar el suelo.
	var salto_otra_vez: bool = false
	for i: int in 60:
		_yo.ordenes.saltar = i % 6 < 3
		await arbol.physics_frame
		if _yo.is_on_floor():
			break
		salto_otra_vez = salto_otra_vez or _usados.size() > 1
	igual(salto_otra_vez, false, "no repite en el mismo muro")
	_usados.clear()
	await _contra_el_muro()
	igual(_usados, [&"pared"], "tras pisar el suelo, si")
	_usados.clear()
	_yo.cargando = true
	await _contra_el_muro()
	igual(_usados, [], "cargando no")

func prueba_mismo_muro_en_dos_piezas() -> void:
	_caja(Vector3(2.0, 5.0, 2.5), Vector3(2.0, 10.0, 5.0))
	_caja(Vector3(2.0, 5.0, -2.5), Vector3(2.0, 10.0, 5.0))
	await _poner(Vector3(0.55, 0.0, 0.4))
	_yo.ordenes.movimiento = Vector2(0.7, 0.7)
	for i: int in 70:
		_yo.ordenes.saltar = i % 8 < 4
		await arbol.physics_frame
		if i > 20 and _yo.is_on_floor():
			break
	comprobar(_usados.size() <= 1, "saltos de pared: %s" % [_usados])

func prueba_pozo_de_dos_muros() -> void:
	_caja(Vector3(-2.5, 10.0, 0.0), Vector3(2.0, 20.0, 6.0))
	_caja(Vector3(2.5, 10.0, 0.0), Vector3(2.0, 20.0, 6.0))
	await _poner(Vector3(1.0, 0.0, 0.0))
	var lado: float = 1.0
	var alto: float = 0.0
	var espera: int = 0
	for i: int in 240:
		_yo.ordenes.movimiento = Vector2(lado, 0.0)
		espera -= 1
		_yo.ordenes.saltar = espera > 0
		if espera < -3 and _sitio().x * lado > 1.0 and (_yo.is_on_floor() or _yo.velocity.y < 3.0):
			espera = 3
			if not _yo.is_on_floor():
				lado = -lado
		await arbol.physics_frame
		alto = maxf(alto, _sitio().y)
	comprobar(alto > 6.0, "alternando muros sube %.1f m" % alto)

func prueba_borde_sin_enganche() -> void:
	_caja(Vector3(0.0, 0.875, -6.0), Vector3(6.0, 1.75, 6.0))
	for cargando: bool in [false, true]:
		_yo.cargando = cargando
		await _poner(Vector3(0.0, 0.0, -1.0))
		_yo.ordenes.movimiento = Vector2(0.0, 1.0)
		await _pasos(6)
		await _tocar_salto()
		await _pasos(60)
		igual(_sitio().y > 1.7, not cargando, "borde de 1,75 m, cargando %s: %s" % [cargando, _sitio()])

func prueba_postura_en_otra_instancia() -> void:
	var otro: Node3D = (load("res://jugador/jugador.tscn") as PackedScene).instantiate()
	otro.configurar(2, 1, false)
	_zona.add_child(otro)
	var estado: Dictionary = {"posicion": LEJOS, "giro": 0.0, "inclinacion": 0.0, "serie": 0, "postura": P.DESLIZANDO}
	otro.aplicar_estado_red(estado)
	igual([otro.postura, otro._forma.shape.height], [P.DESLIZANDO, Valores.ALTURA_DESLIZANDO], "se agacha")
	igual(_yo._forma.shape.height, Valores.ALTURA_JUGADOR, "solo el")
	for raro: Variant in [99, "tumbado", null]:
		estado["postura"] = raro
		otro.aplicar_estado_red(estado)
		igual(otro.postura, P.DESLIZANDO, "postura no valida: %s" % [raro])
	igual(_yo.obtener_estado_red()["postura"], P.NORMAL, "viaja en el estado")
