extends Control
## Senala las salidas activas sobre el mundo: chapa del dueno, distancia y, si quedan
## fuera de la vista, una flecha en el borde. Destacan las que importan ahora:
## las mias, las de quien lleva el robot o, en la emergencia, todas.

const P := preload("res://interfaz/paleta.gd")
const Dibujo := preload("res://interfaz/dibujo.gd")
const Jugadores := preload("res://interfaz/jugadores.gd")

enum Peso { DISCRETA, OBJETIVO, PROPIA }

const RADIOS: Dictionary[Peso, float] = {Peso.DISCRETA: 13.0, Peso.OBJETIVO: 20.0, Peso.PROPIA: 24.0}
const ALTURA_MARCA: float = 2.4
## Las marcas no salen de esta elipse.
const ZONA: Vector2 = Vector2(0.4, 0.34)
const SEPARACION: float = 74.0
## Hueco para la etiqueta que acompana a las marcas importantes.
const ALTO_ETIQUETA: float = 32.0
const MEDIO_ANCHO_ETIQUETA: float = 70.0
const MEDIO_ANCHO_DISTANCIA: float = 30.0

## Paneles que las marcas esquivan. Los pone el HUD.
var obstaculos: Array[Rect2] = []

var _salidas: Array[Dictionary] = []
var _poseedor_id: int = Tipos.NADIE
## Numero de la salida que se esta abriendo; 0 si ninguna.
var _abriendo: int = 0


func _ready() -> void:
	Eventos.salidas_cambio.connect(func(salidas: Array[Dictionary]) -> void: _salidas = salidas)
	Eventos.robot_cambio.connect(
			func(_estado: Tipos.EstadoRobot, poseedor_id: int) -> void: _poseedor_id = poseedor_id)
	Eventos.escape_iniciado.connect(
			func(_id: int, numero: int, _duracion: float) -> void: _abriendo = numero)
	Eventos.escape_cancelado.connect(func() -> void: _abriendo = 0)
	Eventos.fase_cambio.connect(func(_fase: Tipos.FaseRonda, _ronda: int) -> void: _abriendo = 0)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var camara: Camera3D = get_viewport().get_camera_3d()
	if camara == null:
		return
	var marcas: Array[Dictionary] = []
	for salida: Dictionary in _salidas:
		marcas.append(situar(camara.global_transform, camara.fov, salida))
	# Primero las discretas, para que las importantes queden encima.
	marcas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["peso"] < b["peso"] if a["peso"] != b["peso"] else a["distancia"] > b["distancia"])
	_separar(marcas)
	for marca: Dictionary in marcas:
		marca["centro"] = esquivar(marca["centro"], marca["peso"], _etiqueta_encima(marca))
	for marca: Dictionary in marcas:
		_dibujar(marca)


func peso(salida: Dictionary) -> Peso:
	if salida["para_todos"]:
		return Peso.OBJETIVO
	if salida["dueno_id"] == Red.id_local():
		return Peso.PROPIA
	if salida["dueno_id"] == _poseedor_id or salida["numero"] == _abriendo:
		return Peso.OBJETIVO
	return Peso.DISCRETA


## Lugar en pantalla de una salida. "fuera" indica que hay que girarse o que esta en el borde,
## y "rumbo" hacia donde.
func situar(camara: Transform3D, fov: float, salida: Dictionary) -> Dictionary:
	var destino: Vector3 = salida["posicion"] + Vector3.UP * ALTURA_MARCA
	var local: Vector3 = camara.affine_inverse() * destino
	var centro: Vector2 = size * 0.5
	var radios: Vector2 = size * ZONA
	var desvio: Vector2
	var fuera: bool = local.z > -0.1
	if fuera:
		# Detras: baja hacia el borde inferior cuanto mas a la espalda queda.
		desvio = Vector2(local.x, absf(local.z) - local.y).normalized() * size.length()
	else:
		var escala: float = centro.y / tan(deg_to_rad(fov) * 0.5) / -local.z
		desvio = Vector2(local.x, -local.y) * escala
	var exceso: float = (desvio / radios).length()
	if exceso > 1.0:
		fuera = true
		desvio /= exceso
	return {"salida": salida, "peso": peso(salida), "centro": centro + desvio, "fuera": fuera,
			"rumbo": desvio.normalized(), "distancia": camara.origin.distance_to(salida["posicion"])}


## Aparta en vertical las marcas importantes que se pisan.
func _separar(marcas: Array[Dictionary]) -> void:
	var puestas: Array[Vector2] = []
	for i: int in range(marcas.size() - 1, -1, -1):
		var marca: Dictionary = marcas[i]
		if marca["peso"] == Peso.DISCRETA:
			continue
		var sentido: float = -1.0 if marca["centro"].y > size.y * 0.5 else 1.0
		for otra: Vector2 in puestas:
			if absf(otra.x - marca["centro"].x) < SEPARACION and absf(otra.y - marca["centro"].y) < SEPARACION:
				marca["centro"].y = otra.y + SEPARACION * sentido
		puestas.append(marca["centro"])


