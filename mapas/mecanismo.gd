@tool
class_name Mecanismo
extends Node3D
## Base de puerta, cinta y vapor. Solo aspecto, geometria y zonas: quien acciona, la duracion
## y la recarga las decide Partida, que aplica el resultado con fijar() en todas las instancias.
##
## En fijar(), "restante" son los segundos que faltan para que algo cambie: lo que le queda
## activo si vuelve solo al reposo, y si no, lo que le queda de recarga. Con 0 y en reposo,
## o siendo una cinta, se ve listo.
##
## Suena solo en el momento del cambio: entonces "restante" es la duracion completa. El estado
## inicial, una instantanea a medias y la vuelta al reposo entre rondas (0) no suenan.

const Piezas := preload("res://mapas/piezas_caja.gd")
const Palanca := preload("res://mapas/palanca.gd")
const _PETROLEO := Color("16323a")
const _LATON := Color("c08f3c")
## Separacion de la pared de los puntos desde los que se acciona.
const _PASO_ATRAS: float = 0.5
const _ALTO_BARRA: float = 0.8
const _ALTURA_SONIDO: float = 1.5
## A esta distancia suena a su volumen; a partir de ahi baja hasta callar en la maxima.
const _SONIDO_CERCA: float = 7.0
const _SONIDO_LEJOS: float = 32.0
## Holgura al comparar "restante" con la duracion completa.
const _RECIEN: float = 0.05

## Unico en el mapa.
@export var numero: int = 0
## Cada mando esta en una pared: origen en el suelo, al ras de ella, y -Z hacia fuera.
@export var mandos: Array[Transform3D] = [Transform3D.IDENTITY]

## "puerta", "cinta" o "vapor".
var tipo: StringName = &""
var activo: bool = false

var _restante: float = 0.0
var _total: float = 0.0
var _senales: Array[MeshInstance3D] = []
var _barras: Array[MeshInstance3D] = []
var _tiradores: Array[MeshInstance3D] = []
var _textos: Array[Label3D] = []
var _sonido: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("mecanismo")
	for lugar: Transform3D in mandos:
		_crear_mando(lugar)
	_sonido = AudioStreamPlayer3D.new()
	_sonido.stream = load("res://audio/%s.wav" % tipo)
	_sonido.unit_size = _SONIDO_CERCA
	_sonido.max_distance = _SONIDO_LEJOS
	_sonido.position.y = _ALTURA_SONIDO
	add_child(_sonido, false, Node.INTERNAL_MODE_BACK)
	set_process(false)
	_actualizar_mandos()


## A ras de suelo, en coordenadas del mundo, desde donde se acciona.
func puntos() -> Array[Vector3]:
	var lista: Array[Vector3] = []
	for lugar: Transform3D in mandos:
		lista.append(global_transform * lugar * Vector3(0, 0, -_PASO_ATRAS))
	return lista


func fijar(nuevo: bool, restante: float) -> void:
	var cambia: bool = nuevo != activo
	activo = nuevo
	_restante = maxf(restante, 0.0)
	_total = _restante
	set_process(_restante > 0.0)
	if cambia:
		_al_cambiar()
		var entera: float = _duracion_entera()
		if entera > 0.0 and absf(_restante - entera) <= _RECIEN:
			_sonido.play()
	_actualizar_mandos()


## Velocidad que suma a lo que pisa ahi.
func empuje_en(_posicion: Vector3) -> Vector3:
	return Vector3.ZERO


func vapor_en(_posicion: Vector3) -> bool:
	return false


## Si puede activarse sin atrapar a nadie.
func despejado() -> bool:
	return true


func _al_cambiar() -> void:
	pass


## Lo que vale "restante" recien entrado en el estado actual, o 0 si ese cambio no suena.
func _duracion_entera() -> float:
	return 0.0


func _nombre() -> String:
	return ""


## Lo que se agarra: cada tipo dibuja el suyo. Centrado en el eje, saliendo hacia -Z.
func _crear_tirador() -> Mesh:
	return null


