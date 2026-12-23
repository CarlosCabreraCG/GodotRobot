extends "res://partida/figura.gd"
## Aspecto del jugador: color, simbolo y animacion del ladron. No influye en las reglas.

## Por puesto: rojo, azul, verde y amarillo. El simbolo del saco va en el mismo orden.
const COLORES: Array[Color] = [
	Color(0.9, 0.22, 0.18), Color(0.15, 0.4, 0.95), Color(0.15, 0.7, 0.25), Color(0.95, 0.72, 0.1)]
const _DURACION_GOLPE: float = 0.35
const _BRAZOS: Array[StringName] = [&"BrazoIzquierdo", &"BrazoDerecho"]
## Hombro derecho respecto a los ojos al golpear en primera persona.
const _HOMBRO_EN_VISTA: Vector3 = Vector3(0.22, -0.36, 0.12)
## Hombros al trepar en primera persona; las manos quedan justo delante de la pared.
const _HOMBROS_TREPANDO: Vector3 = Vector3(0.25, -0.47, 0.12)
const _SUBIDA_EN_PRIMERA: Vector3 = Vector3(0.0, 0.2, 0.0)

const _TINTE_ESCANER: Color = Color(1.0, 0.35, 0.75)

## Cuanto se ve la patada del salto de pared.
const _DURACION_PATADA: float = 0.4

var _golpe_restante: float = 0.0
## Segundos corriendo a tope: con carrerilla se inclina mas.
var _corrido: float = 0.0
var _patada: float = 0.0
## La menor velocidad vertical desde que dejo el suelo: si vuelve a subir, ha saltado de un muro.
var _caida_menor: float = INF
var _en_primera: bool = false
var _brazos_a_la_vista: bool = false


func pintar(indice: int) -> void:
	var puesto: int = indice % COLORES.size()
	_material_propio("Equipo").albedo_color = COLORES[puesto]
	for i: int in COLORES.size():
		var simbolo := _modelo.find_child("Simbolo%d" % (i + 1), true, false) as Node3D
		if simbolo != null:
			simbolo.visible = i == puesto


## Se crea al usarlo: casi nunca hay nadie resaltado.
func resaltar(duracion: float) -> void:
	_resaltar(duracion, _TINTE_ESCANER, 2.6, true)


func golpear() -> void:
	_golpe_restante = _DURACION_GOLPE


## Movimiento del tronco respecto a los pies, para que el robot en brazos lo acompane.
func soporte() -> Transform3D:
	return _modelo.transform * _transformar_tronco()


func animar(jugador: Jugador, delta: float) -> void:
	var giro: float = jugador.ordenes.giro
	_medir(giro, delta)
	_golpe_restante = maxf(_golpe_restante - delta, 0.0)
	rotation.y = giro
	_limpiar_metas()
	var mirada: float = clampf(jugador.ordenes.inclinacion, -0.7, 0.7)
	var correr: float = clampf(_marcha.length() / Valores.VELOCIDAD_JUGADOR, 0.0, 1.0)
	_medir_impulsos(jugador, correr, delta)
	if jugador.aturdido:
		_aturdirse()
	elif jugador.postura == Tipos.Postura.DESLIZANDO:
		_deslizarse()
	elif jugador.postura == Tipos.Postura.TREPANDO:
		_trepar()
	elif _patada > 0.0:
		_saltar_de_pared()
	elif _en_aire:
		_volar(jugador.cargando)
	else:
		_andar(correr, jugador.cargando)
	if jugador.cargando and jugador.postura != Tipos.Postura.TREPANDO:
		# Los brazos rodean al robot y no se mueven respecto al tronco.
		# Uno bajo la nuca y otro bajo las rodillas.
		_meta[_BRAZOS[0]] = Vector3(0.4, -0.15, -0.1)
		_meta[_BRAZOS[1]] = Vector3(0.8, 0.0, 0.0)
		mirada = maxf(mirada, -0.25)
		if _en_primera:
			# Algo mas arriba, para que el robot asome por debajo sin tapar la vista.
			_meta_lugar = _SUBIDA_EN_PRIMERA
	elif _golpe_restante > 0.0 and not jugador.aturdido:
		_dar_golpe()
	if not jugador.aturdido:
		_meta[&"Cabeza"] = Vector3(mirada - _meta_tronco.x, -_meta_tronco.y, -_meta_tronco.z * 0.6)
	_aplicar(delta, not _en_aire and jugador.postura == Tipos.Postura.NORMAL)
	_mostrar_en_primera(jugador)


## Carrerilla y salto de pared se deducen de como se mueve, igual en todas las instancias.
func _medir_impulsos(jugador: Jugador, correr: float, delta: float) -> void:
	_patada = maxf(_patada - delta, 0.0)
	if jugador.postura != Tipos.Postura.NORMAL or jugador.aturdido or jugador.cargando:
		_corrido = 0.0
		_caida_menor = INF
		_patada = 0.0
	elif _en_aire:
		if _velocidad.y > 3.0 and _velocidad.y > _caida_menor + 2.5:
			_patada = _DURACION_PATADA
			_caida_menor = INF
			_botar(2.0)
		_caida_menor = minf(_caida_menor, _velocidad.y)
	else:
		_caida_menor = INF
		_corrido = _corrido + delta if correr > 0.85 else 0.0


