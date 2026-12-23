extends RefCounted
## Como se mueve el jugador en su instancia duena: correr, saltar y parkour
## (ADICIONAL.md 1). Lee sus ordenes y mueve su cuerpo; no sabe nada de reglas ni de red.

## Cada vez que hace un movimiento especial: "carrerilla", "deslizar", "trepar" o "pared".
signal usado(movimiento: StringName)

const Postura = Tipos.Postura

const _ACELERACION_SUELO: float = 80.0
const _ACELERACION_AIRE: float = 40.0
const _FRENADO_ATURDIDO: float = 9.0
const _CAIDA_MAXIMA: float = 30.0
## Salto permitido justo despues de dejar el suelo. No se aplica al cargar: el mapa
## cuenta con que los fosos no se cruzan con el robot en brazos.
const _MARGEN_BORDE: float = 0.12
## Una pulsacion un poco antes de tiempo tambien vale: al aterrizar o al llegar al muro.
const _MARGEN_PULSACION: float = 0.15
## Bordes algo mas altos que los pies que se suben sin engancharse. Tampoco al cargar.
const _BORDILLO: float = 0.3

# Carrerilla: corre casi a tope y su rumbo no se separa mas de esto del que traia.
const _RAPIDEZ_CARRERILLA: float = 0.85
const _GIRO_CARRERILLA: float = deg_to_rad(50.0)
## Lo que el rumbo recordado se acerca al actual, por segundo: las curvas suaves no la pierden.
const _SEGUIR_RUMBO: float = deg_to_rad(150.0)

const _RAPIDEZ_MINIMA_DESLIZAR: float = 4.0
## Con algo bajo encima no puede levantarse, asi que avanza agachado.
const _FACTOR_AGACHADO: float = 0.5
const _MARGEN_PULSACION_DESLIZAR: float = 0.3
const _VIRAJE_DESLIZANDO: float = deg_to_rad(70.0)

## Holgura entre la capsula y un muro para considerar que lo toca.
const _TOQUE: float = 0.25
## Coseno del angulo maximo entre las ordenes y la pared al trepar.
const _HACIA_PARED: float = 0.45
const _LATERAL_TREPANDO: float = 2.0
const _ENTRADA_BORDE: float = 3.5
const _DURACION_ENTRADA: float = 0.4
## Tras el salto de pared no manda sobre su rumbo: si no, volveria enseguida al mismo muro.
const _SIN_CONTROL: float = 0.22
const _RAYOS_PARED: int = 12

var postura: Postura = Postura.NORMAL

var _cuerpo: Jugador
var _sin_suelo: float = INF
var _pulsacion_salto: float = INF
var _saltar_antes: bool = false
var _pulsacion_deslizar: float = INF
var _deslizar_antes: bool = false
## Rapidez horizontal que conserva en el aire.
var _tope_aire: float = Valores.VELOCIDAD_JUGADOR

var _corriendo: float = 0.0
var _rumbo: Vector3 = Vector3.ZERO

var _deslizado: float = 0.0
var _recarga_deslizar: float = 0.0
var _hacia: Vector3 = Vector3.ZERO

var _sin_control: float = 0.0
var _sin_pared: float = INF
## Ultimo muro tocado y ultimo muro del que salto, como planos.
var _pared: Plane = Plane()
var _pared_usada: Plane = Plane()

var _normal_trepada: Vector3 = Vector3.ZERO
## Lo que le queda de entrar en la cima; 0 mientras sube.
var _entrando: float = 0.0


func _init(cuerpo: Jugador) -> void:
	_cuerpo = cuerpo


## Al recolocarlo: nada de lo anterior continua.
func reiniciar() -> void:
	postura = Postura.NORMAL
	_corriendo = 0.0
	_recarga_deslizar = 0.0
	_sin_control = 0.0
	_sin_suelo = INF
	_sin_pared = INF
	_pared_usada = Plane()
	_entrando = 0.0
	_tope_aire = Valores.VELOCIDAD_JUGADOR