func _process(delta: float) -> void:
	_restante = maxf(_restante - delta, 0.0)
	if _restante <= 0.0:
		set_process(false)
		_actualizar_mandos()
	else:
		_llenar_barras()


func _listo() -> bool:
	return _restante <= 0.0 and (not activo or tipo == &"cinta")


## Naranja: listo. Menta: en marcha. Gris: recargando, con la barra subiendo.
func _actualizar_mandos() -> void:
	var gasta: bool = activo and tipo != &"cinta"
	var pintura: Material = (Piezas.pintura(Palanca.EN_USO, 0.35) if gasta
			else Piezas.pintura(Palanca.LIBRE, 0.35) if _listo() else Piezas.pintura(Palanca.APAGADO))
	for senal: MeshInstance3D in _senales:
		senal.material_override = pintura
	for barra: MeshInstance3D in _barras:
		barra.material_override = Piezas.pintura(Palanca.EN_USO if gasta else Palanca.LIBRE, 0.35)
	for tirador: MeshInstance3D in _tiradores:
		var giro: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		giro.tween_property(tirador, "rotation:z", PI / 2.0 if activo else 0.0, 0.25)
	_llenar_barras()


## Activo se vacia; recargando se llena.
func _llenar_barras() -> void:
	var parte: float = 1.0 if _total <= 0.0 else _restante / _total
	if not (activo and tipo != &"cinta") and _total > 0.0:
		parte = 1.0 - parte
	for barra: MeshInstance3D in _barras:
		barra.scale.y = maxf(parte, 0.02)


func _crear_mando(lugar: Transform3D) -> void:
	var base := Node3D.new()
	base.transform = lugar
	add_child(base, false, Node.INTERNAL_MODE_BACK)
	var fijo := Piezas.new()
	fijo.caja(Vector3(0, 1.3, 0.0), Vector3(1.0, 1.05, 0.1), _PETROLEO)
	fijo.caja(Vector3(-0.1, 1.3, -0.03), Vector3(0.64, 0.9, 0.08), _LATON)
	fijo.caja(Vector3(0, 2.2, 0.0), Vector3(1.5, 0.55, 0.1), _PETROLEO)
	_dibujar(fijo.terminar(), base)
	var senal := Piezas.new()
	senal.caja(Vector3(0, 2.2, -0.02), Vector3(1.4, 0.45, 0.1), Color.WHITE)
	for lado: float in [-1.0, 1.0]:
		senal.caja(Vector3(lado * 0.65, 0.006, -0.55), Vector3(0.08, 0.012, 1.1), Color.WHITE)
	senal.caja(Vector3(0, 0.006, -1.06), Vector3(1.38, 0.012, 0.08), Color.WHITE)
	_senales.append(_dibujar(senal.terminar(), base))
	var barra := Piezas.new()
	barra.caja(Vector3(0, _ALTO_BARRA / 2.0, 0), Vector3(0.13, _ALTO_BARRA, 0.08), Color.WHITE)
	var nodo_barra: MeshInstance3D = _dibujar(barra.terminar(), base)
	nodo_barra.position = Vector3(0.36, 0.9, -0.03)
	_barras.append(nodo_barra)
	var tirador: MeshInstance3D = _dibujar(_crear_tirador(), base)
	tirador.position = Vector3(-0.1, 1.3, -0.07)
	_tiradores.append(tirador)
	var texto := Label3D.new()
	var fuente := FontVariation.new()
	fuente.variation_embolden = 1.1
	texto.font = fuente
	texto.text = _nombre()
	texto.font_size = 96
	texto.outline_size = 0
	texto.pixel_size = 0.0034
	texto.modulate = Color("10242a")
	texto.double_sided = false
	texto.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	texto.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	texto.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.2, -0.075))
	base.add_child(texto)
	_textos.append(texto)


func _dibujar(malla: Mesh, padre: Node3D = null) -> MeshInstance3D:
	var nodo := MeshInstance3D.new()
	nodo.mesh = malla
	nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if padre == null:
		add_child(nodo, false, Node.INTERNAL_MODE_BACK)
	else:
		padre.add_child(nodo)
	return nodo
