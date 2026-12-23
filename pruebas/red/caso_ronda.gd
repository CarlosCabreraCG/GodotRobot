extends "res://pruebas/red/caso_partida.gd"
## Base de los casos de ronda, con 2 a 4 instancias. Las acciones salen siempre de
## Red.solicitar en la instancia de cada jugador; solo se les cambia de sitio y se adelanta
## el reloj. El juego va acelerado, con pasos de fisica de la misma duracion.
##
## Para repetirlos con otro ritmo o latencia: variables de entorno RITMO y LATENCIA.

const E = Tipos.EstadoRobot
const A = Tipos.Accion
const F = Tipos.FaseRonda
const Fin = Tipos.FinRonda
const NADIE: int = Tipos.NADIE
const ANFITRION: int = 1
## Segundos reales para que todas se pongan de acuerdo, con el equipo cargado.
const MARGEN: float = 5.0

var _ritmo: float = 5.0
var _ids: Dictionary[Instancia, int] = {}
var _anfitrion: Instancia
## Las que siguen en la partida; la primera es el anfitrion.
var _dentro: Array[Instancia] = []

func antes() -> void:
	super()
	if OS.has_environment("RITMO"):
		_ritmo = OS.get_environment("RITMO").to_float()
		limite_segundos = 145.0

# --- Preparacion ---

## Anfitrion y clientes en la sala, con el historial vacio.
func _abrir(clientes: int, latencia: int) -> bool:
	if not _completo:
		return false
	_latencia = OS.get_environment("LATENCIA").to_int() if OS.has_environment("LATENCIA") else latencia
	_elegir_puertos()
	_anfitrion = _iniciar("anfitrion", ["--anfitrion"])
	return _anfitrion != null and await _entran(clientes, [_anfitrion])

func _entran(cuantos: int, nuevas: Array[Instancia] = []) -> bool:
	for i: int in cuantos:
		var nueva: Instancia = _iniciar("cliente%d" % _instancias.size(), ["--unirse=127.0.0.1"])
		if nueva == null:
			return false
		nuevas.append(nueva)
	# Arrancan a la vez: quien se adelanta al anfitrion insiste hasta que abre.
	if not await _enlazar(nuevas):
		return false
	_dentro.append_array(nuevas)
	if not await _todas(func(vista: Dictionary) -> bool: return vista["jugadores"].size() == _dentro.size(),
			"entran los %d" % _dentro.size(), 15.0):
		return false
	for nueva: Instancia in nuevas:
		_ids[nueva] = (await _pedir(nueva, "situacion"))["id"]
		await _pedir(nueva, "ritmo", {"factor": _ritmo})
	if not await _fase(F.SALA, "en la sala") or not await _robot(E.ESPERA, NADIE, "libre en la sala"):
		return false
	await esperar(0.2 + 2.0 * _latencia / 1000.0)
	for instancia: Instancia in _dentro:
		await _pedir(instancia, "limpiar")
	return true

## Hasta que se abra esa ronda. Solo se acelera al anfitrion, que es quien lleva el reloj.
func _siguiente_ronda(numero: int) -> bool:
	await _pedir(_anfitrion, "ritmo", {"factor": maxf(_ritmo, 20.0) if _ritmo > 1.0 else _ritmo})
	var abierta: bool = await _fase(F.INFILTRACION, "siguiente ronda",
		Valores.DURACION_RESULTADO + Valores.DURACION_PREPARACION, numero)
	await _pedir(_anfitrion, "ritmo", {"factor": _ritmo})
	return abierta

func _jugar(segundos: float) -> void:
	await esperar(segundos / _ritmo + 2.0 * _latencia / 1000.0)

# --- Comparaciones ---

func _texto(vista: Dictionary) -> String:
	if not vista.get("en_partida", false):
		return "fuera de la partida, fin %s" % [vista.get("fin")]
	var ronda: Dictionary = vista["ronda"]
	return "%s ronda %d, %d s, robot %s/%d en %s, escape %s, palancas %s, puntos %s, salidas %s, jugadores %s" % [
		F.find_key(ronda["fase"]), ronda["numero"], ronda["tiempo"], E.find_key(vista["estado"]),
		vista["poseedor"], vista["robot"], ronda["escape"], ronda["ocupantes"], ronda["puntos"],
		ronda["salidas"].map(func(s: Dictionary) -> Array: return [s["numero"], s["dueno_id"]]),
		vista["jugadores"]]