## Aturdirse corta cualquier movimiento especial. Bajo un techo sigue agachado.
func interrumpir() -> void:
	_corriendo = 0.0
	_sin_control = 0.0
	_entrando = 0.0
	_deslizado = Valores.DURACION_DESLIZAR
	_tope_aire = Valores.VELOCIDAD_JUGADOR
	if postura == Postura.TREPANDO:
		postura = Postura.NORMAL


func carrerilla_lista() -> bool:
	return _corriendo >= Valores.TIEMPO_CARRERILLA


func avanzar(delta: float) -> void:
	var en_suelo: bool = _cuerpo.is_on_floor()
	_contar(delta, en_suelo)
	var pedido: Vector3 = _pedido()
	if postura != Postura.DESLIZANDO and _trepar(pedido, delta):
		return
	var plano := Vector3(_cuerpo.velocity.x, 0.0, _cuerpo.velocity.z)
	_avanzar_carrerilla(plano, pedido, en_suelo, delta)
	if _empieza_a_deslizarse(plano, en_suelo):
		_deslizado = 0.0
		_pulsacion_deslizar = INF
		_hacia = (pedido if pedido.length() > 0.1 else plano).normalized()
		postura = Postura.DESLIZANDO
		usado.emit(&"deslizar")
	if _cuerpo.aturdido:
		plano = plano.move_toward(Vector3.ZERO, _FRENADO_ATURDIDO * delta)
		_levantarse_si_puede(en_suelo, delta)
	elif postura == Postura.DESLIZANDO:
		plano = _deslizarse(plano, pedido, en_suelo, delta)
	elif _sin_control <= 0.0:
		var rapidez: float = _rapidez() if en_suelo else maxf(_rapidez(), 0.0 if _cuerpo.cargando else _tope_aire)
		plano = plano.move_toward(pedido * rapidez,
				(_ACELERACION_SUELO if en_suelo else _ACELERACION_AIRE) * delta)
	_cuerpo.velocity.x = plano.x
	_cuerpo.velocity.z = plano.z
	_cuerpo.velocity.y = maxf(_cuerpo.velocity.y - Valores.GRAVEDAD * delta, -_CAIDA_MAXIMA)
	if not _saltar_si_procede(en_suelo, delta) and not en_suelo:
		_saltar_de_pared(delta)
	if _cuerpo.quieto:
		_cuerpo.move_and_slide()
		return
	_subir_bordillo(pedido, en_suelo)
	var arrastre: Vector3 = _cuerpo.empuje if en_suelo else Vector3.ZERO
	_cuerpo.velocity += arrastre
	_cuerpo.move_and_slide()
	_cuerpo.velocity -= arrastre


func _contar(delta: float, en_suelo: bool) -> void:
	var ordenes: OrdenesJugador = _cuerpo.ordenes
	_sin_suelo = 0.0 if en_suelo else _sin_suelo + delta
	_pulsacion_salto = 0.0 if ordenes.saltar and not _saltar_antes else _pulsacion_salto + delta
	_saltar_antes = ordenes.saltar
	_pulsacion_deslizar = 0.0 if ordenes.deslizar and not _deslizar_antes else _pulsacion_deslizar + delta
	_deslizar_antes = ordenes.deslizar
	_sin_control = maxf(_sin_control - delta, 0.0)
	_sin_pared += delta
	if postura != Postura.DESLIZANDO:
		_recarga_deslizar = maxf(_recarga_deslizar - delta, 0.0)
	if en_suelo:
		_pared_usada = Plane()
		_tope_aire = Valores.VELOCIDAD_JUGADOR
		_sin_control = 0.0


## Direccion pedida en el mundo, de longitud 0 a 1.
func _pedido() -> Vector3:
	if _cuerpo.quieto or _cuerpo.aturdido:
		return Vector3.ZERO
	var orden: Vector2 = _cuerpo.ordenes.movimiento.limit_length(1.0)
	return Vector3(orden.x, 0.0, -orden.y).rotated(Vector3.UP, _cuerpo.ordenes.giro)


func _rapidez() -> float:
	return Valores.VELOCIDAD_JUGADOR * (Valores.FACTOR_CARGANDO if _cuerpo.cargando else 1.0)


# --- Salto ---

