extends "res://pruebas/red/caso_ronda.gd"
## Interrupciones, bajas, tiempos limite y trampas dentro de una ronda, con 3 o 4 instancias.

const R = Tipos.ResultadoLlamada
const LATENCIA: int = 100

## Tres instancias en INFILTRACION.
func _abrir_ronda(clientes: int = 2, latencia: int = LATENCIA) -> bool:
	return await _abrir(clientes, latencia) and await _empezar() and await _siguiente_ronda(1)

func _puntos(esperados: Dictionary, mensaje: String) -> bool:
	return await _todas(func(vista: Dictionary) -> bool: return vista["ronda"]["puntos"] == esperados,
		"%s: puntos %s" % [mensaje, esperados])

# --- Escape interrumpido ---

func prueba_golpe_durante_el_escape() -> void:
	if not await _abrir_ronda():
		return
	var ladron: Instancia = _dentro[1]
	var rival: Instancia = _dentro[2]
	var salida: int = (await _salidas_de(_ids[ladron]))[0]
	if not await _abrir_boveda(_anfitrion, rival) \
			or not await _colocar(rival, "a_salida", {"numero": salida, "lado": 1.3}) \
			or not await _llevar_a_salida(ladron, salida):
		return
	await _solicitar(rival, A.GOLPEAR)
	if not await _escapa(NADIE, "el golpe cancela la cuenta") or not await _robot(E.APAGADO, NADIE, "lo suelta"):
		return
	await _jugar(Valores.DURACION_ESCAPE + 1.0)
	if not await _fase(F.PERSECUCION, "sin robot no se escapa") or not await _cargar(ladron):
		return
	if not await _colocar(ladron, "a_salida", {"numero": salida}):
		return
	if not await _fase(F.RESULTADO, "escapa al segundo intento", Valores.DURACION_ESCAPE):
		return
	var historial: Array = await _mismo_historial("escape golpeado")
	igual(_sucesos(historial, "cancelado").size(), 1, "una cancelacion")
	igual(_sucesos(historial, "escape").size(), 2, "dos cuentas")
	igual(_sucesos(historial, "golpe"), [["golpe", _ids[rival], _ids[ladron]]], "golpes")
	var ultima: float = (await _momentos("escape"))[-1]
	var duro: float = (await _momentos("fin"))[-1] - ultima
	comprobar(absf(duro - Valores.DURACION_ESCAPE) < 0.1, "la cuenta vuelve a empezar entera: %.2f s" % duro)

func prueba_llamada_durante_el_escape() -> void:
	if not await _abrir_ronda():
		return
	var ladron: Instancia = _dentro[1]
	var rival: Instancia = _dentro[2]
	var salida: int = (await _salidas_de(_ids[ladron]))[0]
	if not await _abrir_boveda(_anfitrion, rival) or not await _colocar(ladron, "junto_al_robot", {"distancia": 1.2}):
		return
	await _solicitar(ladron, A.RECLAMAR)
	if not await _robot(E.SIGUIENDO, _ids[ladron], "reclama"):
		return
	await _pedir(ladron, "guiar", {"numero": salida})
	if not await _escapa(_ids[ladron], "llega con el robot detras", 25.0):
		return
	await _solicitar(rival, A.LLAMAR)
	if not await _escapa(NADIE, "la llamada cancela la cuenta", Valores.DURACION_AVISO_LLAMADA):
		return
	if not await _robot(E.SIGUIENDO, _ids[rival], "se va con quien lo llamo", Valores.DURACION_LLAMADA_MAXIMA):
		return
	# En brazos es inmune: la llamada falla y la cuenta sigue. Antes, que el robot se pare.
	await _jugar(2.0)
	if not await _llevar_a_salida(ladron, salida):
		return
	await _solicitar(_anfitrion, A.LLAMAR)
	if not await _fase(F.RESULTADO, "escapa a pesar de la llamada", Valores.DURACION_ESCAPE):
		return
	var historial: Array = await _mismo_historial("escape y llamadas")
	igual(_sucesos(historial, "llamada"), [["llamada", _ids[rival], R.EXITO], ["llamada", ANFITRION, R.FALLIDA]], "llamadas")
	comprobar(historial.rfind(["cancelado"]) < historial.find(["robot", E.CARGADO, _ids[ladron]]),
		"cargando, la llamada no cancela la cuenta")
	igual(_sucesos(historial, "fin").map(func(s: Array) -> Array: return s.slice(1, 3)), [[Fin.ESCAPE, _ids[ladron]]], "final")

# --- Palancas ---

