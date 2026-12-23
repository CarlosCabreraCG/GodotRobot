extends CenterContainer
## Resultado de cada ronda y clasificacion final.

signal volver_pedido

const Jugadores := preload("res://interfaz/jugadores.gd")
const FichaJugador := preload("res://interfaz/ficha_jugador.gd")
const TablaPuntos := preload("res://interfaz/tabla_puntos.gd")

var _es_final: bool = false
var _ronda: int = 0
var _restante: float = 0.0

@onready var _antetitulo: Label = %Antetitulo
@onready var _ganadores: HBoxContainer = %Ganadores
@onready var _titulo: Label = %Titulo
@onready var _tabla: TablaPuntos = %Tabla
@onready var _pie: Label = %Pie
@onready var _volver: HBoxContainer = %Volver


func _ready() -> void:
	hide()
	Eventos.fase_cambio.connect(_al_cambiar_fase)
	Eventos.ronda_terminada.connect(_al_terminar_ronda)
	Eventos.partida_acabada.connect(_al_acabar_partida)
	Eventos.jugadores_cambio.connect(func(_jugadores: Array[Dictionary]) -> void: _actualizar_pie())
	%Boton.pressed.connect(volver_pedido.emit)
	%Tecla.text = Controles.texto_codigo(Controles.CONFIRMAR)


func puede_volver() -> bool:
	return visible and _es_final and Jugadores.soy_anfitrion()


func _process(delta: float) -> void:
	if visible and not _es_final:
		_restante = maxf(0.0, _restante - delta)
		_actualizar_pie()


func _al_cambiar_fase(fase: Tipos.FaseRonda, ronda: int) -> void:
	_ronda = ronda
	if fase not in [Tipos.FaseRonda.RESULTADO, Tipos.FaseRonda.FINAL]:
		hide()


func _al_terminar_ronda(fin: Tipos.FinRonda, protagonista_id: int, ganados: Dictionary,
		totales: Dictionary) -> void:
	_es_final = false
	_restante = Valores.DURACION_RESULTADO
	var es_mio: bool = protagonista_id == Red.id_local()
	var nombre: String = Jugadores.nombre(protagonista_id)
	_antetitulo.text = tr("FIN DE LA RONDA %d") % _ronda
	match fin:
		Tipos.FinRonda.ESCAPE:
			_titulo.text = tr("¡Has escapado con el robot!") if es_mio \
					else tr("¡%s escapa con el robot!") % nombre
		Tipos.FinRonda.FORZADO_CON_POSEEDOR:
			_titulo.text = tr("Se acabó el tiempo: tenías el robot") if es_mio \
					else tr("Se acabó el tiempo: lo tenía %s") % nombre
		Tipos.FinRonda.FORZADO_SIN_POSEEDOR:
			_titulo.text = tr("Se acabó el tiempo y nadie tenía el robot")
	var protagonistas: Array[int] = []
	if protagonista_id != Tipos.NADIE:
		protagonistas.append(protagonista_id)
	_mostrar_ganadores(protagonistas)
	_tabla.vaciar()
	for id: int in _ordenar(totales):
		var suma: int = ganados.get(id, 0)
		_tabla.anadir(id, "", "+%d" % suma if suma > 0 else "", str(totales[id]))
	_actualizar_pie()
	show()


func _al_acabar_partida(orden: Array[int], totales: Dictionary) -> void:
	_es_final = true
	_antetitulo.text = tr("CLASIFICACIÓN FINAL")
	var puestos: Array[int] = calcular_puestos(orden, totales)
	var primeros: Array[int] = []
	_tabla.vaciar()
	for i: int in orden.size():
		if puestos[i] == 1:
			primeros.append(orden[i])
		_tabla.anadir(orden[i], tr("%d.º") % puestos[i], "", str(totales.get(orden[i], 0)))
	_mostrar_ganadores(primeros)
	if primeros.size() == 1:
		_titulo.text = tr("¡Has ganado!") if primeros[0] == Red.id_local() \
				else tr("¡Gana %s!") % Jugadores.nombre(primeros[0])
	else:
		_titulo.text = tr("¡Empate!")
	_actualizar_pie()
	show()


## Los empatados comparten puesto y el siguiente se salta: 1, 1, 3.
static func calcular_puestos(orden: Array[int], totales: Dictionary) -> Array[int]:
	var puestos: Array[int] = []
	for i: int in orden.size():
		var empata: bool = i > 0 and totales.get(orden[i], 0) == totales.get(orden[i - 1], 0)
		puestos.append(puestos[i - 1] if empata else i + 1)
	return puestos


func _ordenar(totales: Dictionary) -> Array[int]:
	var orden: Array[int] = []
	orden.assign(totales.keys())
	orden.sort_custom(func(a: int, b: int) -> bool:
		if totales[a] != totales[b]:
			return totales[a] > totales[b]
		return Jugadores.indice(a) < Jugadores.indice(b))
	return orden


func _mostrar_ganadores(ids: Array[int]) -> void:
	for hijo: Node in _ganadores.get_children():
		_ganadores.remove_child(hijo)
		hijo.queue_free()
	_ganadores.visible = not ids.is_empty()
	for id: int in ids:
		var ficha: FichaJugador = FichaJugador.new()
		ficha.indice = Jugadores.indice(id)
		ficha.custom_minimum_size = Vector2(84, 84)
		_ganadores.add_child(ficha)


func _actualizar_pie() -> void:
	_volver.visible = _es_final and Jugadores.soy_anfitrion()
	_pie.visible = not _volver.visible
	if _es_final:
		_pie.text = tr("Esperando a que el anfitrión vuelva a la sala")
	elif _ronda >= Valores.RONDAS:
		_pie.text = tr("Clasificación final en %d") % ceili(_restante)
	else:
		_pie.text = tr("Siguiente ronda en %d") % ceili(_restante)
