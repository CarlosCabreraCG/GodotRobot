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
	_guardar("alarma_escape", Valores.DURACION_ESCAPE, _alarma_escape)
	_guardar("apertura_boveda", 1.4, _apertura_boveda)
	_guardar("cuenta_preparacion", Valores.DURACION_PREPARACION + 0.5, _cuenta_preparacion)
	_guardar("fin_ronda", 1.5, _fin_ronda)
	_guardar("emergencia", 2.4, _emergencia)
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


## Bocina grave y aspera, mas rapida cuanto menos queda. Nada que ver con el timbre de llamada.
func _alarma_escape(t: float, duracion: float) -> float:
	var avance: float = t / duracion
	# Golpes de bocina: de 2 a 6 por segundo.
	var pulso: float = fmod(2.0 * t + 2.0 * t * avance, 1.0)
	if pulso > 0.62:
		return 0.0
	var envolvente: float = minf(1.0, minf(pulso / 0.04, (0.62 - pulso) / 0.06))
	var suma: float = 0.0
	for armonico: int in range(1, 8):
		suma += (sin(TAU * 233.0 * armonico * t) + sin(TAU * 277.0 * armonico * t)) / armonico
	return clampf(suma * 0.45, -0.75, 0.75) * envolvente


## Golpe metalico, engranajes y cierre que retumba.
func _apertura_boveda(t: float, duracion: float) -> float:
	var golpe: float = sin(TAU * 70.0 * t) * exp(-9.0 * t) * 0.8
	var diente: float = fmod(t, 0.09)
	var engranajes: float = 0.0
	if t > 0.15 and t < duracion - 0.4:
		engranajes = (sin(TAU * 410.0 * diente) * 0.4 + randf_range(-0.25, 0.25)) * exp(-45.0 * diente)
	var final: float = maxf(0.0, t - duracion + 0.4)
	if final > 0.0:
		golpe += (sin(TAU * 98.0 * final) + 0.5 * sin(TAU * 523.0 * final)) * exp(-8.0 * final) * 0.6
	return golpe + engranajes


## Un toque por segundo y otro mas agudo y largo al empezar.
func _cuenta_preparacion(t: float, _duracion: float) -> float:
	var es_salida: bool = t >= Valores.DURACION_PREPARACION
	var en_toque: float = t - Valores.DURACION_PREPARACION if es_salida else fmod(t, 1.0)
	var frecuencia: float = 880.0 if es_salida else 440.0
	var fase: float = TAU * frecuencia * en_toque
	return (sin(fase) + 0.3 * sin(fase * 2.0)) * 0.5 * exp(-(5.0 if es_salida else 14.0) * en_toque) \
			* minf(1.0, en_toque / 0.004)


## Tres notas que suben y un acorde.
func _fin_ronda(t: float, _duracion: float) -> float:
	var suma: float = 0.0
	var notas: Array[Vector2] = [Vector2(392, 0.0), Vector2(523, 0.15), Vector2(659, 0.3),
			Vector2(784, 0.45), Vector2(523, 0.45), Vector2(659, 0.45)]
	for nota: Vector2 in notas:
		var desde: float = t - nota.y
		if desde > 0.0:
			suma += (sin(TAU * nota.x * desde) + 0.3 * sin(TAU * nota.x * 2.0 * desde)) \
					* exp(-3.5 * desde) * minf(1.0, desde / 0.005)
	return suma * 0.25


## Sirena que sube y baja dos veces.
func _emergencia(t: float, duracion: float) -> float:
	var ciclo: float = duracion / 2.0
	var fase: float = TAU * 560.0 * t - 200.0 * ciclo * sin(TAU * t / ciclo)
	return (sin(fase) + 0.35 * sin(fase * 2.0) + 0.2 * sin(fase * 3.0)) * 0.42