func prueba_palancas_disputadas() -> void:
	if not await _abrir_ronda():
		return
	var uno: Instancia = _dentro[1]
	var dos: Instancia = _dentro[2]
	if not await _colocar(uno, "a_palanca", {"cual": 0, "lado": -0.6}) \
			or not await _colocar(dos, "a_palanca", {"cual": 0, "lado": 0.6}):
		return
	await _solicitar(uno, A.PALANCA_USAR)
	if not await _palancas([_ids[uno], NADIE], "el primero la sostiene"):
		return
	await _solicitar(dos, A.PALANCA_USAR)
	await _solicitar(uno, A.PALANCA_USAR)
	await _solicitar(dos, A.PALANCA_DEJAR)
	await _jugar(1.0)
	await _palancas([_ids[uno], NADIE], "el segundo ni la quita ni la suelta, y nadie usa dos")
	if not await _colocar(dos, "a_palanca", {"cual": 1}):
		return
	await _solicitar(uno, A.PALANCA_DEJAR)
	await _palancas([NADIE, NADIE], "soltar")
	# Suelta antes de tiempo: la segunda vez no cuenta lo ya aguantado.
	await _solicitar(dos, A.PALANCA_USAR)
	await _palancas([NADIE, _ids[dos]], "la otra palanca")
	await _pedir(uno, "palanca_un_rato", {"segundos": Valores.DURACION_PALANCAS - 0.3})
	await _jugar(Valores.DURACION_PALANCAS + 1.0)
	if not await _palancas([NADIE, _ids[dos]], "soltada antes de tiempo") or not await _fase(F.INFILTRACION, "sigue cerrada"):
		return
	await _todas(func(vista: Dictionary) -> bool: return vista["encerrado"], "la jaula sigue cerrada")
	await _solicitar(uno, A.PALANCA_USAR)
	if not await _fase(F.PERSECUCION, "aguantada entera", Valores.DURACION_PALANCAS):
		return
	await _todas(func(vista: Dictionary) -> bool: return not vista["encerrado"], "la jaula se abre")
	var historial: Array = await _mismo_historial("palancas")
	igual(_sucesos(historial, "palancas").map(func(s: Array) -> Array: return s[1]), [
		[_ids[uno], NADIE], [NADIE, NADIE], [NADIE, _ids[dos]], [_ids[uno], _ids[dos]],
		[NADIE, _ids[dos]], [_ids[uno], _ids[dos]], [NADIE, NADIE]], "cambios de palancas")
	var agarres: Array[float] = await _momentos("palancas")
	var apertura: float = (await _momentos("fase"))[-1]
	comprobar(absf(apertura - agarres[5] - Valores.DURACION_PALANCAS) < 0.1,
		"abre a los %.2f s de tener las dos" % (apertura - agarres[5]))

# --- Bajas ---

func prueba_bajas_hasta_quedar_uno() -> void:
	if not await _abrir_ronda(3):
		return
	var sostiene: Instancia = _dentro[1]
	var ladron: Instancia = _dentro[2]
	var ultimo: Instancia = _dentro[3]
	if not await _colocar(sostiene, "a_palanca", {"cual": 0}):
		return
	await _solicitar(sostiene, A.PALANCA_USAR)
	if not await _palancas([_ids[sostiene], NADIE], "la sostiene"):
		return
	await _se_va(sostiene)
	if not await _palancas([NADIE, NADIE], "se va quien la sostenia") or not await _salidas_solo_de_presentes():
		return
	# Un punto para el ultimo, que debe conservarse cuando se vaya otro.
	if not await _abrir_boveda(_anfitrion, ladron) or not await _cargar(ultimo):
		return
	await _adelantar(Valores.TIEMPO_FINAL_FORZADO)
	if not await _siguiente_ronda(2) or not await _abrir_boveda(_anfitrion, ultimo):
		return
	if not await _llevar_a_salida(ladron, (await _salidas_de(_ids[ladron]))[0]):
		return
	await _se_va(ladron)
	if not await _escapa(NADIE, "se va durante su escape") or not await _robot(E.ESPERA, NADIE, "robot libre"):
		return
	if not await _salidas_solo_de_presentes() or not await _fase(F.PERSECUCION, "siguen dos", 0.0, 2):
		return
	if not await _llevar_a_salida(ultimo, (await _salidas_de(_ids[ultimo]))[0]):
		return
	if not await _puntos({ANFITRION: 0, _ids[ultimo]: 1 + Valores.PUNTOS_ESCAPE}, "conserva lo ganado"):
		return
	await _mismo_historial("bajas")
	if not await _siguiente_ronda(3):
		return
	await _se_va(ultimo)
	if not await _vuelven_todos_a_la_sala("queda uno"):
		return
	comprobar(not (await _pedir(_anfitrion, "empezar"))["bien"], "uno solo no puede empezar")
	if await _entran(1) and await _empezar():
		await _fase(F.PREPARACION, "con otro jugador se vuelve a jugar", 0.0, 1)