## Espera a que se cumpla a la vez en todas las instancias que siguen dentro.
func _todas(condicion: Callable, mensaje: String, segundos: float = MARGEN) -> bool:
	var fin: int = Time.get_ticks_msec() + int(segundos * 1000.0)
	var textos: PackedStringArray = []
	while not cancelado:
		var cumplen: int = 0
		textos.clear()
		for instancia: Instancia in _dentro:
			var vista: Dictionary = await _pedir(instancia, "situacion")
			if vista.get("en_partida", false) and condicion.call(vista):
				cumplen += 1
			textos.append("%s (%d): %s" % [instancia.nombre, _ids.get(instancia, 0), _texto(vista)])
		if cumplen == _dentro.size():
			return comprobar(true, mensaje)
		if Time.get_ticks_msec() >= fin:
			break
	return comprobar(false, "%s: no se cumple en todas en %.1f s\n%s" % [mensaje, segundos, "\n".join(textos)])

func _fase(fase: F, mensaje: String, segundos_de_juego: float = 0.0, numero: int = -1) -> bool:
	return await _todas(func(vista: Dictionary) -> bool:
		return vista["ronda"]["fase"] == fase and (numero < 0 or vista["ronda"]["numero"] == numero),
		"%s: fase %s" % [mensaje, F.find_key(fase)], segundos_de_juego / _ritmo + MARGEN)

func _robot(estado: E, poseedor: int, mensaje: String, segundos_de_juego: float = 0.0) -> bool:
	return await _todas(func(vista: Dictionary) -> bool:
		return vista["estado"] == estado and vista["poseedor"] == poseedor,
		"%s: robot %s/%d" % [mensaje, E.find_key(estado), poseedor], segundos_de_juego / _ritmo + MARGEN)

func _palancas(ocupantes: Array, mensaje: String) -> bool:
	return await _todas(func(vista: Dictionary) -> bool: return vista["ronda"]["ocupantes"] == ocupantes,
		"%s: palancas %s" % [mensaje, ocupantes])

func _escapa(id: int, mensaje: String, segundos_de_juego: float = 0.0) -> bool:
	return await _todas(func(vista: Dictionary) -> bool:
		return vista["ronda"]["escape"] == [] if id == NADIE else vista["ronda"]["escape"].has(id),
		"%s: escape de %d" % [mensaje, id], segundos_de_juego / _ritmo + MARGEN)

## Todas han anunciado lo mismo, con los mismos datos y en el mismo orden.
func _mismo_historial(mensaje: String) -> Array:
	var fin: int = Time.get_ticks_msec() + int(MARGEN * 1000.0)
	var historiales: Array = []
	while not cancelado:
		historiales.clear()
		for instancia: Instancia in _dentro:
			var sucesos: Array = (await _pedir(instancia, "historial")).get("sucesos", [])
			# El reloj sigue corriendo: sus ultimos segundos pueden estar aun en camino.
			while not sucesos.is_empty() and sucesos[-1][0] == "tiempo":
				sucesos.pop_back()
			historiales.append(sucesos)
		if historiales.all(func(uno: Array) -> bool: return uno == historiales[0]):
			comprobar(not historiales[0].is_empty(), mensaje + ": historial vacio")
			return historiales[0]
		if Time.get_ticks_msec() >= fin:
			break
	for i: int in range(1, historiales.size()):
		var otro: Array = historiales[i]
		for j: int in maxi(otro.size(), historiales[0].size()):
			var suyo: Array = otro[j] if j < otro.size() else ["nada"]
			var del_anfitrion: Array = historiales[0][j] if j < historiales[0].size() else ["nada"]
			if suyo != del_anfitrion:
				comprobar(false, "%s, suceso %d:\nanfitrion %s\n%s %s" % [mensaje, j, del_anfitrion, _dentro[i].nombre, suyo])
				break
	return historiales[0] if not historiales.is_empty() else []

func _sucesos(historial: Array, senal: String) -> Array:
	return historial.filter(func(suceso: Array) -> bool: return suceso[0] == senal)

