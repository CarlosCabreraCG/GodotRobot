extends "res://partida/figura.gd"
## Aspecto del robot: color y postura segun el estado. No influye en las reglas.

## Los mismos colores que el icono de la interfaz, salvo APAGADO, mas oscuro para
## distinguirlo de lejos, y ESPERA, que en blanco puro perderia el relieve.
const COLORES: Dictionary[Tipos.EstadoRobot, Color] = {
	Tipos.EstadoRobot.BOVEDA: Color(0.72, 0.75, 0.8),
	Tipos.EstadoRobot.ESPERA: Color(0.9, 0.9, 0.88),
	Tipos.EstadoRobot.SIGUIENDO: Color(0.4, 0.9, 0.5),
	Tipos.EstadoRobot.LLAMADO: Color(1.0, 0.8, 0.2),
	Tipos.EstadoRobot.APAGADO: Color(0.3, 0.33, 0.4),
	Tipos.EstadoRobot.CARGADO: Color(0.4, 0.75, 1.0),
	Tipos.EstadoRobot.CONFUNDIDO: Color(1.0, 0.5, 0.85),
}
## Vueltas de la llave, en radianes por segundo. Sin cuerda se para poco a poco.
const _GIRO_CUERDA: Dictionary[Tipos.EstadoRobot, float] = {
	Tipos.EstadoRobot.BOVEDA: 0.6,
	Tipos.EstadoRobot.ESPERA: 2.0,
	Tipos.EstadoRobot.SIGUIENDO: 5.0,
	Tipos.EstadoRobot.LLAMADO: 13.0,
	Tipos.EstadoRobot.CONFUNDIDO: -16.0,
}
const _LUZ: Color = Color(0.1, 0.9, 1.0)
const _LUZ_APAGADA: Color = Color(0.08, 0.08, 0.1)
const _TINTE_RESALTE: Color = Color(0.1, 0.9, 1.0)
const _PARPADEO: float = 0.13
## En brazos, respecto al punto de agarre: atravesado, con la cara hacia delante y arriba.
## Ajustado a los brazos de visual_jugador.gd para que no se crucen las mallas.
const _LUGAR_EN_BRAZOS: Vector3 = Vector3(0.5, 0.36, -0.07)
const _GIRO_EN_BRAZOS: Vector3 = Vector3(0.6, 0.0, PI * 0.5 - 0.1)

var _pintura: StandardMaterial3D
var _luz: StandardMaterial3D
var _estado: Tipos.EstadoRobot = Tipos.EstadoRobot.BOVEDA
var _cuerda: float = 0.0
var _rapidez_cuerda: float = 0.0
var _vuelta: float = 0.0
var _hasta_parpadeo: float = 2.0
var _trepando: float = 0.0

@onready var _ojos: Array[Node3D] = [$Modelo/Cabeza/OjoIzquierdo, $Modelo/Cabeza/OjoDerecho]


func _ready() -> void:
	super()
	_pintura = _material_propio("Pintura")
	_luz = _material_propio("Luz")
	_luz.emission_enabled = true
	_colorear()


func resaltar(duracion: float) -> void:
	_resaltar(duracion, _TINTE_RESALTE, 2.0, false)


func animar(estado: Tipos.EstadoRobot, giro: float, delta: float) -> void:
	_medir(giro, delta)
	if estado != _estado:
		_estado = estado
		_colorear()
		_botar(2.2)
	_limpiar_metas()
	var de_pie: bool = false
	match estado:
		Tipos.EstadoRobot.APAGADO:
			_tumbarse()
		Tipos.EstadoRobot.CARGADO:
			_ir_en_brazos()
		_:
			de_pie = not _en_aire
			_moverse(delta)
	# Confundido gira como una peonza; al recuperarse termina la vuelta.
	if estado == Tipos.EstadoRobot.CONFUNDIDO:
		_vuelta = wrapf(_vuelta + (6.0 + sin(_tiempo * 5.0) * 3.0) * delta, -PI, PI)
	else:
		_vuelta = lerpf(_vuelta, 0.0, _peso(10.0, delta))
	rotation = Vector3(0.0, giro + _vuelta, 0.0)
	_aplicar(delta, de_pie)
	_girar_cuerda(delta)
	_iluminar(delta)