## Saca la marca de debajo de los paneles por el lado mas corto que da al centro.
## Los de arriba, centrados, solo la bajan: asi sigue alineada con su salida.
func esquivar(centro: Vector2, peso_marca: Peso, etiqueta_encima: bool) -> Vector2:
	var radio: float = RADIOS[peso_marca] + 12.0
	var con_etiqueta: float = radio
	var medio_ancho: float = radio
	if peso_marca != Peso.DISCRETA:
		con_etiqueta += ALTO_ETIQUETA
		medio_ancho = MEDIO_ANCHO_ETIQUETA if peso_marca == Peso.PROPIA else MEDIO_ANCHO_DISTANCIA
	for panel: Rect2 in obstaculos:
		var zona: Rect2 = panel.grow_individual(medio_ancho, radio if etiqueta_encima else con_etiqueta,
				medio_ancho, con_etiqueta if etiqueta_encima else radio)
		if not zona.has_point(centro):
			continue
		var lugar: Vector2 = panel.get_center() - size * 0.5
		var salida_y: float = zona.end.y if lugar.y < 0.0 else zona.position.y
		var salida_x: float = zona.end.x if lugar.x < 0.0 else zona.position.x
		var es_central: bool = absf(lugar.x) < size.x * 0.15
		if es_central or absf(salida_y - centro.y) <= absf(salida_x - centro.x):
			centro.y = salida_y
		else:
			centro.x = salida_x
	return centro


## La etiqueta va al lado contrario de la flecha.
func _etiqueta_encima(marca: Dictionary) -> bool:
	return marca["fuera"] and marca["rumbo"].y > 0.3


func _dibujar(marca: Dictionary) -> void:
	var lienzo: RID = get_canvas_item()
	var salida: Dictionary = marca["salida"]
	var peso_marca: Peso = marca["peso"]
	var centro: Vector2 = marca["centro"]
	var radio: float = RADIOS[peso_marca]
	var es_la_que_se_abre: bool = salida["numero"] == _abriendo
	var mia_y_lo_llevo: bool = peso_marca == Peso.PROPIA and _poseedor_id == Red.id_local()
	if es_la_que_se_abre or mia_y_lo_llevo:
		radio += 4.0
		Dibujo.circulo(lienzo, centro, radio + 7.0, P.TINTA)
		Dibujo.circulo(lienzo, centro, radio + 5.0, P.NARANJA)
	if marca["fuera"]:
		_dibujar_flecha(lienzo, centro, marca["rumbo"], radio, peso_marca)
	if salida["para_todos"]:
		_dibujar_puerta(lienzo, centro, radio)
	else:
		Dibujo.ficha(lienzo, Jugadores.indice(salida["dueno_id"]), centro, radio)
	if peso_marca == Peso.DISCRETA:
		return
	var texto: String = tr("%d m") % roundi(marca["distancia"])
	if peso_marca == Peso.PROPIA:
		texto = tr("Tu salida %d · %s") % [salida["numero"], texto]
	_dibujar_texto(lienzo, centro + Vector2(0, (radio + 18.0) * (-1.0 if _etiqueta_encima(marca) else 1.0)), texto, peso_marca == Peso.PROPIA)


func _dibujar_flecha(lienzo: RID, centro: Vector2, rumbo: Vector2, radio: float, peso_marca: Peso) -> void:
	var largo: float = 9.0 if peso_marca == Peso.DISCRETA else 16.0
	for capa: Array in [[P.TINTA, 4.0], [P.CREMA_CLARA if peso_marca == Peso.DISCRETA else P.AMBAR, 0.0]]:
		var extra: float = capa[1]
		var base: Vector2 = centro + rumbo * (radio + 6.0 - extra * 0.5)
		var lado: Vector2 = rumbo.orthogonal() * (largo * 0.8 + extra)
		Dibujo.poligono(lienzo, [base + lado, base + rumbo * (largo + extra * 1.6), base - lado], capa[0])


## Salida que vale para cualquiera: puerta abierta sobre naranja.
func _dibujar_puerta(lienzo: RID, centro: Vector2, radio: float) -> void:
	Dibujo.circulo(lienzo, centro, radio, P.TINTA)
	Dibujo.circulo(lienzo, centro, radio * 0.88, P.NARANJA)
	var alto: float = radio * 0.95
	Dibujo.caja(lienzo, Rect2(centro - Vector2(alto * 0.4, alto * 0.55), Vector2(alto * 0.8, alto * 1.1)), P.TINTA, 2)
	Dibujo.poligono(lienzo, [centro + Vector2(-alto * 0.28, -alto * 0.42), centro + Vector2(alto * 0.14, -alto * 0.25),
			centro + Vector2(alto * 0.14, alto * 0.52), centro + Vector2(-alto * 0.28, alto * 0.42)], P.CREMA_CLARA)


func _dibujar_texto(lienzo: RID, centro: Vector2, texto: String, destacado: bool) -> void:
	var fuente: Font = get_theme_font(&"font", &"TextoDestacado")
	var medida: Vector2 = fuente.get_string_size(texto, 0, -1, 15)
	var placa: Rect2 = Rect2(centro - Vector2(medida.x * 0.5 + 8.0, 11.0), Vector2(medida.x + 16.0, 22.0))
	Dibujo.caja(lienzo, placa, P.TINTA, 6)
	Dibujo.caja(lienzo, placa.grow(-2), P.AMBAR if destacado else P.PETROLEO, 5)
	draw_string(fuente, centro + Vector2(-medida.x * 0.5, 5.5), texto, 0, -1, 15,
			P.TINTA if destacado else P.CREMA_CLARA)
