@tool
class_name Salida
extends Node3D
## Salida en un muro exterior. Origen en el suelo, al ras del muro; -Z mira al mapa.
## Solo aspecto y geometria: las reglas son de Partida. No tiene colision: el muro ya la da,
## y todo lo que esta al alcance queda hundido en el.

const Piezas := preload("res://mapas/piezas_caja.gd")
const ANCHO: float = 4.0
const FONDO: float = 3.5
## Alto del hueco que generar_vestido.gd deja sin paneles.
const ALTO_HUECO: float = 5.85
const _TODOS: int = 4
const _VANO := Vector2(3.3, 2.6)
const _PETROLEO := Color("16323a")
const _LATON := Color("c08f3c")
const _CREMA := Color("ecdfc0")
const _OSCURO := Color("10242a")
const _APAGADO := Color("33474c")
const _GRIS := Color("8a9796")
## Placas con numero y simbolo: centro (y, z) y alto. La de arriba asoma sobre los muros.
const _PLACAS: Array[Vector3] = [Vector3(4.4, 0.03, 2.4), Vector3(11.2, -0.1, 3.4)]
const _ANCHO_PLACA: float = 1.5
## Vueltas por segundo de la luz de alarma: lenta a proposito.
const _RITMO_ALARMA: float = 0.7

static var _mallas: Dictionary = {}
## Los de los jugadores, en el orden de su indice.
static var _colores: Array[Color] = []

@export_range(1, 8) var numero: int = 1:
	set(valor):
		numero = valor
		for texto: Label3D in _numeros:
			texto.text = str(numero)

var _aspecto: int = -1
var _en_marcha: bool = false
var _tiempo: float = 0.0
var _numeros: Array[Label3D] = []
var _placas: MeshInstance3D
var _simbolos: MeshInstance3D
var _persiana: MeshInstance3D
var _hojas: Array[MeshInstance3D] = []
var _pilotos: MeshInstance3D
var _luz: OmniLight3D
var _suelo: ShaderMaterial
var _subida: Tween
var _apertura: Tween


func _ready() -> void:
	add_to_group("salida")
	if _colores.is_empty():
		# Con load: un preload arrastra los autoloads y no compila en los scripts de consola.
		_colores = (load("res://jugador/visual_jugador.gd") as Script).get_script_constant_map()["COLORES"]
	_agregar(_malla("marco", _crear_marco))
	var fondo: MeshInstance3D = _agregar(_malla("fondo", _crear_fondo))
	fondo.material_override = Piezas.pintura(Color("ffe2a0"), 0.8)
	_placas = _agregar(_malla("placas", _crear_placas))
	_simbolos = _agregar(null)
	_pilotos = _agregar(_malla("pilotos", _crear_pilotos))
	for lado: float in [-1.0, 1.0]:
		var hoja: MeshInstance3D = _agregar(_malla("hoja", _crear_hoja))
		hoja.position = Vector3(lado * _VANO.x / 4.0, 0.0, 0.24)
		_hojas.append(hoja)
	_persiana = _agregar(_malla("persiana", _crear_persiana))
	_persiana.position = Vector3(0, _VANO.y, 0.12)
	_crear_numeros()
	_crear_suelo()
	_luz = OmniLight3D.new()
	_luz.position = Vector3(0, 2.6, -1.4)
	_luz.light_color = Color("ff8a3c")
	_luz.omni_range = 8.0
	add_child(_luz, false, Node.INTERNAL_MODE_BACK)
	_pintar(-1)
	_parar_escape()


## Si una posicion del mundo (los pies) esta en la zona marcada.
func contiene(posicion: Vector3) -> bool:
	var local: Vector3 = to_local(posicion)
	return absf(local.x) <= ANCHO / 2.0 and local.z <= 0.1 and local.z >= -FONDO and absf(local.y) < 2.5


## El indice del dueno, de 0 a 3, decide color y simbolo. Se puede repetir sin efecto.
func fijar(activa: bool, indice_dueno: int, para_todos: bool) -> void:
	var aspecto: int = -1
	if activa:
		aspecto = _TODOS if para_todos else posmod(indice_dueno, _colores.size())
	if aspecto == _aspecto:
		return
	var se_movia: bool = (aspecto < 0) != (_aspecto < 0)
	_aspecto = aspecto
	_pintar(aspecto)
	if aspecto < 0:
		fijar_escape(false, 0.0)
	if se_movia:
		if _subida != null:
			_subida.kill()
		_subida = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_subida.tween_property(_persiana, "scale:y", 1.0 if aspecto < 0 else 0.08, 0.6)


