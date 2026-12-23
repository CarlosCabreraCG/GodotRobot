extends Node3D
## Aspecto provisional del robot: color y postura segun el estado. No influye en las reglas.

## Los mismos colores que el icono de la interfaz, salvo APAGADO, mas oscuro para
## distinguirlo de lejos.
const COLORES: Dictionary[Tipos.EstadoRobot, Color] = {
	Tipos.EstadoRobot.BOVEDA: Color(0.72, 0.75, 0.8),
	Tipos.EstadoRobot.ESPERA: Color(1.0, 1.0, 1.0),
	Tipos.EstadoRobot.SIGUIENDO: Color(0.4, 0.9, 0.5),
	Tipos.EstadoRobot.LLAMADO: Color(1.0, 0.8, 0.2),
	Tipos.EstadoRobot.APAGADO: Color(0.3, 0.33, 0.4),
	Tipos.EstadoRobot.CARGADO: Color(0.4, 0.75, 1.0),
	Tipos.EstadoRobot.CONFUNDIDO: Color(1.0, 0.5, 0.85),
}

var _tiempo: float = 0.0
var _rapidez: float = 0.0
var _posicion_previa: Vector3 = Vector3.INF
var _pintura: StandardMaterial3D = StandardMaterial3D.new()
var _luz: StandardMaterial3D = StandardMaterial3D.new()

@onready var _modelo: Node3D = $Modelo
@onready var _cabeza: Node3D = $Modelo/Cabeza
@onready var _brazos: Array[Node3D] = [$Modelo/BrazoIzquierdo, $Modelo/BrazoDerecho]
@onready var _piernas: Array[Node3D] = [$Modelo/PiernaIzquierda, $Modelo/PiernaDerecha]


func _ready() -> void:
	for ruta: String in ["Torso", "Cabeza/Caja", "BrazoIzquierdo/Malla", "BrazoDerecho/Malla"]:
		(_modelo.get_node(ruta) as MeshInstance3D).material_override = _pintura
	_luz.emission_enabled = true
	for ruta: String in ["Cabeza/OjoIzquierdo", "Cabeza/OjoDerecho", "Cabeza/Bombilla"]:
		(_modelo.get_node(ruta) as MeshInstance3D).material_override = _luz


func animar(estado: Tipos.EstadoRobot, giro: float, delta: float) -> void:
	_tiempo += delta
	if _posicion_previa.is_finite() and delta > 0.0:
		var medida: float = minf(global_position.distance_to(_posicion_previa) / delta, 10.0)
		_rapidez = lerpf(_rapidez, medida, minf(10.0 * delta, 1.0))
	_posicion_previa = global_position

	var apagado: bool = estado == Tipos.EstadoRobot.APAGADO or estado == Tipos.EstadoRobot.CARGADO
	_pintura.albedo_color = COLORES[estado]
	_luz.albedo_color = Color(0.08, 0.08, 0.1) if apagado else Color(0.1, 0.9, 1.0)
	_luz.emission = Color.BLACK if apagado else Color(0.1, 0.8, 1.0)

	# Postura: desplazamiento y rotacion del modelo, y rotacion de sus partes.
	var lugar: Vector3 = Vector3.ZERO
	var postura: Vector3 = Vector3.ZERO
	var mirada: Vector3 = Vector3.ZERO
	var brazos: Vector2 = Vector2.ZERO
	var paso: float = sin(_tiempo * 14.0) * minf(_rapidez / 5.0, 1.0)
	match estado:
		Tipos.EstadoRobot.ESPERA:
			mirada.y = sin(_tiempo * 1.5) * 0.7
		Tipos.EstadoRobot.SIGUIENDO:
			postura.x = -0.2 * minf(_rapidez / 5.0, 1.0)
			brazos = Vector2(paso, -paso)
		Tipos.EstadoRobot.LLAMADO:
			postura.x = -0.35
			mirada.x = 0.3
			brazos = Vector2(PI * 0.85 + paso * 0.2, PI * 0.85 - paso * 0.2)
		Tipos.EstadoRobot.CONFUNDIDO:
			postura = Vector3(sin(_tiempo * 9.0) * 0.25, _tiempo * 7.0, cos(_tiempo * 9.0) * 0.25)
			mirada.z = sin(_tiempo * 15.0) * 0.4
			brazos = Vector2(PI * 0.5, -PI * 0.5)
		Tipos.EstadoRobot.APAGADO:
			# Tumbado boca arriba, centrado en su posicion.
			lugar = Vector3(0.0, 0.24, -0.6)
			postura.x = PI * 0.5
			mirada.z = 0.35
		Tipos.EstadoRobot.CARGADO:
			# Atravesado sobre los brazos del cargador.
			lugar = Vector3(0.6, 0.75, -0.05)
			postura.z = PI * 0.5
			mirada.x = -0.4
	rotation = Vector3(0.0, giro, 0.0)
	_modelo.position = lugar
	_modelo.rotation = postura
	_cabeza.rotation = mirada
	for i: int in 2:
		_brazos[i].rotation.x = brazos[i]
		_piernas[i].rotation.x = 0.0 if apagado else (paso if i == 0 else -paso) * 0.8