## Mantener pulsado salta en cada aterrizaje.
func _saltar_si_procede(en_suelo: bool, delta: float) -> bool:
	var quiere: bool = _pulsacion_salto <= _MARGEN_PULSACION or (_cuerpo.ordenes.saltar and en_suelo)
	var puede: bool = en_suelo or (not _cuerpo.cargando and _sin_suelo <= _MARGEN_BORDE)
	if _cuerpo.quieto or _cuerpo.aturdido or not quiere or not puede:
		return false
	if postura == Postura.DESLIZANDO:
		if not _cabe_de_pie():
			return false
		_terminar_deslizamiento()
	_impulsar(Valores.IMPULSO_SALTO_CARGANDO if _cuerpo.cargando else Valores.IMPULSO_SALTO, delta)
	var plano := Vector3(_cuerpo.velocity.x, 0.0, _cuerpo.velocity.z).limit_length(_rapidez())
	if carrerilla_lista() and not _cuerpo.cargando:
		_tope_aire = Valores.VELOCIDAD_JUGADOR * Valores.FACTOR_SALTO_CARRERILLA
		plano = plano.normalized() * _tope_aire
		_corriendo = 0.0
		usado.emit(&"carrerilla")
	_cuerpo.velocity.x = plano.x
	_cuerpo.velocity.z = plano.z
	return true


func _impulsar(impulso: float, delta: float) -> void:
	# Medio paso de gravedad: la altura es la de la formula con cualquier paso de fisica.
	_cuerpo.velocity.y = impulso - Valores.GRAVEDAD * delta * 0.5
	_sin_suelo = INF
	_pulsacion_salto = INF


func _avanzar_carrerilla(plano: Vector3, pedido: Vector3, en_suelo: bool, delta: float) -> void:
	if _cuerpo.cargando or _cuerpo.aturdido or pedido.length() < 0.5:
		_corriendo = 0.0
		return
	# En el aire ni gana ni pierde.
	if not en_suelo:
		return
	if plano.length() < Valores.VELOCIDAD_JUGADOR * _RAPIDEZ_CARRERILLA:
		_corriendo = 0.0
		return
	var actual: Vector3 = plano.normalized()
	var desvio: float = _rumbo.signed_angle_to(actual, Vector3.UP) if _corriendo > 0.0 else 0.0
	if absf(desvio) > _GIRO_CARRERILLA:
		_corriendo = 0.0
	if _corriendo <= 0.0:
		_rumbo = actual
	else:
		_rumbo = _rumbo.rotated(Vector3.UP, clampf(desvio, -_SEGUIR_RUMBO * delta, _SEGUIR_RUMBO * delta))
	_corriendo += delta


# --- Deslizarse ---

func _empieza_a_deslizarse(plano: Vector3, en_suelo: bool) -> bool:
	return (postura == Postura.NORMAL and en_suelo and _recarga_deslizar <= 0.0
			and _cuerpo.ordenes.deslizar and _pulsacion_deslizar <= _MARGEN_PULSACION_DESLIZAR
			and plano.length() >= _RAPIDEZ_MINIMA_DESLIZAR
			and not (_cuerpo.cargando or _cuerpo.aturdido or _cuerpo.quieto))


func _deslizarse(plano: Vector3, pedido: Vector3, en_suelo: bool, delta: float) -> Vector3:
	if _levantarse_si_puede(en_suelo, delta):
		return plano.limit_length(_rapidez())
	if _deslizado >= Valores.DURACION_DESLIZAR:
		return plano.move_toward(pedido * _rapidez() * _FACTOR_AGACHADO, _ACELERACION_SUELO * delta)
	if pedido.length() > 0.1:
		var desvio: float = _hacia.signed_angle_to(pedido, Vector3.UP)
		_hacia = _hacia.rotated(Vector3.UP, clampf(desvio, -_VIRAJE_DESLIZANDO * delta, _VIRAJE_DESLIZANDO * delta))
	return _hacia * Valores.VELOCIDAD_DESLIZAR