func _moverse(delta: float) -> void:
	var correr: float = clampf(_marcha.length() / Valores.VELOCIDAD_ROBOT_SIGUIENDO, 0.0, 1.0)
	var vaiven: float = sin(_fase) * correr
	if _estado != Tipos.EstadoRobot.CONFUNDIDO:
		_dar_zancada(0.85)
		# Anda como un juguete de cuerda: se balancea de un pie al otro.
		_meta_tronco = Vector3(-0.2 * correr, vaiven * 0.12, cos(_fase) * 0.15 * correr)
	match _estado:
		Tipos.EstadoRobot.BOVEDA:
			# Dormido de pie, con la cabeza caida.
			_meta[&"Cabeza"] = Vector3(-0.3 + sin(_tiempo * 1.2) * 0.05, 0.0, 0.0)
		Tipos.EstadoRobot.ESPERA:
			_curiosear()
		Tipos.EstadoRobot.SIGUIENDO:
			_seguir_contento(correr, vaiven)
		Tipos.EstadoRobot.LLAMADO:
			# Embalado hacia quien lo llama, con los brazos por delante.
			_meta_tronco.x = -0.36
			_meta[&"Cabeza"] = Vector3(0.2, 0.0, sin(_fase) * 0.08)
			_meta[&"BrazoIzquierdo"] = Vector3(PI * 0.72 + vaiven * 0.35, 0.0, -0.25)
			_meta[&"BrazoDerecho"] = Vector3(PI * 0.72 - vaiven * 0.35, 0.0, 0.25)
		Tipos.EstadoRobot.CONFUNDIDO:
			_marearse()
	_trepando = _trepando + delta if _en_aire and _velocidad.y > 2.5 and _marcha.length() < 1.5 else 0.0
	if _estado != Tipos.EstadoRobot.CONFUNDIDO and _en_aire:
		if _trepando > 0.06:
			_trepar()
		else:
			_volar()


## Quieto y encendido: mira a un lado y a otro, ladea la cabeza y mueve los pies.
func _curiosear() -> void:
	var giro: float = clampf(sin(_tiempo * 1.3) * 1.6, -1.0, 1.0) * 0.65
	_meta[&"Cabeza"] = Vector3(0.06 * sin(_tiempo * 2.1), giro, sin(_tiempo * 0.9) * 0.16)
	_meta_tronco = Vector3(0.0, giro * 0.2, sin(_tiempo * 2.6) * 0.035)
	_meta[&"BrazoIzquierdo"] = Vector3(sin(_tiempo * 2.6) * 0.12, 0.0, -0.1)
	_meta[&"BrazoDerecho"] = Vector3(-sin(_tiempo * 2.6) * 0.12, 0.0, 0.1)


func _seguir_contento(correr: float, vaiven: float) -> void:
	# Al pararse mira hacia arriba, a su poseedor, y da saltitos con los brazos.
	var quieto: float = 1.0 - correr
	var brinco: float = absf(sin(_tiempo * 4.5)) * quieto
	_meta[&"Cabeza"] = Vector3(0.12 * correr + 0.28 * quieto, 0.0, sin(_tiempo * 4.5) * 0.08 * quieto - cos(_fase) * 0.1 * correr)
	_meta[&"BrazoIzquierdo"] = Vector3(-vaiven * 1.1 + brinco * 0.7, 0.0, -0.2)
	_meta[&"BrazoDerecho"] = Vector3(vaiven * 1.1 + brinco * 0.7, 0.0, 0.2)


func _marearse() -> void:
	var temblor: float = _tiempo * 9.0
	_dar_zancada(0.6)
	_meta_tronco = Vector3(sin(temblor) * 0.26, 0.0, cos(temblor) * 0.26)
	_meta[&"Cabeza"] = Vector3(0.0, 0.0, sin(_tiempo * 14.0) * 0.38)
	_meta[&"BrazoIzquierdo"] = Vector3(PI * 0.5 + sin(temblor) * 0.5, 0.0, -0.35)
	_meta[&"BrazoDerecho"] = Vector3(-PI * 0.4 + cos(temblor) * 0.5, 0.0, 0.35)


## Planea con los brazos abiertos: solo el robot cae despacio.
func _volar() -> void:
	var aleteo: float = sin(_tiempo * 26.0) * 0.2
	var sube: bool = _velocidad.y > 0.0
	_meta_tronco = Vector3(-0.15 if sube else 0.1, 0.0, 0.0)
	_meta[&"Cabeza"] = Vector3(0.2 if sube else -0.25, 0.0, 0.0)
	_meta[&"BrazoIzquierdo"] = Vector3(0.0, 0.0, -1.35 - aleteo)
	_meta[&"BrazoDerecho"] = Vector3(0.0, 0.0, 1.35 + aleteo)
	_meta[&"PiernaIzquierda"] = Vector3(0.6, 0.0, -0.1)
	_meta[&"PiernaDerecha"] = Vector3(-0.45, 0.0, 0.1)


