extends Node
## Reproduce los sonidos de la partida a partir de "Eventos".

## Tono del aviso de cambio: cada estado suena distinto. CONFUNDIDO tiene su propio sonido.
const TONO_POR_ESTADO: Dictionary[Tipos.EstadoRobot, float] = {
	Tipos.EstadoRobot.BOVEDA: 0.6,
	Tipos.EstadoRobot.ESPERA: 0.8,
	Tipos.EstadoRobot.SIGUIENDO: 1.2,
	Tipos.EstadoRobot.LLAMADO: 1.6,
	Tipos.EstadoRobot.APAGADO: 0.5,
	Tipos.EstadoRobot.CARGADO: 1.0,
}

var _hay_estado: bool = false
var _estado: Tipos.EstadoRobot
var _poseedor_id: int = Tipos.NADIE
var _avisos: Dictionary[int, bool] = {}
var _fase: Tipos.FaseRonda = Tipos.FaseRonda.SALA

@onready var _aviso: AudioStreamPlayer = $AvisoLlamada
@onready var _golpe: AudioStreamPlayer = $Golpe
@onready var _cambio: AudioStreamPlayer = $CambioEstado
@onready var _confusion: AudioStreamPlayer = $Confusion
@onready var _alarma: AudioStreamPlayer = $AlarmaEscape
@onready var _boveda: AudioStreamPlayer = $AperturaBoveda
@onready var _cuenta: AudioStreamPlayer = $CuentaPreparacion
@onready var _fin: AudioStreamPlayer = $FinRonda
@onready var _emergencia: AudioStreamPlayer = $Emergencia


func _ready() -> void:
	Eventos.robot_cambio.connect(_al_cambiar_robot)
	Eventos.aviso_llamada.connect(_al_avisar_llamada)
	Eventos.llamada_resuelta.connect(_al_resolver_llamada)
	Eventos.jugador_golpeado.connect(_al_golpear)
	Eventos.fase_cambio.connect(_al_cambiar_fase)
	Eventos.escape_iniciado.connect(
			func(_id: int, _numero: int, _duracion: float) -> void: _alarma.play())
	Eventos.escape_cancelado.connect(_alarma.stop)
	Eventos.ronda_terminada.connect(_al_terminar_ronda)


func _al_cambiar_robot(estado: Tipos.EstadoRobot, poseedor_id: int) -> void:
	var es_cambio: bool = _hay_estado and (estado != _estado or poseedor_id != _poseedor_id)
	_hay_estado = true
	_estado = estado
	_poseedor_id = poseedor_id
	if not es_cambio:
		return
	if estado == Tipos.EstadoRobot.CONFUNDIDO:
		_confusion.play()
	else:
		_cambio.pitch_scale = TONO_POR_ESTADO[estado]
		_cambio.play()


func _al_avisar_llamada(llamador_id: int, _duracion: float) -> void:
	_avisos[llamador_id] = true
	_aviso.play()


func _al_resolver_llamada(llamador_id: int, _resultado: Tipos.ResultadoLlamada) -> void:
	_avisos.erase(llamador_id)
	if _avisos.is_empty():
		_aviso.stop()


func _al_golpear(atacante_id: int, victima_id: int) -> void:
	var me_afecta: bool = Red.id_local() in [atacante_id, victima_id]
	_golpe.volume_db = 0.0 if me_afecta else -10.0
	_golpe.play()


func _al_cambiar_fase(fase: Tipos.FaseRonda, _ronda: int) -> void:
	var anterior: Tipos.FaseRonda = _fase
	_fase = fase
	if fase not in [Tipos.FaseRonda.PERSECUCION, Tipos.FaseRonda.EMERGENCIA]:
		_alarma.stop()
	if fase == anterior:
		return
	match fase:
		Tipos.FaseRonda.SALA:
			_cuenta.stop()
		Tipos.FaseRonda.PREPARACION:
			_cuenta.play()
		Tipos.FaseRonda.PERSECUCION:
			_boveda.play()
		Tipos.FaseRonda.EMERGENCIA:
			_emergencia.play()


func _al_terminar_ronda(_como: Tipos.FinRonda, _id: int, _ganados: Dictionary, _totales: Dictionary) -> void:
	_alarma.stop()
	_fin.play()
