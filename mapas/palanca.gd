@tool
extends Node3D
## Palanca de pared de la boveda. Origen en el suelo, a SEPARACION de la pared; -Z sale
## de ella. Separado para que un rayo hasta el no choque con el muro.
## Sin colision: sobresale como mucho 0,25 m.

const Piezas := preload("res://mapas/piezas_caja.gd")
const SEPARACION: float = 0.3
const _APAGADO := Color("5c6b6c")
const _LIBRE := Color("f2862e")
const _EN_USO := Color("4fe3a6")
const _PETROLEO := Color("16323a")
const _LATON := Color("c08f3c")
const _ALTO_EJE: float = 1.35

var _disponible: bool = false
var _en_uso: bool = false
var _base: Node3D
var _brazo: MeshInstance3D
var _senal: MeshInstance3D
var _texto: Label3D
var _luz: OmniLight3D
var _movimiento: Tween


func _ready() -> void:
	_base = Node3D.new()
	_base.position.z = SEPARACION
	add_child(_base, false, Node.INTERNAL_MODE_BACK)
	var fijo := Piezas.new()
	fijo.caja(Vector3(0, 1.35, 0.0), Vector3(0.75, 1.15, 0.1), _PETROLEO)
	fijo.caja(Vector3(0, 1.35, -0.03), Vector3(0.6, 1.0, 0.08), _LATON)
	fijo.caja(Vector3(0, 1.35, -0.045), Vector3(0.16, 0.86, 0.08), _PETROLEO)
	fijo.caja(Vector3(0, 2.75, 0.0), Vector3(2.3, 0.95, 0.1), _PETROLEO)
	_agregar(fijo.terminar())
	var brazo := Piezas.new()
	brazo.caja(Vector3(0, 0.2, -0.1), Vector3(0.09, 0.4, 0.07), _APAGADO)
	brazo.caja(Vector3(0, 0.4, -0.13), Vector3(0.36, 0.13, 0.13), Color("e06c2a"))
	_brazo = _agregar(brazo.terminar())
	_brazo.position.y = _ALTO_EJE
	# Todo lo que cambia de color: cartel, pilotos y marca del suelo.
	var senal := Piezas.new()
	senal.caja(Vector3(0, 2.75, -0.02), Vector3(2.14, 0.79, 0.1), Color.WHITE)
	senal.caja(Vector3(0, 2.1, -0.02), Vector3(0.5, 0.14, 0.1), Color.WHITE)
	for lado: float in [-1.0, 1.0]:
		senal.caja(Vector3(lado * 0.95, 0.006, -0.75), Vector3(0.1, 0.012, 1.5), Color.WHITE)
	senal.caja(Vector3(0, 0.006, -1.45), Vector3(2.0, 0.012, 0.1), Color.WHITE)
	_senal = _agregar(senal.terminar())
	_texto = Label3D.new()
	var fuente := FontVariation.new()
	fuente.variation_embolden = 1.1
	_texto.font = fuente
	_texto.font_size = 96
	_texto.outline_size = 0
	_texto.pixel_size = 0.0045
	_texto.modulate = Color("10242a")
	_texto.double_sided = false
	_texto.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	_texto.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_texto.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.75, -0.075))
	_base.add_child(_texto, false, Node.INTERNAL_MODE_BACK)
	_luz = OmniLight3D.new()
	_luz.position = Vector3(0, 2.4, -1.0)
	_luz.light_color = _EN_USO
	_luz.light_energy = 1.6
	_luz.omni_range = 5.0
	_base.add_child(_luz, false, Node.INTERNAL_MODE_BACK)
	_actualizar(false)


## Con la boveda abierta la palanca queda apagada.
func fijar_disponible(disponible: bool) -> void:
	_disponible = disponible
	_actualizar(false)


func fijar_en_uso(en_uso: bool) -> void:
	if en_uso != _en_uso:
		_en_uso = en_uso
		_actualizar(true)


func _agregar(malla: Mesh) -> MeshInstance3D:
	var nodo := MeshInstance3D.new()
	nodo.mesh = malla
	nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_base.add_child(nodo, false, Node.INTERNAL_MODE_BACK)
	return nodo


func _actualizar(animar: bool) -> void:
	var usada: bool = _en_uso and _disponible
	_senal.material_override = (Piezas.pintura(_EN_USO, 0.35) if usada
			else Piezas.pintura(_LIBRE, 0.35) if _disponible else Piezas.pintura(_APAGADO))
	_texto.text = "EN USO" if usada else "PALANCA"
	_luz.visible = usada
	# Arriba en reposo; abajo mientras alguien la sostiene.
	var giro: float = PI if usada else 0.0
	if _movimiento != null:
		_movimiento.kill()
	if animar:
		_movimiento = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_movimiento.tween_property(_brazo, "rotation:z", giro, 0.2)
	else:
		_brazo.rotation.z = giro
