extends "res://pruebas/caso.gd"
## Reglas de la ronda (DISENO.md 2, 6 y 7; CONTRATO.md "Ronda (F2.1)").

const F = Tipos.FaseRonda
const Fin = Tipos.FinRonda
const NADIE: int = Tipos.NADIE
const TODAS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8]

var r: Ronda
## Lo emitido, en orden: [senal, datos...].
var emitido: Array = []

func antes() -> void:
	r = Ronda.new()
	r.azar.seed = 7
	r.fase_cambiada.connect(func(fase: F, ronda: int) -> void: emitido.append(["fase", fase, ronda]))
	r.tiempo_cambiado.connect(func(segundo: int) -> void: emitido.append(["tiempo", segundo]))
	r.palancas_cambiadas.connect(func() -> void: emitido.append(["palancas", r.ocupantes.duplicate()]))
	r.salidas_cambiadas.connect(func() -> void: emitido.append(["salidas", r.salidas.size()]))
	r.escape_iniciado.connect(func(id: int, numero: int, duracion: float) -> void:
		emitido.append(["escape", id, numero, duracion]))
	r.escape_cancelado.connect(func() -> void: emitido.append(["cancelado"]))
	r.ronda_terminada.connect(func(fin: Fin, id: int, ganados: Dictionary, totales: Dictionary) -> void:
		emitido.append(["fin", fin, id, ganados, totales]))
	r.partida_acabada.connect(func(orden: Array[int], totales: Dictionary) -> void:
		emitido.append(["acabada", orden, totales]))

## Las senales guardan una referencia a este caso.
func despues() -> void:
	r = null

func _vistos(senal: String) -> Array:
	return emitido.filter(func(dato: Array) -> bool: return dato[0] == senal)

func _ids(cuantos: int) -> Array[int]:
	var ids: Array[int] = []
	ids.assign(range(1, cuantos + 1))
	return ids

func _infiltrar(cuantos: int = 2) -> void:
	r.empezar(_ids(cuantos), TODAS)
	r.avanzar(Valores.DURACION_PREPARACION)

func _abrir() -> void:
	r.usar_palanca(1, 0)
	r.usar_palanca(2, 1)
	r.avanzar(Valores.DURACION_PALANCAS)

func _perseguir(cuantos: int = 2) -> void:
	_infiltrar(cuantos)
	_abrir()

func _salida_de(id: int) -> int:
	for salida: Dictionary in r.salidas:
		if salida["dueno_id"] == id:
			return salida["numero"]
	return Ronda.SIN_SALIDA

func _escapar(id: int) -> void:
	# Un paso para empezar la cuenta y otro para agotarla.
	r.avanzar(0.01, id, _salida_de(id), true)
	r.avanzar(Valores.DURACION_ESCAPE, id, _salida_de(id), true)

func prueba_sala_es_libre() -> void:
	igual(r.fase, F.SALA, "fase inicial")
	igual(r.ronda, 0, "ronda en la sala")
	igual(r.permite_robot() and r.permite_golpe(), true, "juego libre")
	r.avanzar(1000.0, 1, 1, true)
	igual(emitido, [], "en la sala no pasa nada")
	igual(r.usar_palanca(1, 0), false, "palanca en la sala")
	igual(r.volver_a_sala(), false, "ya esta en la sala")

func prueba_empezar_exige_jugadores_y_sala() -> void:
	igual(r.empezar(_ids(1), TODAS), false, "un jugador")
	igual(r.fase, F.SALA, "sigue en la sala")
	igual(r.empezar(_ids(2), TODAS), true, "dos jugadores")
	igual(r.empezar(_ids(2), TODAS), false, "ya empezada")
	igual(r.puntos, {1: 0, 2: 0}, "puntos a cero")

