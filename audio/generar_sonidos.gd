extends SceneTree
## Genera los sonidos provisionales (origen propio, sin recursos externos).
## Uso: --headless --path . --script res://audio/generar_sonidos.gd, y despues --import.

const MUESTRAS_POR_SEGUNDO: int = 22050
const CARPETA: String = "res://audio/"


func _init() -> void:
	seed(7)
	_guardar("aviso_llamada", Valores.DURACION_AVISO_LLAMADA, _aviso_llamada)
	_guardar("golpe", 0.22, _golpe)
	_guardar("cambio_estado", 0.18, _cambio_estado)
	_guardar("confusion", 0.9, _confusion)
	quit()


func _guardar(nombre: String, duracion: float, onda: Callable) -> void:
	var total: int = int(duracion * MUESTRAS_POR_SEGUNDO)
	var datos: PackedByteArray = PackedByteArray()
	datos.resize(total * 2)
	for i: int in total:
		var t: float = float(i) / MUESTRAS_POR_SEGUNDO
		# Entrada y salida suaves para evitar chasquidos.
		var borde: float = minf(1.0, minf(t / 0.004, (duracion - t) / 0.015))
		var valor: float = clampf(onda.call(t, duracion) * borde, -1.0, 1.0)
		datos.encode_s16(i * 2, int(valor * 32000.0))
	var sonido: AudioStreamWAV = AudioStreamWAV.new()
	sonido.format = AudioStreamWAV.FORMAT_16_BITS
	sonido.mix_rate = MUESTRAS_POR_SEGUNDO
	sonido.data = datos
	var error: Error = sonido.save_to_wav(CARPETA + nombre + ".wav")
	if error != OK:
		push_error("No se pudo guardar %s: %s" % [nombre, error_string(error)])


## Timbre de dos tonos que sube en tres tandas, una por cada medio segundo.
func _aviso_llamada(t: float, duracion: float) -> float:
	var tanda: int = int(t / duracion * 3.0)
	var en_tanda: float = fmod(t, duracion / 3.0)
	if en_tanda > duracion / 3.0 * 0.82:
		return 0.0
	var base: float = [784.0, 932.0, 1109.0][mini(tanda, 2)]
	var paso: float = 0.05
	var frecuencia: float = base if int(en_tanda / paso) % 2 == 0 else base * 1.26
	var en_nota: float = fmod(en_tanda, paso)
	var fase: float = TAU * frecuencia * en_nota
	var envolvente: float = minf(1.0, minf(en_nota / 0.003, (paso - en_nota) / 0.003))
	return (sin(fase) + 0.4 * sin(fase * 3.0) + 0.2 * sin(fase * 5.0)) * 0.5 * envolvente


func _golpe(t: float, _duracion: float) -> float:
	var grave: float = sin(TAU * (60.0 * t + 90.0 / 25.0 * (1.0 - exp(-25.0 * t))))
	return grave * exp(-14.0 * t) * 0.8 + randf_range(-1.0, 1.0) * exp(-45.0 * t) * 0.6


func _cambio_estado(t: float, duracion: float) -> float:
	var frecuencia: float = 523.0 if t < duracion * 0.45 else 784.0
	return sin(TAU * frecuencia * t) * 0.4 * exp(-6.0 * t)


## Tono que baja temblando.
func _confusion(t: float, duracion: float) -> float:
	var fase: float = TAU * (620.0 * t - 200.0 * t * t) + 9.0 * sin(TAU * 7.0 * t)
	return (sin(fase) + 0.3 * sin(fase * 2.0)) * 0.45 * (1.0 - 0.6 * t / duracion)