## Tumbado hacia atras, con una pierna por delante y centrado sobre su capsula.
func _deslizarse() -> void:
	var roce: float = sin(_tiempo * 30.0) * 0.03
	_meta_giro = Vector3(1.3, 0.0, 0.0)
	_meta_lugar = Vector3(0.0, 0.17 + roce * 0.3, -0.62)
	_meta_tronco = Vector3(-0.2, 0.25, roce)
	_meta[_piernas[0]] = Vector3(0.35 + roce, 0.0, -0.12)
	_meta[_piernas[1]] = Vector3(-0.1, 0.0, 0.3)
	_meta[_BRAZOS[0]] = Vector3(-0.5, 0.0, -0.9)
	_meta[_BRAZOS[1]] = Vector3(0.6 + roce * 3.0, 0.0, 0.9)


## Mano sobre mano, al ritmo de lo que sube.
func _trepar() -> void:
	var mano: float = sin(_tiempo * 13.0)
	_meta_tronco = Vector3(-0.1, mano * 0.12, mano * 0.1)
	_meta[_BRAZOS[0]] = Vector3(2.45 + mano * 0.5, 0.0, -0.18)
	_meta[_BRAZOS[1]] = Vector3(2.45 - mano * 0.5, 0.0, 0.18)
	_meta[_piernas[0]] = Vector3(0.5 - mano * 0.5, 0.0, -0.2)
	_meta[_piernas[1]] = Vector3(0.5 + mano * 0.5, 0.0, 0.2)


## Una pierna empuja el muro que deja atras y el cuerpo se lanza al otro lado.
func _saltar_de_pared() -> void:
	var hacia: Vector2 = _marcha.limit_length(1.0)
	_meta_giro = Vector3(-0.45 * hacia.y, 0.0, -0.45 * hacia.x)
	_meta[_piernas[0]] = Vector3(1.5, 0.0, -0.25)
	_meta[_piernas[1]] = Vector3(-0.9, 0.0, 0.3)
	_meta[_BRAZOS[0]] = Vector3(2.6, 0.0, -0.7)
	_meta[_BRAZOS[1]] = Vector3(-0.8, 0.0, 0.8)


func _andar(correr: float, cargando: bool) -> void:
	# Respira siempre; se nota sobre todo quieto.
	var aliento: float = sin(_tiempo * 2.4) * (1.0 - correr)
	_meta_tronco = Vector3(aliento * 0.02, 0.0, 0.0)
	for i: int in 2:
		var lado: float = -1.0 if i == 0 else 1.0
		_meta[_BRAZOS[i]] = Vector3(aliento * 0.05, 0.0, lado * (0.06 + aliento * 0.03))
	if correr < 0.04:
		return
	var delante: float = clampf(_marcha.y / Valores.VELOCIDAD_JUGADOR, -1.0, 1.0)
	var lateral: float = clampf(_marcha.x / Valores.VELOCIDAD_JUGADOR, -1.0, 1.0)
	var vaiven: float = sin(_fase)
	if cargando:
		# Pasos cortos, echado hacia atras y balanceando el peso.
		_dar_zancada(0.5)
		_meta_tronco = Vector3(0.1, 0.0, vaiven * 0.09)
		return
	_dar_zancada(0.85)
	# El cuerpo se vuelca hacia donde corre y los hombros acompanan a los brazos.
	var empuje: float = -0.42 if _corrido >= Valores.TIEMPO_CARRERILLA else -0.24
	_meta_tronco = Vector3(empuje * delante, vaiven * 0.16 * delante, -0.14 * lateral + cos(_fase) * 0.04)
	var brazada: float = vaiven * 1.0 * correr * (signf(delante) if absf(delante) > 0.2 else 0.5)
	_meta[_BRAZOS[0]] = Vector3(-brazada + 0.15 * correr, 0.0, -0.16)
	_meta[_BRAZOS[1]] = Vector3(brazada + 0.15 * correr, 0.0, 0.16)