func prueba_recorrido_completo() -> void:
	for ronda: int in range(1, Valores.RONDAS + 1):
		if ronda == 1:
			r.empezar(_ids(2), TODAS)
		igual([r.fase, r.ronda], [F.PREPARACION, ronda], "ronda %d" % ronda)
		r.avanzar(Valores.DURACION_PREPARACION - 0.05)
		igual(r.fase, F.PREPARACION, "aun preparando")
		r.avanzar(0.05)
		igual(r.fase, F.INFILTRACION, "infiltracion")
		_abrir()
		igual(r.fase, F.PERSECUCION, "persecucion")
		_escapar(1)
		igual(r.fase, F.RESULTADO, "resultado")
		r.avanzar(Valores.DURACION_RESULTADO)
	igual([r.fase, r.ronda], [F.FINAL, Valores.RONDAS], "final")
	igual(_vistos("acabada"), [["acabada", [1, 2] as Array[int], {1: 12, 2: 0}]], "clasificacion")
	igual(r.salidas.size(), 0, "sin salidas en el final")
	r.avanzar(1000.0)
	igual(r.fase, F.FINAL, "el final espera al anfitrion")
	igual(r.volver_a_sala(), true, "volver a la sala")
	igual([r.fase, r.ronda, r.puntos], [F.SALA, 0, {}], "sala limpia")
	igual(r.empezar(_ids(2), TODAS), true, "se puede jugar otra")

func prueba_un_avance_largo_no_se_come_fases() -> void:
	r.empezar(_ids(2), TODAS)
	r.avanzar(Valores.DURACION_PREPARACION + 10.0)
	igual(r.fase, F.INFILTRACION, "fase")
	comprobar(absf(r.tiempo - 10.0) < 0.11, "tiempo %.3f" % r.tiempo)

func prueba_tiempo_una_vez_por_segundo() -> void:
	_infiltrar()
	for i: int in 180:
		r.avanzar(1.0 / 60.0)
	igual(_vistos("tiempo"), [["tiempo", 0], ["tiempo", 1], ["tiempo", 2], ["tiempo", 3]], "segundos")

func prueba_que_se_permite_en_cada_fase() -> void:
	r.empezar(_ids(2), TODAS)
	igual([r.permite_robot(), r.permite_golpe()], [false, false], "preparacion")
	r.avanzar(Valores.DURACION_PREPARACION)
	igual([r.permite_robot(), r.permite_golpe()], [false, true], "infiltracion")
	_abrir()
	igual([r.permite_robot(), r.permite_golpe()], [true, true], "persecucion")
	r.avanzar(Valores.TIEMPO_EMERGENCIA)
	igual([r.fase, r.permite_robot(), r.permite_golpe()], [F.EMERGENCIA, true, true], "emergencia")
	_escapar(1)
	igual([r.permite_robot(), r.permite_golpe()], [false, false], "resultado")

func prueba_palancas() -> void:
	_infiltrar(3)
	igual(r.usar_palanca(1, 0), true, "primera")
	r.avanzar(10.0)
	igual(r.fase, F.INFILTRACION, "una sola no abre")
	igual(r.usar_palanca(1, 1), false, "nadie usa las dos")
	igual(r.usar_palanca(2, 0), false, "ocupada")
	igual(r.usar_palanca(2, 2), false, "no existe")
	igual(r.usar_palanca(2, -1), false, "ninguna cerca")
	igual(r.usar_palanca(9, 1), false, "no juega")
	igual(r.usar_palanca(2, 1), true, "segunda")
	r.avanzar(Valores.DURACION_PALANCAS - 0.1)
	igual(r.soltar_palanca(2), true, "suelta")
	igual(r.soltar_palanca(2), false, "ya soltada")
	r.usar_palanca(3, 1)
	r.avanzar(Valores.DURACION_PALANCAS - 0.1)
	igual(r.fase, F.INFILTRACION, "soltar reinicia la cuenta")
	r.avanzar(0.1)
	igual(r.fase, F.PERSECUCION, "abierta")
	igual(r.ocupantes, [NADIE, NADIE] as Array[int], "palancas libres al abrir")

func prueba_reparto_sin_repetir() -> void:
	for jugadores: int in [2, 3, 4]:
		for semilla: int in 50:
			antes()
			r.azar.seed = semilla
			r.empezar(_ids(jugadores), TODAS)
			var numeros: Dictionary = {}
			var por_dueno: Dictionary = {}
			for salida: Dictionary in r.salidas:
				numeros[salida["numero"]] = true
				por_dueno[salida["dueno_id"]] = por_dueno.get(salida["dueno_id"], 0) + 1
				comprobar(TODAS.has(salida["numero"]) and not salida["para_todos"], "salida %s" % salida)
			igual(numeros.size(), jugadores * Valores.SALIDAS_POR_JUGADOR, "distintas con %d" % jugadores)
			igual(por_dueno.values().count(Valores.SALIDAS_POR_JUGADOR), jugadores, "dos por jugador")

