class_name InterpoladorRed
extends RefCounted
## Suaviza los estados que llegan por la red mostrandolos con un pequeno retraso fijo.

const _RETRASO_MS: float = 2000.0 / Valores.ENVIOS_POR_SEGUNDO
## Entre dos muestras seguidas, mas distancia es un traslado y no se suaviza.
const _SALTO_MAXIMO: float = 4.0

var posicion: Vector3 = Vector3.ZERO
var giro: float = 0.0
var inclinacion: float = 0.0

## Cada muestra: [llegada_ms, posicion, giro, inclinacion].
var _muestras: Array[Array] = []


func agregar(nueva_posicion: Vector3, nuevo_giro: float, nueva_inclinacion: float = 0.0) -> void:
	_muestras.append([Time.get_ticks_msec(), nueva_posicion, nuevo_giro, nueva_inclinacion])


func reiniciar(nueva_posicion: Vector3, nuevo_giro: float) -> void:
	_muestras.clear()
	agregar(nueva_posicion, nuevo_giro)
	posicion = nueva_posicion
	giro = nuevo_giro


## Actualiza posicion, giro e inclinacion. Devuelve false si aun no hay datos.
func muestrear() -> bool:
	if _muestras.is_empty():
		return false
	var momento: float = Time.get_ticks_msec() - _RETRASO_MS
	while _muestras.size() > 1 and _muestras[1][0] <= momento:
		_muestras.pop_front()
	var a: Array = _muestras[0]
	var b: Array = _muestras[1] if _muestras.size() > 1 else a
	var peso: float = 0.0
	if b[0] > a[0]:
		peso = clampf((momento - a[0]) / float(b[0] - a[0]), 0.0, 1.0)
	if (a[1] as Vector3).distance_to(b[1]) > _SALTO_MAXIMO:
		peso = 0.0
	posicion = (a[1] as Vector3).lerp(b[1], peso)
	giro = lerp_angle(a[2], b[2], peso)
	inclinacion = lerpf(a[3], b[3], peso)
	return true
