extends Node3D
## Aspecto provisional del jugador. No influye en las reglas.

const COLORES: Array[Color] = [
	Color(0.9, 0.22, 0.18), Color(0.15, 0.4, 0.95), Color(0.15, 0.7, 0.25), Color(0.95, 0.72, 0.1)]
const _DURACION_GOLPE: float = 0.25

var _golpe_restante: float = 0.0
var _tiempo: float = 0.0
var _posicion_previa: Vector3 = Vector3.INF
var _rapidez: float = 0.0

@onready var _cabeza: Node3D = $Cabeza
@onready var _brazo_izquierdo: Node3D = $BrazoIzquierdo
@onready var _brazo_derecho: Node3D = $BrazoDerecho


func pintar(indice: int) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = COLORES[indice % COLORES.size()]
	for malla: MeshInstance3D in [$Cuerpo, $BrazoIzquierdo/Malla, $BrazoDerecho/Malla]:
		malla.material_override = material


func golpear() -> void:
	_golpe_restante = _DURACION_GOLPE


func animar(jugador: Jugador, delta: float) -> void:
	_tiempo += delta
	_golpe_restante = maxf(_golpe_restante - delta, 0.0)
	if _posicion_previa.is_finite() and delta > 0.0:
		var paso: Vector3 = global_position - _posicion_previa
		var medida: float = minf(Vector2(paso.x, paso.z).length() / delta, Valores.VELOCIDAD_JUGADOR)
		_rapidez = lerpf(_rapidez, medida, minf(10.0 * delta, 1.0))
	_posicion_previa = global_position

	rotation.y = jugador.ordenes.giro
	rotation.z = sin(_tiempo * 25.0) * 0.25 if jugador.aturdido else 0.0
	_cabeza.rotation.x = clampf(jugador.ordenes.inclinacion, -0.7, 0.7)
	var vaiven: float = sin(_tiempo * 12.0) * 0.8 * _rapidez / Valores.VELOCIDAD_JUGADOR
	var izquierdo: float = vaiven
	var derecho: float = -vaiven
	if jugador.cargando:
		izquierdo = PI * 0.45
		derecho = PI * 0.45
	elif jugador.aturdido:
		izquierdo = PI * 0.9
		derecho = PI * 0.9
	elif _golpe_restante > 0.0:
		derecho = PI * 0.55 * sin(PI * _golpe_restante / _DURACION_GOLPE) + 0.4
	var peso: float = minf(20.0 * delta, 1.0)
	_brazo_izquierdo.rotation.x = lerpf(_brazo_izquierdo.rotation.x, izquierdo, peso)
	_brazo_derecho.rotation.x = lerpf(_brazo_derecho.rotation.x, derecho, peso)