func prueba_reparto_cambia_en_cada_ronda() -> void:
	_perseguir(4)
	var primero: Array = r.salidas.duplicate(true)
	_escapar(1)
	r.avanzar(Valores.DURACION_RESULTADO)
	igual(r.ronda, 2, "segunda ronda")
	comprobar(r.salidas != primero, "el reparto es nuevo")

func prueba_escape() -> void:
	_perseguir()
	var numero: int = _salida_de(1)
	r.avanzar(0.1, 1, numero, true)
	igual(_vistos("escape"), [["escape", 1, numero, Valores.DURACION_ESCAPE]], "empieza sola")
	r.avanzar(Valores.DURACION_ESCAPE - 0.1, 1, numero, true)
	igual(r.fase, F.PERSECUCION, "aun no")
	r.avanzar(0.1, 1, numero, true)
	igual(_vistos("fin"), [["fin", Fin.ESCAPE, 1, {1: 4, 2: 0}, {1: 4, 2: 0}]], "escapa")
	igual(_vistos("cancelado"), [], "sin cancelar")

func prueba_escape_se_detiene_si_no_responde() -> void:
	_perseguir()
	var numero: int = _salida_de(1)
	r.avanzar(1.0, 1, numero, true, false)
	igual(_vistos("escape"), [], "sin respuesta no empieza")
	r.avanzar(0.1, 1, numero, true)
	r.avanzar(3.0, 1, numero, true)
	var queda: float = r.escape_restante
	r.avanzar(Valores.TIEMPO_FINAL_FORZADO, 1, numero, true, false)
	igual([r.escape_id, r.escape_restante, _vistos("cancelado").size(), _vistos("fin").size()], [1, queda, 0, 0],
		"detenida, sin cancelar ni forzar el final")
	r.avanzar(0.1, 1, numero, true)
	igual(_vistos("escape")[-1], ["escape", 1, numero, queda], "sigue con lo que quedaba")
	igual(_vistos("escape").size(), 2, "se anuncia una vez al reanudar")
	r.avanzar(queda - 0.1, 1, numero, true)
	igual(_vistos("fin").map(func(d: Array) -> Array: return d.slice(1, 3)), [[Fin.ESCAPE, 1]], "escapa")

func prueba_cuenta_detenida_se_cancela_al_perder_el_robot() -> void:
	_perseguir()
	r.avanzar(1.0, 1, _salida_de(1), true)
	r.avanzar(1.0, 1, _salida_de(1), true, false)
	r.avanzar(0.1, NADIE, Ronda.SIN_SALIDA, false, false)
	igual([r.escape_id, _vistos("cancelado").size()], [NADIE, 1], "se lo quitan")

func prueba_escape_con_complice() -> void:
	_perseguir(3)
	var numero: int = _salida_de(1)
	r.avanzar(0.1, 1, numero, true, true, 2)
	igual(_vistos("escape"), [["escape", 1, numero, Valores.DURACION_ESCAPE_PACTO]], "cuenta corta")
	r.avanzar(Valores.DURACION_ESCAPE_PACTO, 1, numero, true, true, 2)
	igual(_vistos("fin")[0].slice(1, 4), [Fin.ESCAPE, 1, {1: 3, 2: 2, 3: 0}], "puntos de los dos")

func prueba_el_complice_llega_y_se_va() -> void:
	_perseguir(3)
	var numero: int = _salida_de(1)
	r.avanzar(0.1, 1, numero, true)
	r.avanzar(1.0, 1, numero, true)
	var solo: float = r.escape_restante
	r.avanzar(0.1, 1, numero, true, true, 2)
	igual(_vistos("escape").size(), 2, "se repite al llegar")
	comprobar(absf(_vistos("escape")[1][3] - (solo - 2.0)) < 0.001, "se conserva lo transcurrido: %s" % [_vistos("escape")])
	r.avanzar(0.5, 1, numero, true, true, 2)
	var con_el: float = r.escape_restante
	r.avanzar(0.1, 1, numero, true)
	comprobar(absf(_vistos("escape")[2][3] - (con_el + 2.0)) < 0.001, "al irse vuelve a 5 s")
	igual(_vistos("cancelado"), [], "sin cancelarse")
	r.avanzar(5.0, 1, numero, true)
	igual(_vistos("fin")[0].slice(1, 4), [Fin.ESCAPE, 1, {1: 4, 2: 0, 3: 0}], "sin complice al terminar, 4 y 0")

