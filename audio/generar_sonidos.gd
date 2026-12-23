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
	_guardar("propuesta", 0.55, _propuesta)
	_guardar("pacto_hecho", 0.9, _pacto_hecho)
	_guardar("traicion", 1.7, _traicion)
	_guardar("escaneo", 1.1, _escaneo)
	_guardar("puerta", 0.8, _puerta)
	_guardar("cinta", 0.9, _cinta)
	_guardar("vapor", 1.6, _vapor)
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


## Dos notas suaves que quedan en el aire, como una pregunta al oido.
func _propuesta(t: float, _duracion: float) -> float:
	return _nota(t, 494.0, 0.0, 9.0) * 0.4 + _nota(t, 740.0, 0.16, 7.0) * 0.45


## Apreton de manos: golpe blando y acorde calido.
func _pacto_hecho(t: float, _duracion: float) -> float:
	var palmada: float = randf_range(-1.0, 1.0) * exp(-60.0 * t) * 0.4
	return palmada + (_nota(t, 392.0, 0.08, 4.0) + _nota(t, 494.0, 0.16, 4.0)
			+ _nota(t, 587.0, 0.24, 4.0) + _nota(t, 784.0, 0.24, 5.0)) * 0.27


## Papel que se rasga y trombon burlon que se hunde: "cua, cua, cuaaa".
func _traicion(t: float, _duracion: float) -> float:
	if t < 0.3:
		var tirones: float = 0.55 + 0.45 * signf(sin(TAU * 38.0 * t))
		return randf_range(-1.0, 1.0) * tirones * minf(1.0, t / 0.05) * 0.55
	var toque: int = mini(int((t - 0.3) / 0.28), 2)
	var en_toque: float = t - 0.3 - toque * 0.28
	var base: float = [311.0, 277.0, 247.0][toque]
	# La ultima nota cae y tiembla.
	var fase: float = TAU * base * en_toque
	if toque == 2:
		fase += -TAU * 30.0 * en_toque * en_toque + 1.6 * sin(TAU * 6.0 * en_toque)
	var suma: float = 0.0
	for armonico: int in range(1, 7):
		suma += sin(fase * armonico) / armonico
	var caida: float = exp(-(1.6 if toque == 2 else 5.0) * en_toque)
	return suma * 0.42 * caida * minf(1.0, en_toque / 0.02)


## Pulso de sonar con dos ecos.
func _escaneo(t: float, _duracion: float) -> float:
	var suma: float = 0.0
	for eco: int in 3:
		var desde: float = t - eco * 0.28
		if desde > 0.0:
			suma += sin(TAU * (1250.0 * desde - 250.0 * desde * desde)) * exp(-9.0 * desde) \
					* minf(1.0, desde / 0.004) * [0.6, 0.25, 0.1][eco]
	return suma


## Persiana de chapa que baja y golpea el suelo.
func _puerta(t: float, _duracion: float) -> float:
	if t < 0.35:
		var lama: float = fmod(t, 0.045)
		return (randf_range(-0.5, 0.5) + sin(TAU * 330.0 * lama) * 0.5) * exp(-60.0 * lama)
	var final: float = t - 0.35
	return (sin(TAU * 62.0 * final) * 0.8 + sin(TAU * 187.0 * final) * 0.35) * exp(-9.0 * final) \
			+ randf_range(-1.0, 1.0) * exp(-50.0 * final) * 0.4


## Motor que frena y arranca al reves.
func _cinta(t: float, duracion: float) -> float:
	var medio: float = duracion * 0.45
	var fase: float = TAU * (190.0 * t - 130.0 * t * t / medio * 0.5)
	if t > medio:
		var desde: float = t - medio
		fase = TAU * (60.0 * desde + 150.0 * desde * desde)
	var suma: float = 0.0
	for armonico: int in [1, 2, 3, 5]:
		suma += sin(fase * armonico) / armonico
	return suma * 0.4 * (0.75 + 0.25 * sin(TAU * 14.0 * t)) * minf(1.0, (duracion - t) / 0.2)


## Escape de vapor: soplido que se apaga, con un silbido al principio.
func _vapor(t: float, duracion: float) -> float:
	var fuerza: float = minf(1.0, t / 0.03) * pow(1.0 - t / duracion, 1.3)
	return (randf_range(-1.0, 1.0) * 0.45 + sin(TAU * 2100.0 * t) * 0.12 * exp(-4.0 * t)) * fuerza


func _nota(t: float, frecuencia: float, inicio: float, caida: float) -> float:
	var desde: float = t - inicio
	if desde <= 0.0:
		return 0.0
	return (sin(TAU * frecuencia * desde) + 0.25 * sin(TAU * frecuencia * 2.0 * desde)) \
			* exp(-caida * desde) * minf(1.0, desde / 0.006)
