extends "res://partida/figura.gd"
## Aspecto del jugador: color, simbolo y animacion del ladron. No influye en las reglas.

## Por puesto: rojo, azul, verde y amarillo. El simbolo del saco va en el mismo orden.
const COLORES: Array[Color] = [
	Color(0.9, 0.22, 0.18), Color(0.15, 0.4, 0.95), Color(0.15, 0.7, 0.25), Color(0.95, 0.72, 0.1)]
const _DURACION_GOLPE: float = 0.35
const _BRAZOS: Array[StringName] = [&"BrazoIzquierdo", &"BrazoDerecho"]
## Hombro derecho respecto a los ojos al golpear en primera persona.
const _HOMBRO_EN_VISTA: Vector3 = Vector3(0.22, -0.36, 0.12)
const _SUBIDA_EN_PRIMERA: Vector3 = Vector3(0.0, 0.2, 0.0)

var _golpe_restante: float = 0.0
var _en_primera: bool = false
var _brazos_a_la_vista: bool = false


func pintar(indice: int) -> void:
	var puesto: int = indice % COLORES.size()
	_material_propio("Equipo").albedo_color = COLORES[puesto]
	for i: int in COLORES.size():
		var simbolo := _modelo.find_child("Simbolo%d" % (i + 1), true, false) as Node3D
		if simbolo != null:
			simbolo.visible = i == puesto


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
	if jugador.aturdido:
		_aturdirse()
	elif _en_aire:
		_volar(jugador.cargando)
	else:
		_andar(correr, jugador.cargando)
	if jugador.cargando:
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
	_aplicar(delta, not _en_aire)
	_mostrar_en_primera(jugador)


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
	_meta_tronco = Vector3(-0.24 * delante, vaiven * 0.16 * delante, -0.14 * lateral + cos(_fase) * 0.04)
	var brazada: float = vaiven * 1.0 * correr * (signf(delante) if absf(delante) > 0.2 else 0.5)
	_meta[_BRAZOS[0]] = Vector3(-brazada + 0.15 * correr, 0.0, -0.16)
	_meta[_BRAZOS[1]] = Vector3(brazada + 0.15 * correr, 0.0, 0.16)


func _volar(cargando: bool) -> void:
	var sube: float = clampf(_velocidad.y / 5.0, -1.0, 1.0)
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
	var brazos: bool = primera and (jugador.cargando or golpea)
	if primera != _en_primera or brazos != _brazos_a_la_vista:
		_en_primera = primera
		_brazos_a_la_vista = brazos
		for nodo: Node in _modelo.find_children("*", "GeometryInstance3D", true, false):
			var visto: bool = not primera or (brazos and _BRAZOS.has(StringName(nodo.name)))
			(nodo as GeometryInstance3D).cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					if visto else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	if primera and golpea:
		# El puno sale desde la vista, tambien al mirar arriba o abajo.
		var fuerza: float = _extension_golpe()
		var ojos := Transform3D(Basis.from_euler(Vector3(jugador.ordenes.inclinacion, 0.0, 0.0)),
				Vector3.UP * Jugador.ALTURA_OJOS)
		var hombro: Vector3 = _HOMBRO_EN_VISTA + Vector3(-0.08, 0.05, -0.32) * fuerza
		_piezas[_BRAZOS[1]].transform = _modelo.transform.affine_inverse() * ojos \
				* Transform3D(Basis.from_euler(Vector3(PI * 0.5 + 0.25, 0.1, 0.0)), hombro)
