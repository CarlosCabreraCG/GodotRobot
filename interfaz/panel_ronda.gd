extends PanelContainer
## Esquina superior izquierda. En la sala: quien esta y como empezar.
## En la ronda: numero, tiempo hasta el siguiente hito y puntos.

signal empezar_pedido

const MiPacto := preload("res://interfaz/mi_pacto.gd")
const Jugadores := preload("res://interfaz/jugadores.gd")
const TablaPuntos := preload("res://interfaz/tabla_puntos.gd")

var _fase: Tipos.FaseRonda = Tipos.FaseRonda.SALA
var _ronda: int = 0
var _transcurrido: int = 0
var _totales: Dictionary = {}
## Detalle mostrado de cada jugador, para rehacer la tabla solo si cambia.
var _detalles: Dictionary[int, String] = {}

@onready var _titulo: Label = %Titulo
@onready var _tiempo: HBoxContainer = %Tiempo
@onready var _hito: Label = %Hito
@onready var _reloj: Label = %Reloj
@onready var _tabla: TablaPuntos = %Tabla
@onready var _sala: VBoxContainer = %Sala
@onready var _espera: Label = %Espera
@onready var _empezar: HBoxContainer = %Empezar
@onready var _tecla: Label = %Tecla
@onready var _boton: Button = %Boton


func _ready() -> void:
	Eventos.jugadores_cambio.connect(func(_jugadores: Array[Dictionary]) -> void: _actualizar())
	Eventos.fase_cambio.connect(_al_cambiar_fase)
	Eventos.tiempo_cambio.connect(_al_cambiar_tiempo)
	Eventos.ronda_terminada.connect(_al_terminar_ronda)
	Eventos.pacto_hecho.connect(func(_id: int) -> void: _actualizar())
	Eventos.pacto_terminado.connect(func(_id: int, _como: Tipos.FinPacto, _autor: int) -> void: _actualizar())
	_boton.pressed.connect(empezar_pedido.emit)
	_tecla.text = Controles.texto_codigo(Controles.CONFIRMAR)
	_actualizar()


func _process(_delta: float) -> void:
	for id: int in _detalles:
		if _detalles[id] != _detalle_pacto(id):
			_actualizar()
			return


func puede_empezar() -> bool:
	return (_fase == Tipos.FaseRonda.SALA and Jugadores.soy_anfitrion()
			and Jugadores.presentes().size() >= Valores.JUGADORES_MINIMOS)


func _al_cambiar_fase(fase: Tipos.FaseRonda, ronda: int) -> void:
	_fase = fase
	_ronda = ronda
	if fase == Tipos.FaseRonda.SALA or (fase == Tipos.FaseRonda.PREPARACION and ronda == 1):
		_totales = {}
	if fase == Tipos.FaseRonda.PREPARACION:
		_transcurrido = 0
	_actualizar()


func _al_cambiar_tiempo(transcurrido: int) -> void:
	_transcurrido = transcurrido
	_actualizar_reloj()


func _al_terminar_ronda(_fin: Tipos.FinRonda, _id: int, _ganados: Dictionary, totales: Dictionary) -> void:
	_totales = totales
	_actualizar()


func _actualizar() -> void:
	var en_sala: bool = _fase == Tipos.FaseRonda.SALA
	_titulo.text = tr("SALA") if en_sala else tr("RONDA %d DE %d") % [_ronda, Valores.RONDAS]
	_tiempo.visible = not en_sala
	_sala.visible = en_sala
	_actualizar_reloj()
	_tabla.vaciar()
	_detalles.clear()
	for id: int in Jugadores.presentes():
		if en_sala:
			_tabla.anadir(id, "", tr("anfitrión") if Jugadores.es_anfitrion(id) else "", "")
		else:
			_detalles[id] = _detalle_pacto(id)
			_tabla.anadir(id, "", _detalles[id], str(_totales.get(id, 0)))
	if en_sala:
		_actualizar_sala()


## Solo lo ve quien esta en el pacto.
func _detalle_pacto(id: int) -> String:
	if MiPacto.es_companero(id):
		return tr("tu pacto")
	if MiPacto.disponible() and MiPacto.espera(id) > 0:
		return tr("pacto en %d s") % MiPacto.espera(id)
	return ""


func _actualizar_sala() -> void:
	var faltan: int = Valores.JUGADORES_MINIMOS - Jugadores.presentes().size()
	_empezar.visible = Jugadores.soy_anfitrion()
	_boton.disabled = faltan > 0
	_tecla.visible = faltan <= 0
	if faltan > 0:
		_espera.text = tr_n("Falta %d jugador para empezar", "Faltan %d jugadores para empezar", faltan) % faltan
	elif Jugadores.soy_anfitrion():
		_espera.text = tr("Empieza cuando estéis todos")
	else:
		_espera.text = tr("Esperando a que el anfitrión empiece")


## Cuenta atras hasta lo proximo que cambia la ronda.
func _actualizar_reloj() -> void:
	var en_emergencia: bool = _fase == Tipos.FaseRonda.EMERGENCIA
	var limite: float = Valores.TIEMPO_FINAL_FORZADO if en_emergencia else Valores.TIEMPO_EMERGENCIA
	var resta: int = maxi(0, int(limite) - _transcurrido)
	_hito.text = tr("Final en") if en_emergencia else tr("Emergencia en")
	_reloj.text = "%d:%02d" % [resta / 60, resta % 60]
	_reloj.theme_type_variation = &"RelojUrgente" if en_emergencia else &"Reloj"
