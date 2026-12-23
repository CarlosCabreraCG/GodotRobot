extends PanelContainer
## Mecanismo al alcance: tecla y que hace, o que se esta recargando.

const USOS: Dictionary[StringName, String] = {
	&"puerta": "Cerrar puerta", &"cinta": "Invertir cinta", &"vapor": "Soltar vapor"}
const NOMBRES: Dictionary[StringName, String] = {
	&"puerta": "Puerta", &"cinta": "Cinta", &"vapor": "Vapor"}
const NINGUNO: int = -1

var _numero: int = NINGUNO

@onready var _tecla: Label = $Fila/Tecla
@onready var _uso: Label = $Fila/Uso


func _ready() -> void:
	Eventos.mecanismo_cercano.connect(_al_acercarse)
	Eventos.controles_cambiados.connect(_actualizar_tecla)
	_actualizar_tecla()


func hay_mecanismo() -> bool:
	return _numero != NINGUNO


func _actualizar_tecla() -> void:
	_tecla.text = Controles.texto(&"usar")


func _al_acercarse(numero: int, tipo: StringName, disponible: bool) -> void:
	_numero = numero
	_tecla.visible = disponible
	_uso.text = tr(USOS.get(tipo, "Accionar")) if disponible \
			else tr("%s: recargando") % tr(NOMBRES.get(tipo, "Mecanismo"))
	_uso.theme_type_variation = &"Objetivo" if disponible else &"UsoTecla"
