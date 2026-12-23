extends PanelContainer
## Pistas de la sala. Cada una desaparece al usar ese movimiento y no vuelve hasta reiniciar.

const ListaTeclas := preload("res://interfaz/lista_teclas.gd")

## Movimiento de Eventos.movimiento_usado, o "escanear" -> [accion cuya tecla se muestra, texto].
const PISTAS: Dictionary[StringName, Array] = {
	&"carrerilla": [&"saltar", "Corre y salta más lejos"],
	&"deslizar": [&"deslizar", "Deslízate al correr"],
	&"trepar": [&"adelante", "Trepa por agarres"],
	&"pared": [&"saltar", "Salta entre dos muros"],
	&"escanear": [&"escanear", "Escanea al robot"],
}

static var _aprendidas: Array[StringName] = []

var _fase: Tipos.FaseRonda = Tipos.FaseRonda.SALA

@onready var _lista: ListaTeclas = $Columna/Lista


static func olvidar() -> void:
	_aprendidas.clear()


func _ready() -> void:
	Eventos.fase_cambio.connect(_al_cambiar_fase)
	Eventos.controles_cambiados.connect(_actualizar)
	Eventos.recarga_iniciada.connect(_al_iniciar_recarga)
	Eventos.movimiento_usado.connect(aprender)
	_actualizar()


func aprender(pista: StringName) -> void:
	if PISTAS.has(pista) and pista not in _aprendidas:
		_aprendidas.append(pista)
		_actualizar()


func _al_iniciar_recarga(accion: Tipos.Accion, _duracion: float) -> void:
	if accion == Tipos.Accion.ESCANEAR:
		aprender(&"escanear")


func _al_cambiar_fase(fase: Tipos.FaseRonda, _ronda: int) -> void:
	_fase = fase
	_actualizar()


func _actualizar() -> void:
	var filas: Array[PackedStringArray] = []
	for pista: StringName in PISTAS:
		if pista not in _aprendidas:
			filas.append(PackedStringArray([Controles.texto(PISTAS[pista][0]), PISTAS[pista][1]]))
	visible = _fase == Tipos.FaseRonda.SALA and not filas.is_empty()
	_lista.mostrar(filas)