func _salidas_solo_de_presentes() -> bool:
	return await _todas(func(vista: Dictionary) -> bool:
		return vista["jugadores"].size() == _dentro.size() \
			and vista["ronda"]["salidas"].size() == _dentro.size() * Valores.SALIDAS_POR_JUGADOR \
			and vista["ronda"]["salidas"].all(func(salida: Dictionary) -> bool:
				return vista["jugadores"].has(salida["dueno_id"])), "solo quedan las salidas de los presentes")

# --- Tiempos limite ---

func prueba_emergencia_y_final_forzado() -> void:
	if not await _abrir_ronda():
		return
	var uno: Instancia = _dentro[1]
	var dos: Instancia = _dentro[2]
	# Boveda cerrada en el minuto 8: al abrirse pasa directamente a EMERGENCIA.
	await _adelantar(Valores.TIEMPO_EMERGENCIA)
	await _jugar(1.0)
	if not await _fase(F.INFILTRACION, "boveda cerrada en el minuto 8") \
			or not await _abrir_boveda(_anfitrion, dos, F.EMERGENCIA):
		return
	await _todas(func(vista: Dictionary) -> bool:
		return vista["ronda"]["salidas"].all(func(s: Dictionary) -> bool: return s["para_todos"]), "salidas para todos")
	if not await _llevar_a_salida(uno, (await _salidas_de(_ids[dos]))[0]) or not await _siguiente_ronda(2):
		return
	await _puntos({ANFITRION: 0, _ids[uno]: 4, _ids[dos]: 0}, "escape en emergencia por una ajena")
	if not await _abrir_boveda(_anfitrion, dos):
		return
	await _adelantar(Valores.TIEMPO_FINAL_FORZADO)
	if not await _siguiente_ronda(3) or not await _abrir_boveda(_anfitrion, dos):
		return
	# Una cuenta en marcha en el minuto 10 se deja terminar.
	if not await _llevar_a_salida(uno, (await _salidas_de(_ids[uno]))[1]):
		return
	await _adelantar(Valores.TIEMPO_FINAL_FORZADO - 0.5)
	if not await _fase(F.RESULTADO, "termina su cuenta", Valores.DURACION_ESCAPE, 3):
		return
	var historial: Array = await _mismo_historial("tiempos limite")
	igual(_sucesos(historial, "fin").map(func(s: Array) -> Array: return s.slice(1, 3)),
		[[Fin.ESCAPE, _ids[uno]], [Fin.FORZADO_SIN_POSEEDOR, NADIE], [Fin.ESCAPE, _ids[uno]]], "finales")
	igual(_sucesos(historial, "cancelado").size(), 0, "ninguna cuenta cancelada")

# --- Sala, admision y segunda partida ---

func prueba_segunda_partida() -> void:
	if not await _abrir(0, LATENCIA):
		return
	comprobar(not (await _pedir(_anfitrion, "empezar"))["bien"], "el anfitrion solo no puede empezar")
	if not await _entran(2):
		return
	comprobar(not (await _pedir(_dentro[1], "empezar"))["bien"], "un cliente no puede empezar")
	await _jugar(1.0)
	if not await _fase(F.SALA, "tras pedirlo un cliente") or not await _empezar():
		return
	comprobar(not (await _pedir(_anfitrion, "empezar"))["bien"], "no se empieza dos veces")
	var tarde: Instancia = _iniciar("tarde", ["--unirse=127.0.0.1"])
	for ronda: int in [1, 2, 3]:
		if not await _siguiente_ronda(ronda):
			return
		if ronda == 1:
			if not await _abrir_boveda(_anfitrion, _dentro[1]) or not await _cargar(_dentro[2]):
				return
		await _adelantar(Valores.TIEMPO_FINAL_FORZADO)
	if not await _fase(F.FINAL, "primera partida", Valores.DURACION_RESULTADO):
		return
	await _puntos({ANFITRION: 0, _ids[_dentro[1]]: 0, _ids[_dentro[2]]: 1}, "primera partida")
	if tarde != null and await _enlazar([tarde]):
		var vista: Dictionary = await _pedir(tarde, "situacion")
		igual(vista["fin"], ["conexion fallida: La partida ya ha empezado"], "quien llega tarde")
		igual(vista["en_partida"], false, "quien llega tarde no entra")
	await _pedir(_dentro[1], "volver_a_sala")
	await _jugar(1.0)
	if not await _fase(F.FINAL, "un cliente no vuelve a la sala"):
		return
	await _mismo_historial("primera partida")
	await _pedir(_anfitrion, "volver_a_sala")
	if not await _vuelven_todos_a_la_sala("fin de la primera") or not await _entran(1) or not await _empezar():
		return
	if not await _siguiente_ronda(1) or not await _abrir_boveda(_dentro[3], _dentro[2]) or not await _cargar(_dentro[1]):
		return
	await _adelantar(Valores.TIEMPO_FINAL_FORZADO)
	await _puntos({ANFITRION: 0, _ids[_dentro[1]]: 1, _ids[_dentro[2]]: 0, _ids[_dentro[3]]: 0},
		"la segunda empieza de cero")
	await _mismo_historial("segunda partida")