## Mientras dura la cuenta, la compuerta se abre y el suelo se llena al mismo ritmo.
func fijar_escape(en_marcha: bool, duracion: float) -> void:
	if en_marcha == _en_marcha:
		return
	_en_marcha = en_marcha
	if not en_marcha:
		_parar_escape()
		return
	_tiempo = 0.0
	_suelo.set_shader_parameter("alarma", true)
	_pilotos.material_override = Piezas.pintura(Color("ff7a2a"), 1.0)
	_luz.visible = true
	set_process(true)
	_apertura = create_tween()
	_apertura.tween_method(_abrir, 0.0, 1.0, maxf(duracion, 0.01))


func _process(delta: float) -> void:
	_tiempo += delta
	_luz.light_energy = 2.4 + sin(_tiempo * TAU * _RITMO_ALARMA) * 1.4


func _parar_escape() -> void:
	if _apertura != null:
		_apertura.kill()
	_abrir(0.0)
	_suelo.set_shader_parameter("alarma", false)
	_pilotos.material_override = Piezas.pintura(_APAGADO)
	_luz.visible = false
	set_process(false)


func _abrir(avance: float) -> void:
	_suelo.set_shader_parameter("avance", avance)
	for i: int in _hojas.size():
		var lado: float = -1.0 if i == 0 else 1.0
		# Se encogen hacia su lado: no hay hueco donde guardarlas.
		_hojas[i].scale.x = 1.0 - avance * 0.92
		_hojas[i].position.x = lado * (_VANO.x / 2.0 - _VANO.x / 4.0 * _hojas[i].scale.x)


func _pintar(aspecto: int) -> void:
	var activa: bool = aspecto >= 0
	var color: Color = _APAGADO
	if activa:
		color = _CREMA if aspecto == _TODOS else _colores[aspecto]
	# Sobre amarillo y crema, tinta oscura; sobre el resto, crema.
	var tinta: Color = _GRIS if not activa else _OSCURO if color.get_luminance() > 0.45 else _CREMA
	_placas.material_override = Piezas.pintura(color, 0.45 if activa else 0.0)
	_hojas[0].material_override = Piezas.pintura(color, 0.2)
	_hojas[1].material_override = _hojas[0].material_override
	_simbolos.visible = activa
	if activa:
		_simbolos.mesh = _malla("simbolos%d" % aspecto, _crear_simbolos.bind(aspecto))
		_simbolos.material_override = Piezas.pintura(Color.WHITE if aspecto == _TODOS else tinta, -1.0)
	for i: int in _numeros.size():
		_numeros[i].modulate = tinta
		# A la izquierda de quien mira desde el mapa, que es +X local.
		_numeros[i].position.x = _separacion(i) if activa else 0.0
	_suelo.set_shader_parameter("color", color if activa else _GRIS)
	_suelo.set_shader_parameter("relleno", 0.35 if activa else 0.08)
	_suelo.set_shader_parameter("brillo", 0.25 if activa else 0.0)


func _separacion(placa: int) -> float:
	return _PLACAS[placa].z * 0.35


# --- Piezas ---

static func _malla(clave: String, crear: Callable) -> Mesh:
	if not _mallas.has(clave):
		_mallas[clave] = crear.call()
	return _mallas[clave]


func _agregar(malla: Mesh) -> MeshInstance3D:
	var nodo := MeshInstance3D.new()
	nodo.mesh = malla
	nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nodo, false, Node.INTERNAL_MODE_BACK)
	return nodo


static func _crear_marco() -> Mesh:
	var obra := Piezas.new()
	var medio: float = _VANO.x / 2.0
	var grueso: float = ANCHO / 2.0 - medio
	for lado: float in [-1.0, 1.0]:
		obra.caja(Vector3(lado * (medio + grueso / 2.0), ALTO_HUECO / 2.0, 0.2), Vector3(grueso, ALTO_HUECO, 0.4), _PETROLEO)
		for y: float in [0.3, 1.45, 2.6]:
			obra.caja(Vector3(lado * (medio + grueso / 2.0), y, 0.19), Vector3(grueso - 0.08, 0.08, 0.4), _LATON)
	obra.caja(Vector3(0, (_VANO.y + ALTO_HUECO) / 2.0, 0.22), Vector3(_VANO.x, ALTO_HUECO - _VANO.y, 0.36), _PETROLEO)
	obra.caja(Vector3(0, _VANO.y + 0.05, 0.2), Vector3(_VANO.x, 0.1, 0.4), _LATON)
	# Umbral.
	obra.caja(Vector3(0, -0.1, 0.2), Vector3(ANCHO, 0.2, 0.4), _PETROLEO)
	# Placa alta, por encima del muro.
	var alta: Vector3 = _PLACAS[1]
	obra.caja(Vector3(0, alta.x, 0.03), Vector3(alta.z * _ANCHO_PLACA + 0.24, alta.z + 0.24, 0.2), _PETROLEO)
	for lado: float in [-1.0, 1.0]:
		var bajo: float = alta.x - alta.z / 2.0
		obra.caja(Vector3(lado * alta.z * 0.6, (bajo + 7.9) / 2.0, 0.08), Vector3(0.16, bajo - 7.9, 0.1), _PETROLEO)
	return obra.terminar()