func _levantarse_si_puede(en_suelo: bool, delta: float) -> bool:
	if postura != Postura.DESLIZANDO:
		return false
	_deslizado += delta
	# Frenado en seco por un muro: el impulso se acaba.
	if _deslizado > 0.1 and _cuerpo.get_real_velocity().length() < 1.5:
		_deslizado = Valores.DURACION_DESLIZAR
	var seguir: bool = (_deslizado < Valores.DURACION_DESLIZAR and _cuerpo.ordenes.deslizar
			and en_suelo and not _cuerpo.cargando and not _cuerpo.aturdido)
	if not seguir:
		_deslizado = Valores.DURACION_DESLIZAR
	if seguir or not _cabe_de_pie():
		return false
	_terminar_deslizamiento()
	return true


func _terminar_deslizamiento() -> void:
	postura = Postura.NORMAL
	_recarga_deslizar = Valores.RECARGA_DESLIZAR
	_cuerpo.ajustar_forma()


func _cabe_de_pie() -> bool:
	return _libre(_cuerpo.global_position)


## Si una capsula de pie, algo mas fina para no contar el roce, cabe ahi.
func _libre(pies: Vector3) -> bool:
	var forma := CapsuleShape3D.new()
	forma.radius = Valores.RADIO_JUGADOR - 0.05
	forma.height = Valores.ALTURA_JUGADOR - 0.1
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = forma
	consulta.collision_mask = Valores.CAPA_MUNDO
	consulta.transform.origin = pies + Vector3.UP * (Valores.ALTURA_JUGADOR * 0.5 + 0.03)
	return _espacio().intersect_shape(consulta, 1).is_empty()


# --- Trepar ---

## Devuelve true si se ha encargado del movimiento de este paso.
func _trepar(pedido: Vector3, delta: float) -> bool:
	if _entrando > 0.0:
		_entrar_en_la_cima(delta)
		return true
	if pedido.length() < 0.3 or _sin_control > 0.0:
		return _soltar_pared()
	var choque: Dictionary = {}
	# A media altura para agarrarse; a los pies, para terminar de subir.
	for altura: float in [1.0, 0.6, 0.05] if postura == Postura.TREPANDO else [1.0]:
		choque = _rayo(altura, pedido.normalized(), Valores.CAPA_TREPABLE)
		if not choque.is_empty():
			break
	if choque.is_empty():
		if postura == Postura.TREPANDO:
			_entrando = _DURACION_ENTRADA
			_entrar_en_la_cima(delta)
			return true
		return false
	var normal: Vector3 = choque["normal"]
	normal.y = 0.0
	normal = normal.normalized()
	if absf(choque["normal"].y) > 0.3 or pedido.normalized().dot(-normal) < _HACIA_PARED:
		return _soltar_pared()
	if postura != Postura.TREPANDO:
		postura = Postura.TREPANDO
		usado.emit(&"trepar")
	_corriendo = 0.0
	_pared_usada = Plane()
	_normal_trepada = normal
	var lateral: Vector3 = pedido - normal * pedido.dot(normal)
	var rapidez: float = Valores.VELOCIDAD_TREPAR_CARGANDO if _cuerpo.cargando else Valores.VELOCIDAD_TREPAR
	_cuerpo.velocity = lateral * _LATERAL_TREPANDO - normal * 2.0 + Vector3.UP * rapidez
	_cuerpo.move_and_slide()
	return true


func _soltar_pared() -> bool:
	if postura == Postura.TREPANDO:
		postura = Postura.NORMAL
	return false


## Los pies ya superan el borde: avanza sobre el sin caer.
func _entrar_en_la_cima(delta: float) -> void:
	_entrando -= delta
	var rapidez: float = _ENTRADA_BORDE * (0.6 if _cuerpo.cargando else 1.0)
	_cuerpo.velocity = -_normal_trepada * rapidez + Vector3.DOWN * 0.5
	_cuerpo.move_and_slide()
	if _cuerpo.is_on_floor() or _entrando <= 0.0:
		_entrando = 0.0
		postura = Postura.NORMAL


# --- Salto de pared ---

