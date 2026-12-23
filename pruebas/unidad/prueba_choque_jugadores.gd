extends "res://pruebas/caso.gd"
## Los jugadores no se atraviesan, y uno superpuesto a otro puede salir.

var _mundo: Node3D


func antes() -> void:
	_mundo = Node3D.new()
	arbol.root.add_child(_mundo)
	var suelo := StaticBody3D.new()
	suelo.collision_layer = Valores.CAPA_MUNDO
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(40.0, 1.0, 40.0)
	forma.shape = caja
	forma.position.y = -0.5
	suelo.add_child(forma)
	_mundo.add_child(suelo)


func despues() -> void:
	_mundo.queue_free()


func _crear(id: int, local: bool, posicion: Vector3) -> Jugador:
	var jugador: Jugador = (load("res://jugador/jugador.tscn") as PackedScene).instantiate()
	jugador.configurar(id, id - 1, local)
	_mundo.add_child(jugador)
	jugador.colocar(posicion, 0.0, 0)
	return jugador


func _avanzar(jugador: Jugador, pasos: int) -> void:
	jugador.ordenes.movimiento = Vector2(0.0, 1.0)
	for i: int in pasos:
		await arbol.physics_frame


func prueba_no_se_atraviesan() -> void:
	var local: Jugador = _crear(1, true, Vector3(0.0, 0.05, 3.0))
	var otro: Jugador = _crear(2, false, Vector3(0.0, 0.05, 0.0))
	await _avanzar(local, 60)
	comprobar(local.global_position.z >= otro.global_position.z + Valores.RADIO_JUGADOR * 2.0 - 0.1,
			"se detiene ante el otro: %s" % local.global_position)


func prueba_sale_si_estan_superpuestos() -> void:
	var local: Jugador = _crear(1, true, Vector3(0.0, 0.05, -0.1))
	_crear(2, false, Vector3(0.0, 0.05, 0.0))
	await _avanzar(local, 60)
	comprobar(local.global_position.z < -3.0, "no queda atrapado: %s" % local.global_position)
	comprobar(local.global_position.y < 0.3, "sigue en el suelo: %s" % local.global_position)