func _trepar() -> void:
	var mano: float = sin(_tiempo * 16.0)
	_meta_tronco = Vector3(-0.05, 0.0, mano * 0.12)
	_meta[&"Cabeza"] = Vector3(0.22, 0.0, 0.0)
	_meta[&"BrazoIzquierdo"] = Vector3(2.4 + mano * 0.5, 0.0, -0.2)
	_meta[&"BrazoDerecho"] = Vector3(2.4 - mano * 0.5, 0.0, 0.2)
	_meta[&"PiernaIzquierda"] = Vector3(0.45 - mano * 0.4, 0.0, -0.15)
	_meta[&"PiernaDerecha"] = Vector3(0.45 + mano * 0.4, 0.0, 0.15)


## Boca arriba, centrado en su posicion y apoyado en la llave.
func _tumbarse() -> void:
	_meta_lugar = Vector3(0.0, 0.29, -0.6)
	_meta_giro = Vector3(PI * 0.5, 0.0, 0.0)
	_meta[&"Cabeza"] = Vector3(0.0, 0.0, 0.35)
	_meta[&"BrazoIzquierdo"] = Vector3(0.0, 0.0, -0.9)
	_meta[&"BrazoDerecho"] = Vector3(0.0, 0.0, 0.5)
	_meta[&"PiernaIzquierda"] = Vector3(0.0, 0.0, -0.25)
	_meta[&"PiernaDerecha"] = Vector3(0.0, 0.0, 0.25)


func _ir_en_brazos() -> void:
	_meta_lugar = _LUGAR_EN_BRAZOS
	_meta_giro = _GIRO_EN_BRAZOS
	# Lacio: lo que cuelga se mece un poco.
	var mece: float = sin(_tiempo * 3.0) * 0.06
	_meta[&"BrazoDerecho"] = Vector3(0.5 + mece, 0.0, 0.0)
	_meta[&"BrazoIzquierdo"] = Vector3(0.7 - mece, 0.0, 0.0)
	_meta[&"PiernaIzquierda"] = Vector3(0.3 + mece, 0.0, 0.0)
	_meta[&"PiernaDerecha"] = Vector3(0.45 - mece, 0.0, 0.0)


func _colorear() -> void:
	_pintura.albedo_color = COLORES[_estado]
	_luz.albedo_color = _LUZ if _encendido() else _LUZ_APAGADA
	_luz.emission = _LUZ if _encendido() else Color.BLACK


func _encendido() -> bool:
	return _GIRO_CUERDA.has(_estado)


func _girar_cuerda(delta: float) -> void:
	_rapidez_cuerda = lerpf(_rapidez_cuerda, _GIRO_CUERDA.get(_estado, 0.0), _peso(4.0, delta))
	_cuerda = wrapf(_cuerda + _rapidez_cuerda * delta, -PI, PI)
	if _estado == Tipos.EstadoRobot.CARGADO:
		# A lo largo del cuerpo, donde no se clava en quien lo lleva.
		_cuerda = lerp_angle(_cuerda, PI * 0.5 * signf(_cuerda + 0.001), _peso(20.0, delta))
	_piezas[&"Cuerda"].rotate_object_local(Vector3.BACK, _cuerda)


## Parpadea de vez en cuando; llamado, la luz late, y confundido, falla.
func _iluminar(delta: float) -> void:
	_hasta_parpadeo -= delta
	if _hasta_parpadeo < 0.0:
		_hasta_parpadeo = randf_range(1.5, 4.5)
	var cierre: float = 1.0
	if _encendido() and _hasta_parpadeo < _PARPADEO:
		cierre = maxf(absf(_hasta_parpadeo / _PARPADEO * 2.0 - 1.0), 0.1)
	if _estado == Tipos.EstadoRobot.BOVEDA:
		cierre = 0.3
	for ojo: Node3D in _ojos:
		ojo.scale.y = cierre
	var brillo: float = 1.0
	if _estado == Tipos.EstadoRobot.LLAMADO:
		brillo = 1.1 + 0.5 * sin(_tiempo * 14.0)
	elif _estado == Tipos.EstadoRobot.CONFUNDIDO:
		brillo = 1.0 if sin(_tiempo * 23.0) + sin(_tiempo * 13.0) > -0.6 else 0.25
	_luz.emission_energy_multiplier = brillo