func _saltar_de_pared(delta: float) -> void:
	if _cuerpo.cargando or _cuerpo.aturdido or _cuerpo.quieto or postura != Postura.NORMAL:
		return
	var tocada: Plane = _pared_cercana()
	if tocada.normal != Vector3.ZERO:
		_pared = tocada
		_sin_pared = 0.0
	if _sin_pared > Valores.MARGEN_SALTO_PARED or _pulsacion_salto > _MARGEN_PULSACION:
		return
	if _es_el_mismo(_pared, _pared_usada):
		return
	_pared_usada = _pared
	_sin_pared = INF
	_impulsar(Valores.IMPULSO_SALTO_PARED, delta)
	var plano := Vector3(_cuerpo.velocity.x, 0.0, _cuerpo.velocity.z)
	plano = plano.slide(_pared.normal).limit_length(Valores.VELOCIDAD_JUGADOR * 0.7)
	plano += _pared.normal * Valores.SEPARACION_SALTO_PARED
	_cuerpo.velocity.x = plano.x
	_cuerpo.velocity.z = plano.z
	_tope_aire = Valores.VELOCIDAD_JUGADOR
	_sin_control = _SIN_CONTROL
	usado.emit(&"pared")


## Dos tramos de la misma superficie cuentan como un solo muro, aunque sean piezas distintas.
func _es_el_mismo(uno: Plane, otro: Plane) -> bool:
	return (otro.normal != Vector3.ZERO and uno.normal.dot(otro.normal) > 0.9
			and absf(uno.d - otro.d) < 0.3)


## El muro no trepable mas cercano que toca, o un plano sin normal. Si toca varios,
## prefiere uno del que aun pueda saltar.
func _pared_cercana() -> Plane:
	var mejor := Plane()
	var menor: float = INF
	for i: int in _RAYOS_PARED:
		var lado: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / _RAYOS_PARED)
		var choque: Dictionary = _rayo(0.7, lado, Valores.CAPA_MUNDO)
		if choque.is_empty() or absf(choque["normal"].y) > 0.2:
			continue
		if (choque["collider"] as CollisionObject3D).collision_layer & Valores.CAPA_TREPABLE:
			continue
		var normal := Vector3(choque["normal"].x, 0.0, choque["normal"].z).normalized()
		var plano := Plane(normal, choque["position"])
		var distancia: float = absf(plano.distance_to(_cuerpo.global_position))
		if _es_el_mismo(plano, _pared_usada):
			distancia += 10.0
		if distancia < menor:
			menor = distancia
			mejor = plano
	return mejor


# --- Bordes ---

## En el aire, un borde un poco mas alto que los pies no lo frena: lo sube.
func _subir_bordillo(pedido: Vector3, en_suelo: bool) -> void:
	if en_suelo or _cuerpo.cargando or pedido.length() < 0.3 or _cuerpo.velocity.y > 1.0 \
			or _sin_control > 0.0 or postura != Postura.NORMAL:
		return
	var hacia: Vector3 = pedido.normalized()
	if _rayo(0.05, hacia, Valores.CAPA_MUNDO).is_empty() and _rayo(_BORDILLO * 0.6, hacia, Valores.CAPA_MUNDO).is_empty():
		return
	var delante: Vector3 = _cuerpo.global_position + hacia * (Valores.RADIO_JUGADOR + 0.2)
	var consulta := PhysicsRayQueryParameters3D.create(
			delante + Vector3.UP * _BORDILLO, delante, Valores.CAPA_MUNDO)
	var suelo: Dictionary = _espacio().intersect_ray(consulta)
	if suelo.is_empty() or suelo["normal"].y < 0.7:
		return
	var subida: float = suelo["position"].y + 0.02 - _cuerpo.global_position.y
	var arriba: Vector3 = _cuerpo.global_position + Vector3.UP * subida
	if subida <= 0.0 or not _libre(arriba) or not _libre(arriba + hacia * 0.3):
		return
	_cuerpo.global_position = arriba
	_cuerpo.velocity.y = maxf(_cuerpo.velocity.y, 0.0)


func _rayo(altura: float, hacia: Vector3, capa: int) -> Dictionary:
	var desde: Vector3 = _cuerpo.global_position + Vector3.UP * altura
	return _espacio().intersect_ray(PhysicsRayQueryParameters3D.create(
			desde, desde + hacia * (Valores.RADIO_JUGADOR + _TOQUE), capa))


func _espacio() -> PhysicsDirectSpaceState3D:
	return _cuerpo.get_world_3d().direct_space_state
