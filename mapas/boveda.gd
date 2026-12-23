@tool
class_name Boveda
extends Node3D
## Jaula que guarda al robot en su aparicion, y las dos palancas que la abren.
## Solo aspecto y geometria: las reglas son de Partida. Empieza abierta, es decir, hundida.

const Piezas := preload("res://mapas/piezas_caja.gd")
const Palanca := preload("res://mapas/palanca.gd")
const RADIO: float = 1.4
const ALTO: float = 2.5
## Del todo bajo el suelo, con la cupula y el piloto.
const HUNDIDA: float = -3.6
const DURACION: float = 0.7
const _PAREDES: int = 12
const _GROSOR: float = 0.2

const _PETROLEO := Color("16323a")
const _LATON := Color("c08f3c")
const _NARANJA := Color("e06c2a")
const _CREMA := Color("d9c9a8")

## Pie de cada palanca, a 0,3 m de la pared y con -Z hacia fuera de ella.
@export var lugares_palancas: Array[Transform3D] = [
	Transform3D(Basis(Vector3.UP, PI), Vector3(-4.5, 0, -4.4)),
	Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(5.4, 0, -2.2)),
]

var _abierta: bool = true
var _palancas: Array[Node3D] = []
var _formas: Array[CollisionShape3D] = []
var _jaula: MeshInstance3D
var _movimiento: Tween


func _ready() -> void:
	add_to_group("boveda")
	_crear_colision()
	_jaula = MeshInstance3D.new()
	_jaula.mesh = _crear_jaula()
	# En el editor se ve cerrada, para poder situarla.
	_jaula.visible = Engine.is_editor_hint()
	add_child(_jaula, false, Node.INTERNAL_MODE_BACK)
	for lugar: Transform3D in lugares_palancas:
		var palanca: Node3D = Palanca.new()
		palanca.transform = lugar
		add_child(palanca, false, Node.INTERNAL_MODE_BACK)
		_palancas.append(palanca)
	_actualizar_palancas()


## El paso se libera o se corta al momento; la jaula tarda DURACION en hundirse o subir.
func fijar_abierta(abierta: bool) -> void:
	if abierta == _abierta:
		return
	_abierta = abierta
	for forma: CollisionShape3D in _formas:
		forma.set_deferred("disabled", abierta)
	_actualizar_palancas()
	if _movimiento != null:
		_movimiento.kill()
	elif not abierta:
		_jaula.position.y = HUNDIDA
	_jaula.visible = true
	_movimiento = create_tween().set_trans(Tween.TRANS_CUBIC)
	_movimiento.set_ease(Tween.EASE_IN if abierta else Tween.EASE_OUT)
	_movimiento.tween_property(_jaula, "position:y", HUNDIDA if abierta else 0.0, DURACION)
	if abierta:
		_movimiento.tween_property(_jaula, "visible", false, 0.0)


func palancas() -> Array[Node3D]:
	return _palancas.duplicate()


func fijar_palanca(cual: int, en_uso: bool) -> void:
	_palancas[cual].call("fijar_en_uso", en_uso)


func _actualizar_palancas() -> void:
	for palanca: Node3D in _palancas:
		palanca.call("fijar_disponible", not _abierta)


## Corona de cajas y tapa: hueca, para que el robot quede dentro sin que lo empuje.
func _crear_colision() -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "Cuerpo"
	cuerpo.collision_layer = Valores.CAPA_MUNDO
	cuerpo.collision_mask = 0
	add_child(cuerpo, false, Node.INTERNAL_MODE_BACK)
	var pared := BoxShape3D.new()
	pared.size = Vector3(2.0 * (RADIO + _GROSOR / 2.0) * tan(PI / _PAREDES) + 0.02, ALTO + 0.2, _GROSOR)
	for i: int in _PAREDES:
		var giro := Basis(Vector3.UP, TAU * i / _PAREDES)
		_agregar_forma(cuerpo, pared, Transform3D(giro, giro * Vector3(0, ALTO / 2.0 - 0.1, RADIO)))
	var tapa := CylinderShape3D.new()
	tapa.radius = RADIO + _GROSOR / 2.0
	tapa.height = 0.3
	_agregar_forma(cuerpo, tapa, Transform3D(Basis.IDENTITY, Vector3.UP * (ALTO - 0.15)))


func _agregar_forma(cuerpo: StaticBody3D, forma: Shape3D, lugar: Transform3D) -> void:
	var colision := CollisionShape3D.new()
	colision.shape = forma
	colision.transform = lugar
	colision.disabled = true
	cuerpo.add_child(colision)
	_formas.append(colision)


## Vitrina de juguete: zocalo, barrotes de laton, tapa y cupula con piloto.
func _crear_jaula() -> ArrayMesh:
	var obra := Piezas.new()
	var fuera: float = RADIO + _GROSOR / 2.0
	obra.tubo(Vector3(0, 0.02, 0), fuera, 0.44, _PETROLEO, -1.0, 24)
	obra.aro(Vector3(0, 0.25, 0), fuera - 0.12, fuera + 0.01, _LATON)
	for i: int in 16:
		var angulo: float = TAU * (i + 0.5) / 16.0
		obra.tubo(Vector3(cos(angulo) * RADIO, 1.2, sin(angulo) * RADIO), 0.055, 2.1, _LATON, -1.0, 8)
	obra.aro(Vector3(0, 1.45, 0), RADIO - 0.07, RADIO + 0.07, _PETROLEO)
	obra.tubo(Vector3(0, ALTO - 0.15, 0), fuera, 0.3, _PETROLEO, -1.0, 24)
	obra.aro(Vector3(0, ALTO - 0.28, 0), fuera - 0.12, fuera + 0.01, _LATON)
	obra.tubo(Vector3(0, ALTO + 0.15, 0), fuera - 0.12, 0.3, _LATON, 0.75, 24)
	obra.tubo(Vector3(0, ALTO + 0.4, 0), 0.75, 0.2, _LATON, 0.3, 24)
	obra.tubo(Vector3(0, ALTO + 0.62, 0), 0.18, 0.26, _NARANJA, 0.1, 12)
	# Una cerradura hacia cada lado.
	for i: int in 4:
		var giro := Basis(Vector3.UP, i * PI / 2.0)
		obra.caja(giro * Vector3(0, 1.45, fuera - 0.02), Vector3(0.42, 0.5, 0.1), _PETROLEO, giro)
		obra.caja(giro * Vector3(0, 1.45, fuera + 0.0), Vector3(0.32, 0.4, 0.1), _CREMA, giro)
		obra.caja(giro * Vector3(0, 1.42, fuera + 0.02), Vector3(0.07, 0.2, 0.1), _PETROLEO, giro)
	return obra.terminar()