## Segundos de juego en el anfitrion de cada suceso con ese nombre.
func _momentos(senal: String) -> Array[float]:
	var datos: Dictionary = await _pedir(_anfitrion, "historial")
	var momentos: Array[float] = []
	for i: int in datos["sucesos"].size():
		if datos["sucesos"][i][0] == senal:
			momentos.append(datos["momentos"][i])
	return momentos

# --- Acciones ---

func _solicitar(instancia: Instancia, accion: A) -> void:
	await _pedir(instancia, "solicitar", {"accion": accion})

## Coloca al jugador y espera a que todas lo vean alli.
func _colocar(instancia: Instancia, orden: String, datos: Dictionary = {}) -> bool:
	var destino: Dictionary = await _pedir(instancia, orden, datos)
	if not comprobar(destino.has("posicion"), "%s: %s" % [orden, destino.get("error", "sin respuesta")]):
		return false
	return await _llega(instancia, destino["posicion"], orden)

func _llega(instancia: Instancia, sitio: Vector3, orden: String, segundos_de_juego: float = 0.0) -> bool:
	return await _todas(func(vista: Dictionary) -> bool:
		return vista["jugadores"][_ids[instancia]]["posicion"].distance_to(sitio) < 0.4,
		"%s: %s en %s" % [orden, instancia.nombre, sitio], segundos_de_juego / _ritmo + MARGEN)

func _empezar() -> bool:
	return comprobar((await _pedir(_anfitrion, "empezar")).get("bien", false), "el anfitrion empieza")

func _adelantar(segundos: float) -> void:
	await _pedir(_anfitrion, "adelantar", {"segundos": segundos})

## Entre dos, desde la infiltracion.
func _abrir_boveda(uno: Instancia, otro: Instancia, fase: F = F.PERSECUCION) -> bool:
	if not await _colocar(uno, "a_palanca", {"cual": 0}) or not await _colocar(otro, "a_palanca", {"cual": 1}):
		return false
	await _solicitar(uno, A.PALANCA_USAR)
	await _solicitar(otro, A.PALANCA_USAR)
	return await _fase(fase, "las dos palancas abren", Valores.DURACION_PALANCAS) \
		and await _robot(E.ESPERA, NADIE, "boveda abierta")

func _cargar(instancia: Instancia) -> bool:
	if not await _colocar(instancia, "junto_al_robot", {"distancia": 1.2}):
		return false
	await _solicitar(instancia, A.CARGAR)
	return await _robot(E.CARGADO, _ids[instancia], instancia.nombre + " carga", Valores.DURACION_APAGAR)

## Las salidas activas de un jugador, en el orden anunciado.
func _salidas_de(id: int) -> Array[int]:
	var numeros: Array[int] = []
	for salida: Dictionary in (await _pedir(_anfitrion, "situacion"))["ronda"]["salidas"]:
		if salida["dueno_id"] == id:
			numeros.append(salida["numero"])
	return numeros

## Carga al robot, lo lleva a una salida y ve empezar la cuenta.
func _llevar_a_salida(instancia: Instancia, numero: int) -> bool:
	return await _cargar(instancia) and await _colocar(instancia, "a_salida", {"numero": numero}) \
		and await _empieza_a_escapar(_ids[instancia], "empieza la cuenta de " + instancia.nombre)

## Vale aunque la cuenta ya haya acabado: con el reloj acelerado puede caber entre dos consultas.
func _empieza_a_escapar(id: int, mensaje: String) -> bool:
	return await _todas(func(vista: Dictionary) -> bool: return vista["ronda"]["ultimo_escape"] == id, mensaje)

func _se_va(instancia: Instancia) -> void:
	_dentro.erase(instancia)
	await _pedir(instancia, "salir")

func _golpear(atacante: Instancia, victima: Instancia) -> bool:
	if not await _colocar(atacante, "junto_a", {"id": _ids[victima], "distancia": 1.2}):
		return false
	await _solicitar(atacante, A.GOLPEAR)
	return true

func _vuelven_todos_a_la_sala(mensaje: String) -> bool:
	return await _fase(F.SALA, mensaje) and await _robot(E.ESPERA, NADIE, mensaje) \
		and await _todas(func(vista: Dictionary) -> bool:
			return vista["ronda"]["numero"] == 0 and vista["ronda"]["salidas"].is_empty() and not vista["encerrado"],
			mensaje + ": sin salidas y con la boveda abierta")