func prueba_complice_que_llega_tarde_acaba_la_cuenta() -> void:
	_perseguir(3)
	var numero: int = _salida_de(1)
	r.avanzar(0.1, 1, numero, true)
	r.avanzar(4.0, 1, numero, true)
	r.avanzar(0.05, 1, numero, true, true, 2)
	igual(_vistos("escape").size(), 1, "sin anunciar una cuenta negativa")
	igual(_vistos("fin")[0].slice(1, 4), [Fin.ESCAPE, 1, {1: 3, 2: 2, 3: 0}], "ya llevaba mas de 3 s")

func prueba_escape_exige_las_condiciones() -> void:
	_perseguir()
	r.avanzar(1.0, 1, _salida_de(2), true)
	r.avanzar(1.0, 1, Ronda.SIN_SALIDA, true)
	r.avanzar(1.0, 1, _salida_de(1), false)
	r.avanzar(1.0, NADIE, _salida_de(1), true)
	igual(_vistos("escape"), [], "ninguna basta")

func prueba_escape_se_reinicia() -> void:
	_perseguir()
	var numero: int = _salida_de(1)
	r.avanzar(4.5, 1, numero, true)
	r.avanzar(0.1, 1, numero, false)
	igual(_vistos("cancelado").size(), 1, "cancelado")
	r.avanzar(4.5, 1, numero, true)
	igual(r.fase, F.PERSECUCION, "la cuenta vuelve a empezar")
	r.avanzar(0.6, 1, numero, true)
	igual(r.fase, F.RESULTADO, "y termina")

func prueba_cambio_de_poseedor_cancela() -> void:
	_perseguir()
	r.avanzar(Valores.TIEMPO_EMERGENCIA)
	var numero: int = _salida_de(1)
	r.avanzar(4.0, 1, numero, true)
	r.avanzar(0.05, 2, numero, true)
	igual([_vistos("cancelado").size(), r.escape_id], [1, 2], "empieza la del otro")
	igual(r.escape_restante, Valores.DURACION_ESCAPE, "entera")

func prueba_emergencia_abre_todas() -> void:
	_perseguir()
	igual(r.salida_vale(1, _salida_de(2)), false, "antes no vale la ajena")
	r.avanzar(Valores.TIEMPO_EMERGENCIA - r.tiempo - 0.05)
	igual(r.fase, F.PERSECUCION, "justo antes")
	r.avanzar(0.05)
	igual(r.fase, F.EMERGENCIA, "minuto 8")
	igual(r.salida_vale(1, _salida_de(2)), true, "ahora si")
	var apagadas: Array = TODAS.filter(func(n: int) -> bool: return not r.salida_vale(1, n))
	igual(apagadas.size(), 4, "las inactivas siguen sin valer")

func prueba_boveda_abierta_despues_del_minuto_8() -> void:
	_infiltrar()
	r.avanzar(Valores.TIEMPO_EMERGENCIA + 5.0)
	igual(r.fase, F.INFILTRACION, "la boveda sigue cerrada")
	emitido.clear()
	_abrir()
	igual(_vistos("fase"), [["fase", F.PERSECUCION, 1], ["fase", F.EMERGENCIA, 1]], "pasa por las dos")

func prueba_final_forzado() -> void:
	for poseedor: int in [2, NADIE]:
		antes()
		emitido.clear()
		_perseguir()
		r.avanzar(Valores.TIEMPO_FINAL_FORZADO - r.tiempo - 0.05, poseedor)
		igual(r.fase, F.EMERGENCIA, "justo antes")
		r.avanzar(0.05, poseedor)
		var gana: int = Valores.PUNTOS_FINAL_FORZADO if poseedor == 2 else 0
		var fin: Fin = Fin.FORZADO_CON_POSEEDOR if poseedor == 2 else Fin.FORZADO_SIN_POSEEDOR
		igual(_vistos("fin"), [["fin", fin, poseedor, {1: 0, 2: gana}, {1: 0, 2: gana}]], "minuto 10")