func _volar(cargando: bool) -> void:
	var sube: float = clampf(_velocidad.y / 5.0, -1.0, 1.0)
	if not cargando and _marcha.length() > Valores.VELOCIDAD_JUGADOR * 1.12:
		# Carrerilla: zancada abierta en el aire y brazos en cruz.
		var hacia: float = signf(_marcha.y) if absf(_marcha.y) > 1.0 else 1.0
		_meta_tronco = Vector3(-0.4 * hacia, 0.0, 0.0)
		_meta[_piernas[0]] = Vector3(1.35, 0.0, -0.1)
		_meta[_piernas[1]] = Vector3(-1.2, 0.0, 0.1)
		_meta[_BRAZOS[0]] = Vector3(-0.9, 0.0, -0.9)
		_meta[_BRAZOS[1]] = Vector3(2.0, 0.0, 0.6)
		return
	if sube > 0.0:
		# Impulso: una rodilla arriba y los brazos lanzados.
		_meta[_piernas[0]] = Vector3(0.75, 0.0, -0.05)
		_meta[_piernas[1]] = Vector3(-0.55, 0.0, 0.05)
		_meta[_BRAZOS[0]] = Vector3(-0.7, 0.0, -0.45)
		_meta[_BRAZOS[1]] = Vector3(2.2, 0.0, 0.3)
		_meta_tronco = Vector3(-0.1, 0.0, 0.0)
	else:
		# Caida: piernas abiertas y brazos en molinete.
		var molinete: float = _tiempo * 17.0
		_meta[_piernas[0]] = Vector3(0.45 + sin(molinete) * 0.2, 0.0, -0.22)
		_meta[_piernas[1]] = Vector3(-0.3 - sin(molinete) * 0.2, 0.0, 0.22)
		_meta[_BRAZOS[0]] = Vector3(2.1 + sin(molinete) * 0.5, 0.0, -0.7)
		_meta[_BRAZOS[1]] = Vector3(2.1 + cos(molinete) * 0.5, 0.0, 0.7)
		_meta_tronco = Vector3(0.12, 0.0, 0.0)
	if cargando:
		_meta_tronco = Vector3(0.06, 0.0, 0.0)


func _aturdirse() -> void:
	# Se dobla hacia atras y todo se tambalea.
	var temblor: float = _tiempo * 22.0
	_meta_tronco = Vector3(0.3 + cos(temblor) * 0.1, 0.0, sin(temblor) * 0.24)
	_meta[&"Cabeza"] = Vector3(0.15 + cos(temblor) * 0.25, 0.0, -sin(temblor) * 0.35)
	_meta[_BRAZOS[0]] = Vector3(2.5 + sin(temblor) * 0.3, 0.0, -0.75)
	_meta[_BRAZOS[1]] = Vector3(2.5 - sin(temblor) * 0.3, 0.0, 0.75)
	_meta[_piernas[0]] = Vector3(0.35, 0.0, -0.2)
	_meta[_piernas[1]] = Vector3(-0.25, 0.0, 0.2)


## 0 al empezar y al terminar; sale deprisa para que responda al instante.
func _extension_golpe() -> float:
	var avance: float = 1.0 - _golpe_restante / _DURACION_GOLPE
	return smoothstep(0.0, 0.18, avance) * (1.0 - smoothstep(0.5, 1.0, avance))


func _dar_golpe() -> void:
	var fuerza: float = _extension_golpe()
	_meta_tronco += Vector3(-0.14, 0.55, 0.0) * fuerza
	_meta[_BRAZOS[1]] = _meta[_BRAZOS[1]].lerp(Vector3(PI * 0.55, 0.0, 0.0), fuerza)
	_meta[_BRAZOS[0]] = _meta[_BRAZOS[0]].lerp(Vector3(-0.7, 0.0, -0.3), fuerza)


## En primera persona solo se ven los brazos que hacen algo. El resto conserva la sombra.
func _mostrar_en_primera(jugador: Jugador) -> void:
	var primera: bool = jugador.es_local and jugador.primera_persona
	var golpea: bool = _golpe_restante > 0.0 and not jugador.cargando and not jugador.aturdido
	var trepa: bool = jugador.postura == Tipos.Postura.TREPANDO and not jugador.aturdido
	golpea = golpea and not trepa
	var brazos: bool = primera and (jugador.cargando or golpea or trepa)
	if primera != _en_primera or brazos != _brazos_a_la_vista:
		_en_primera = primera
		_brazos_a_la_vista = brazos
		for nodo: Node in _modelo.find_children("*", "GeometryInstance3D", true, false):
			var visto: bool = not primera or (brazos and _BRAZOS.has(StringName(nodo.name)))
			(nodo as GeometryInstance3D).cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					if visto else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	if primera and trepa:
		var mano: float = sin(_tiempo * 13.0)
		var vista := Transform3D(Basis.IDENTITY, Vector3.UP * Jugador.ALTURA_OJOS)
		for i: int in 2:
			var lado: float = -1.0 if i == 0 else 1.0
			var hombro: Vector3 = _HOMBROS_TREPANDO * Vector3(lado, 1.0, 1.0) + Vector3.UP * mano * lado * 0.1
			_piezas[_BRAZOS[i]].transform = (_modelo.transform.affine_inverse() * vista
					* Transform3D(Basis.from_euler(Vector3(2.45, 0.0, -lado * 0.12)), hombro))
	if primera and golpea:
		# El puno sale desde la vista, tambien al mirar arriba o abajo.
		var fuerza: float = _extension_golpe()
		var ojos := Transform3D(Basis.from_euler(Vector3(jugador.ordenes.inclinacion, 0.0, 0.0)),
				Vector3.UP * Jugador.ALTURA_OJOS)
		var hombro: Vector3 = _HOMBRO_EN_VISTA + Vector3(-0.08, 0.05, -0.32) * fuerza
		_piezas[_BRAZOS[1]].transform = _modelo.transform.affine_inverse() * ojos \
				* Transform3D(Basis.from_euler(Vector3(PI * 0.5 + 0.25, 0.1, 0.0)), hombro)