# --- Trampas ---

## Sin latencia: el aturdimiento dura menos que su ida y vuelta con el juego acelerado.
func prueba_trampas_con_la_boveda_cerrada() -> void:
	if not await _abrir_ronda(2, 0):
		return
	var tramposo: Instancia = _dentro[1]
	var rival: Instancia = _dentro[2]
	for caso: Array in [["lejos", 3.2], ["a traves del muro", -1.5]]:
		for cual: int in 2:
			if not await _colocar(tramposo, "a_palanca", {"cual": cual, "fuera": caso[1]}):
				return
			await _solicitar(tramposo, A.PALANCA_USAR)
			await _jugar(0.5)
			await _palancas([], "palanca %d desde %s" % [cual, caso[0]])
	for accion: A in [A.RECLAMAR, A.CARGAR, A.APAGAR, A.LLAMAR]:
		if not await _colocar(tramposo, "junto_al_robot", {"distancia": 2.2}):
			return
		await _solicitar(tramposo, accion)
	await _jugar(Valores.DURACION_AVISO_LLAMADA + 0.5)
	await _robot(E.BOVEDA, NADIE, "la boveda es inmune")
	# Golpeado, suelta la palanca; aturdido, no puede volver a cogerla.
	if not await _colocar(tramposo, "a_palanca", {"cual": 0}):
		return
	await _solicitar(tramposo, A.PALANCA_USAR)
	if not await _palancas([_ids[tramposo], NADIE], "la sostiene"):
		return
	await _pedir(tramposo, "al_ser_golpeado", {"accion": A.PALANCA_USAR})
	await _golpear(rival, tramposo)
	await _palancas([NADIE, NADIE], "el golpe la suelta")
	await _jugar(1.0)
	await _palancas([NADIE, NADIE], "aturdido no la coge")
	var historial: Array = await _mismo_historial("boveda cerrada")
	igual(_sucesos(historial, "aviso"), [], "ningun aviso de llamada")
	igual(_sucesos(historial, "golpe").size(), 1, "un golpe")
	igual(_sucesos(historial, "palancas").size(), 2, "cambios de palancas")

func prueba_trampas_con_el_robot() -> void:
	if not await _abrir_ronda(2, 0):
		return
	var tramposo: Instancia = _dentro[1]
	var rival: Instancia = _dentro[2]
	var suyas: Array[int] = await _salidas_de(_ids[tramposo])
	var ajenas: Array[int] = await _salidas_de(_ids[rival])
	var del_anfitrion: Array[int] = await _salidas_de(ANFITRION)
	if not await _abrir_boveda(_anfitrion, rival) or not await _cargar(tramposo):
		return
	var inactivas: Array = range(1, 9).filter(func(numero: int) -> bool:
		return not (suyas + ajenas + del_anfitrion).has(numero))
	igual(inactivas.size(), 2, "salidas inactivas con tres jugadores")
	for numero: int in ajenas + del_anfitrion + inactivas:
		if not await _colocar(tramposo, "a_salida", {"numero": numero}):
			return
		await _jugar(1.0)
	# En la suya, pero sin robot.
	if not await _colocar(rival, "a_salida", {"numero": ajenas[0]}):
		return
	await _jugar(1.0)
	await _escapa(NADIE, "ni ajenas, ni inactivas, ni sin robot")
	# Quien no lo lleva no puede soltarlo, ni reclamarlo, ni cargarlo de brazos de otro.
	if not await _colocar(rival, "junto_a", {"id": _ids[tramposo], "distancia": 1.2}):
		return
	for accion: A in [A.SOLTAR, A.RECLAMAR, A.APAGAR, A.CARGAR]:
		await _solicitar(rival, accion)
	await _jugar(Valores.DURACION_APAGAR + 0.5)
	await _robot(E.CARGADO, _ids[tramposo], "no se lo quitan sin golpe")
	# Aturdido no lo recoge.
	await _pedir(tramposo, "al_ser_golpeado", {"accion": A.CARGAR})
	await _golpear(rival, tramposo)
	await _robot(E.APAGADO, NADIE, "lo suelta")
	await _jugar(1.0)
	await _robot(E.APAGADO, NADIE, "aturdido no lo recoge")
	var historial: Array = await _mismo_historial("trampas con el robot")
	igual(_sucesos(historial, "escape"), [], "ninguna cuenta")
	igual(_sucesos(historial, "robot").size(), 4, "cambios del robot")