func prueba_final_forzado_con_la_boveda_cerrada() -> void:
	_infiltrar()
	r.avanzar(Valores.TIEMPO_FINAL_FORZADO)
	igual(_vistos("fin"), [["fin", Fin.FORZADO_SIN_POSEEDOR, NADIE, {1: 0, 2: 0}, {1: 0, 2: 0}]], "nadie puntua")

func prueba_cuenta_en_marcha_al_minuto_10() -> void:
	for termina: bool in [true, false]:
		antes()
		emitido.clear()
		_perseguir()
		var numero: int = _salida_de(1)
		r.avanzar(Valores.TIEMPO_FINAL_FORZADO - r.tiempo - 2.0, 1)
		r.avanzar(4.0, 1, numero, true)
		igual(r.fase, F.EMERGENCIA, "se respeta pasado el limite")
		r.avanzar(1.2, 1, numero, termina)
		igual(r.fase, F.RESULTADO, "acaba")
		igual(_vistos("fin")[0][1], Fin.ESCAPE if termina else Fin.FORZADO_CON_POSEEDOR, "motivo")
		igual(_vistos("cancelado").size(), 0 if termina else 1, "cancelaciones")
		igual(_vistos("escape").size(), 1, "tras el limite no empieza otra")

func prueba_empates_y_orden() -> void:
	r.empezar(_ids(4), TODAS)
	for ganador: int in [3, 2, NADIE]:
		r.avanzar(Valores.DURACION_PREPARACION)
		_abrir()
		if ganador == NADIE:
			r.avanzar(Valores.TIEMPO_FINAL_FORZADO)
		else:
			_escapar(ganador)
		r.avanzar(Valores.DURACION_RESULTADO)
	igual(_vistos("acabada"), [["acabada", [2, 3, 1, 4] as Array[int], {1: 0, 2: 4, 3: 4, 4: 0}]], "empate")

func prueba_baja_conserva_a_los_demas() -> void:
	_perseguir(3)
	_escapar(2)
	r.avanzar(Valores.DURACION_RESULTADO)
	r.avanzar(Valores.DURACION_PREPARACION)
	r.usar_palanca(1, 0)
	r.retirar_jugador(1)
	igual(r.ocupantes, [NADIE, NADIE] as Array[int], "suelta la palanca")
	igual(r.puntos, {2: 4, 3: 0}, "puntos de los demas")
	igual(r.salidas.size(), 4, "sus salidas se apagan")
	igual(_salida_de(1), Ronda.SIN_SALIDA, "ninguna suya")
	igual(r.fase, F.INFILTRACION, "la ronda sigue")
	r.retirar_jugador(9)
	igual(r.puntos.size(), 2, "un desconocido no cambia nada")

func prueba_baja_durante_su_escape() -> void:
	_perseguir(3)
	r.avanzar(3.0, 1, _salida_de(1), true)
	r.retirar_jugador(1)
	igual([_vistos("cancelado").size(), r.escape_id, r.fase], [1, NADIE, F.PERSECUCION], "cancelado")

func prueba_con_uno_solo_vuelve_a_la_sala() -> void:
	for fase: F in [F.PREPARACION, F.INFILTRACION, F.PERSECUCION, F.EMERGENCIA, F.RESULTADO, F.FINAL]:
		antes()
		r.empezar(_ids(2), TODAS)
		if fase != F.PREPARACION:
			r.avanzar(Valores.DURACION_PREPARACION)
		if fase not in [F.PREPARACION, F.INFILTRACION]:
			_abrir()
		if fase == F.EMERGENCIA:
			r.avanzar(Valores.TIEMPO_EMERGENCIA)
		if fase == F.RESULTADO:
			_escapar(1)
		if fase == F.FINAL:
			for ronda: int in Valores.RONDAS:
				if ronda > 0:
					r.avanzar(Valores.DURACION_PREPARACION)
					_abrir()
				_escapar(1)
				r.avanzar(Valores.DURACION_RESULTADO)
		igual(r.fase, fase, "preparado")
		r.retirar_jugador(2)
		igual([r.fase, r.ronda, r.salidas.size(), r.puntos.size()], [F.SALA, 0, 0, 0], "desde %s" % F.find_key(fase))
