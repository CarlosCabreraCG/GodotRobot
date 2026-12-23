extends "res://pruebas/red/caso_ronda.gd"
## Cuatro instancias juegan tres rondas y vuelven a la sala. Todas deben anunciar
## exactamente lo mismo y en el mismo orden.

func prueba_tres_rondas_sin_latencia() -> void:
	await _tres_rondas(0)

func prueba_tres_rondas_con_latencia() -> void:
	await _tres_rondas(100)

func _tres_rondas(latencia: int) -> void:
	if not await _abrir(3, latencia) or not await _empezar():
		return
	var uno: Instancia = _dentro[1]
	var dos: Instancia = _dentro[2]
	var tres: Instancia = _dentro[3]
	if not await _empieza_ronda(1):
		return
	if not await _abrir_boveda(uno, dos) or not await _llevar_a_salida(tres, (await _salidas_de(_ids[tres]))[0]):
		return
	if not await _fase(F.RESULTADO, "escapa cargando", Valores.DURACION_ESCAPE):
		return
	if not await _empieza_ronda(2):
		return
	if not await _abrir_boveda(_anfitrion, tres) or not await _escapar_siguiendo(uno):
		return
	if not await _empieza_ronda(3) or not await _abrir_boveda(dos, _anfitrion) or not await _cargar(tres):
		return
	await _adelantar(Valores.TIEMPO_FINAL_FORZADO)
	if not await _fase(F.FINAL, "tras la tercera ronda", Valores.DURACION_RESULTADO):
		return
	await _pedir(_anfitrion, "volver_a_sala")
	if not await _vuelven_todos_a_la_sala("fin de la partida"):
		return
	_revisar(await _mismo_historial("partida completa"), uno, dos, tres)

## Cada jugador en una aparicion distinta, robot encerrado y dos salidas para cada uno.
func _empieza_ronda(numero: int) -> bool:
	if not await _siguiente_ronda(numero):
		return false
	return await _robot(E.BOVEDA, NADIE, "ronda %d" % numero) and await _todas(func(vista: Dictionary) -> bool:
		var sitios: Array = vista["jugadores"].values()
		for i: int in sitios.size():
			for j: int in i:
				if sitios[i]["posicion"].distance_to(sitios[j]["posicion"]) < 10.0:
					return false
		var numeros: Dictionary = {}
		var por_dueno: Dictionary = {}
		for salida: Dictionary in vista["ronda"]["salidas"]:
			numeros[salida["numero"]] = true
			por_dueno[salida["dueno_id"]] = por_dueno.get(salida["dueno_id"], 0) + 1
		return vista["encerrado"] and numeros.size() == 8 and por_dueno.size() == 4 \
			and por_dueno.values().all(func(suyas: int) -> bool: return suyas == Valores.SALIDAS_POR_JUGADOR),
		"ronda %d: apariciones separadas, boveda cerrada y salidas repartidas" % numero)

func _escapar_siguiendo(instancia: Instancia) -> bool:
	if not await _colocar(instancia, "junto_al_robot", {"distancia": 1.2}):
		return false
	await _solicitar(instancia, A.RECLAMAR)
	if not await _robot(E.SIGUIENDO, _ids[instancia], "reclama"):
		return false
	var destino: Dictionary = await _pedir(instancia, "guiar", {"numero": (await _salidas_de(_ids[instancia]))[0]})
	return await _llega(instancia, destino["posicion"], "camino de la salida", 20.0) \
		and await _fase(F.RESULTADO, "escapa con el robot detras", Valores.DURACION_ESCAPE + 5.0)

func _revisar(historial: Array, uno: Instancia, dos: Instancia, tres: Instancia) -> void:
	var fases: Array = _sucesos(historial, "fase").map(func(suceso: Array) -> Array: return suceso.slice(1))
	var esperadas: Array = []
	for numero: int in [1, 2, 3]:
		for fase: F in [F.PREPARACION, F.INFILTRACION, F.PERSECUCION, F.RESULTADO]:
			esperadas.append([fase, numero])
	esperadas.insert(11, [F.EMERGENCIA, 3])
	esperadas.append_array([[F.FINAL, 3], [F.SALA, 0]])
	igual(fases, esperadas, "fases")
	var finales: Array = _sucesos(historial, "fin")
	if not igual(finales.size(), 3, "rondas terminadas"):
		return
	igual(finales[0].slice(1, 3), [Fin.ESCAPE, _ids[tres]], "primera ronda")
	igual(finales[1].slice(1, 3), [Fin.ESCAPE, _ids[uno]], "segunda ronda")
	igual(finales[2].slice(1, 3), [Fin.FORZADO_CON_POSEEDOR, _ids[tres]], "tercera ronda")
	var ultimos: Array = [ANFITRION, _ids[dos]]
	ultimos.sort()
	igual(_sucesos(historial, "acabada"), [["acabada", [_ids[tres], _ids[uno]] + ultimos,
		{ANFITRION: 0, _ids[uno]: 4, _ids[dos]: 0, _ids[tres]: 5}]], "clasificacion")
	# Con el robot detras a unos 4 m, la cuenta puede reiniciarse mientras se acerca.
	var cancelados: int = _sucesos(historial, "cancelado").size()
	igual(_sucesos(historial, "escape").size(), 2 + cancelados, "una cuenta por escape")
	var repartos: Array = _sucesos(historial, "salidas").slice(0, 2)
	comprobar(repartos[0] != repartos[1], "el reparto cambia en cada ronda")