static func _crear_fondo() -> Mesh:
	var obra := Piezas.new()
	obra.caja(Vector3(0, _VANO.y / 2.0, 0.42), Vector3(_VANO.x, _VANO.y, 0.1), Color.WHITE)
	return obra.terminar()


static func _crear_placas() -> Mesh:
	var obra := Piezas.new()
	for placa: Vector3 in _PLACAS:
		obra.caja(Vector3(0, placa.x, placa.y + 0.05), Vector3(placa.z * _ANCHO_PLACA, placa.z, 0.1), Color.WHITE)
	return obra.terminar()


static func _crear_pilotos() -> Mesh:
	var obra := Piezas.new()
	var tumbado := Basis(Vector3.RIGHT, PI / 2.0)
	for lado: float in [-1.0, 1.0]:
		obra.tubo(Vector3(lado * 1.83, 2.95, 0.06), 0.14, 0.14, Color.WHITE, 0.11, 14, tumbado.inverse())
	return obra.terminar()


## Media compuerta, centrada en x.
static func _crear_hoja() -> Mesh:
	var obra := Piezas.new()
	var ancho: float = _VANO.x / 2.0
	obra.caja(Vector3(0, _VANO.y / 2.0, 0.03), Vector3(ancho, _VANO.y, 0.06), Color(0.72, 0.72, 0.72))
	for y: float in [0.5, 1.3, 2.1]:
		obra.caja(Vector3(0, y, 0.0), Vector3(ancho - 0.2, 0.62, 0.06), Color.WHITE)
	return obra.terminar()


## Lamas de chapa que cuelgan del origen.
static func _crear_persiana() -> Mesh:
	var obra := Piezas.new()
	var lamas: int = 13
	var paso: float = _VANO.y / lamas
	obra.caja(Vector3(0, -_VANO.y / 2.0, 0.03), Vector3(_VANO.x, _VANO.y, 0.04), Color("22363b"))
	for i: int in lamas:
		obra.caja(Vector3(0, -(i + 0.5) * paso, 0.0), Vector3(_VANO.x, paso * 0.8, 0.05), Color("5e7072"),
				Basis(Vector3.RIGHT, 0.12))
	return obra.terminar()


## Los simbolos son los del saco del ladron, que miran hacia +Z.
func _crear_simbolos(aspecto: int) -> Mesh:
	var ladron: Node = (load("res://arte/modelos/ladron.glb") as PackedScene).instantiate()
	var obra := Piezas.new()
	var vuelta := Basis(Vector3.UP, PI)
	for i: int in _colores.size():
		if aspecto != _TODOS and aspecto != i:
			continue
		var malla: Mesh = (ladron.find_child("Simbolo%d" % (i + 1), true, false) as MeshInstance3D).mesh
		var caja: AABB = malla.get_aabb()
		for p: int in _PLACAS.size():
			var placa: Vector3 = _PLACAS[p]
			var centro := Vector3(-_separacion(p), placa.x, placa.y - 0.01)
			var ancho: float = placa.z * 0.54
			if aspecto == _TODOS:
				ancho = placa.z * 0.27
				centro += Vector3((0.5 if i % 2 == 0 else -0.5), (0.5 if i < 2 else -0.5), 0) * placa.z * 0.31
			var escala: float = ancho / maxf(caja.size.x, caja.size.y)
			var base: Basis = vuelta * Basis.from_scale(Vector3(escala, escala, 0.5))
			var medio: Vector3 = caja.get_center()
			medio.z = 0.0
			obra.unir(malla, Transform3D(base, centro - base * medio), _colores[i] if aspecto == _TODOS else Color.WHITE)
	ladron.free()
	return obra.terminar()


func _crear_numeros() -> void:
	for placa: Vector3 in _PLACAS:
		var texto := Label3D.new()
		var fuente := FontVariation.new()
		fuente.variation_embolden = 1.2
		texto.font = fuente
		texto.font_size = 256
		texto.outline_size = 0
		texto.pixel_size = placa.z * 0.64 / 184.0
		texto.text = str(numero)
		texto.double_sided = false
		texto.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		texto.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		texto.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, placa.x, placa.y - 0.02))
		add_child(texto, false, Node.INTERNAL_MODE_BACK)
		_numeros.append(texto)


func _crear_suelo() -> void:
	var plano := PlaneMesh.new()
	plano.size = Vector2(ANCHO, FONDO)
	_suelo = ShaderMaterial.new()
	_suelo.shader = load("res://mapas/zona_salida.gdshader")
	_suelo.set_shader_parameter("medidas", Vector2(ANCHO, FONDO))
	var nodo: MeshInstance3D = _agregar(plano)
	nodo.material_override = _suelo
	# Girado para que v = 0 quede junto al muro.
	nodo.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.012, -FONDO / 2.0))
