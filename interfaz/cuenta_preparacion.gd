extends VBoxContainer
## Antes de cada ronda, con los jugadores quietos: quien eres, tus salidas y 3, 2, 1.

const Jugadores := preload("res://interfaz/jugadores.gd")
const FichaJugador := preload("res://interfaz/ficha_jugador.gd")

var _restante: float = 0.0
var _mis_salidas: PackedStringArray = []

@onready var _titulo: Label = $Placa/Fila/Textos/Titulo
@onready var _ficha: FichaJugador = $Placa/Fila/Ficha
@onready var _nombre: Label = $Placa/Fila/Textos/Nombre
@onready var _salidas: Label = $Placa/Fila/Textos/Salidas
@onready var _cuenta: Label = $Cuenta


func _ready() -> void:
	hide()
	Eventos.fase_cambio.connect(_al_cambiar_fase)
	Eventos.salidas_cambio.connect(_al_cambiar_salidas)


func _process(delta: float) -> void:
	if visible:
		_restante = maxf(0.0, _restante - delta)
		_cuenta.text = str(maxi(1, ceili(_restante)))


func _al_cambiar_fase(fase: Tipos.FaseRonda, ronda: int) -> void:
	visible = fase == Tipos.FaseRonda.PREPARACION
	if not visible:
		return
	_restante = Valores.DURACION_PREPARACION
	_titulo.text = tr("RONDA %d DE %d") % [ronda, Valores.RONDAS]
	_ficha.indice = Jugadores.indice(Red.id_local())
	_nombre.text = tr("Eres %s") % Jugadores.nombre_propio(Red.id_local())
	_actualizar_salidas()


func _al_cambiar_salidas(salidas: Array[Dictionary]) -> void:
	_mis_salidas.clear()
	for salida: Dictionary in salidas:
		if salida["dueno_id"] == Red.id_local():
			_mis_salidas.append(str(salida["numero"]))
	_actualizar_salidas()


func _actualizar_salidas() -> void:
	_salidas.visible = _mis_salidas.size() == 2
	if _salidas.visible:
		_salidas.text = tr("Tus salidas: %s y %s") % [_mis_salidas[0], _mis_salidas[1]]
