extends PanelContainer
## Que hacer ahora, en una frase, y como van las palancas mientras la boveda esta cerrada.

const P := preload("res://interfaz/paleta.gd")
const Dibujo := preload("res://interfaz/dibujo.gd")
const MiPacto := preload("res://interfaz/mi_pacto.gd")
const Jugadores := preload("res://interfaz/jugadores.gd")

var _fase: Tipos.FaseRonda = Tipos.FaseRonda.SALA
var _estado: Tipos.EstadoRobot = Tipos.EstadoRobot.BOVEDA
var _poseedor_id: int = Tipos.NADIE
var _llamador_id: int = Tipos.NADIE
var _ocupantes: Array[int] = [Tipos.NADIE, Tipos.NADIE]
var _mis_salidas: PackedStringArray = []
## Tiempo con las dos palancas sujetas.
var _abriendo: float = 0.0

@onready var _texto: Label = %Texto
@onready var _palancas: Control = %Palancas


func _ready() -> void:
	Eventos.fase_cambio.connect(_al_cambiar_fase)
	Eventos.robot_cambio.connect(_al_cambiar_robot)
	Eventos.llamada_resuelta.connect(_al_resolver_llamada)
	Eventos.palancas_cambio.connect(_al_cambiar_palancas)
	Eventos.salidas_cambio.connect(_al_cambiar_salidas)
	Eventos.jugadores_cambio.connect(func(_jugadores: Array[Dictionary]) -> void: _actualizar())
	Eventos.pacto_hecho.connect(func(_id: int) -> void: _actualizar())
	Eventos.pacto_terminado.connect(func(_id: int, _fin: Tipos.FinPacto, _autor: int) -> void: _actualizar())
	_palancas.draw.connect(_dibujar_palancas)
	_actualizar()


func _process(delta: float) -> void:
	if _palancas.visible and _todas_sujetas():
		_abriendo += delta
		_palancas.queue_redraw()


func hay_objetivo() -> bool:
	return _fase in [Tipos.FaseRonda.INFILTRACION, Tipos.FaseRonda.PERSECUCION, Tipos.FaseRonda.EMERGENCIA]


func _al_cambiar_fase(fase: Tipos.FaseRonda, _ronda: int) -> void:
	_fase = fase
	if fase == Tipos.FaseRonda.PREPARACION:
		_ocupantes = [Tipos.NADIE, Tipos.NADIE]
	_actualizar()


func _al_cambiar_robot(estado: Tipos.EstadoRobot, poseedor_id: int) -> void:
	_estado = estado
	_poseedor_id = poseedor_id
	_actualizar()


func _al_resolver_llamada(llamador_id: int, resultado: Tipos.ResultadoLlamada) -> void:
	_llamador_id = llamador_id if resultado == Tipos.ResultadoLlamada.EXITO else Tipos.NADIE
	_actualizar()


func _al_cambiar_palancas(ocupantes: Array[int]) -> void:
	_ocupantes = ocupantes
	_abriendo = 0.0
	_actualizar()


func _al_cambiar_salidas(salidas: Array[Dictionary]) -> void:
	_mis_salidas.clear()
	for salida: Dictionary in salidas:
		if salida["dueno_id"] == Red.id_local():
			_mis_salidas.append(str(salida["numero"]))
	_actualizar()


func _todas_sujetas() -> bool:
	return not _ocupantes.has(Tipos.NADIE)


func _actualizar() -> void:
	_palancas.visible = _fase == Tipos.FaseRonda.INFILTRACION
	_palancas.queue_redraw()
	if _fase == Tipos.FaseRonda.INFILTRACION:
		_texto.text = _frase_boveda()
	elif hay_objetivo():
		_texto.text = _frase_robot()


func _frase_boveda() -> String:
	var sujetas: Array[int] = _ocupantes.filter(func(id: int) -> bool: return id != Tipos.NADIE)
	if sujetas.is_empty():
		return tr("Abrid la bóveda: uno en cada palanca")
	if _todas_sujetas():
		return tr("¡Aguantad! La bóveda se abre")
	if sujetas.has(Red.id_local()):
		return tr("No la sueltes: falta la otra palanca")
	return tr("%s espera: ve a la otra palanca") % Jugadores.nombre(sujetas[0])


func _frase_robot() -> String:
	if _poseedor_id == Red.id_local():
		if _fase == Tipos.FaseRonda.EMERGENCIA:
			return tr("Llévalo a cualquier salida")
		if _mis_salidas.size() == 2:
			return tr("Llévalo a tu salida: la %s o la %s") % [_mis_salidas[0], _mis_salidas[1]]
		return tr("Llévalo a tu salida")
	if MiPacto.es_companero(_poseedor_id):
		return tr("Acompaña a %s hasta su salida") % Jugadores.nombre(_poseedor_id)
	if _poseedor_id != Tipos.NADIE:
		return tr("Quítaselo a %s") % Jugadores.nombre(_poseedor_id)
	match _estado:
		Tipos.EstadoRobot.LLAMADO:
			if _llamador_id == Red.id_local():
				return tr("El robot viene hacia ti")
			return tr("Corta el paso al robot")
		Tipos.EstadoRobot.APAGADO:
			return tr("El robot está en el suelo: ¡cógelo!")
		Tipos.EstadoRobot.CONFUNDIDO:
			return tr("Acércate y reclámalo en cuanto se calme")
	return tr("¡El robot está libre: reclámalo!")


## Dos palancas; la sujeta esta bajada y lleva la chapa de quien la tiene.
func _dibujar_palancas() -> void:
	var lienzo: RID = _palancas.get_canvas_item()
	for i: int in _ocupantes.size():
		var centro: Vector2 = Vector2(22.0 + i * 52.0, _palancas.size.y * 0.5)
		var sujeta: bool = _ocupantes[i] != Tipos.NADIE
		Dibujo.caja(lienzo, Rect2(centro + Vector2(-20, 6), Vector2(40, 12)), P.TINTA, 4)
		Dibujo.caja(lienzo, Rect2(centro + Vector2(-17, 8), Vector2(34, 7)), P.LATON, 3)
		if sujeta:
			var punta: Vector2 = centro + Vector2(9, -5)
			Dibujo.linea(lienzo, [centro + Vector2(-6, 9), punta], P.CREMA, 5.0)
			Dibujo.ficha(lienzo, Jugadores.indice(_ocupantes[i]), punta, 14.0)
		else:
			Dibujo.linea(lienzo, [centro + Vector2(0, 9), centro + Vector2(-9, -9)], P.CREMA, 5.0)
			Dibujo.circulo(lienzo, centro + Vector2(-9, -10), 7.0, P.TINTA)
			Dibujo.circulo(lienzo, centro + Vector2(-9, -10), 5.0, P.NARANJA)
	if _todas_sujetas():
		var avance: float = clampf(_abriendo / Valores.DURACION_PALANCAS, 0.0, 1.0)
		var barra: Rect2 = Rect2(0, _palancas.size.y - 1, _palancas.size.x, 5)
		Dibujo.caja(lienzo, barra, P.TINTA, 2)
		Dibujo.caja(lienzo, Rect2(barra.position, Vector2(barra.size.x * avance, 5)), P.AMBAR, 2)
