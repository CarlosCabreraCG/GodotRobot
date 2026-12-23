extends "res://pruebas/red/caso_red.gd"
## Quien puede entrar y que ocurre cuando alguien se corta, con hasta 4 jugadores.

const EMPEZADA: String = "La partida ya ha empezado"
const LIMITE_CORTE: float = 8.0
const TIRON: float = 4.0

var _listos: Array[int] = []
var _salieron: Array[int] = []

func _init() -> void:
	limite_segundos = 45.0

func antes() -> void:
	super()
	_red.jugador_listo.connect(_al_estar_listo)
	_red.jugador_salio.connect(_al_salir)

func despues() -> void:
	_red.jugador_listo.disconnect(_al_estar_listo)
	_red.jugador_salio.disconnect(_al_salir)
	await super()

func _al_estar_listo(id: int) -> void:
	_listos.append(id)

func _al_salir(id: int) -> void:
	_salieron.append(id)

## Este proceso es el anfitrion y espera a que esten listos tantos clientes.
func _abrir(clientes: int) -> bool:
	igual(_red.crear_partida(_puerto), OK, "crear la partida")
	_red.avisar_listo()
	for i: int in clientes:
		_lanzar(["--unirse=127.0.0.1", "--listo=0"])
	return comprobar(await esperar_hasta(func() -> bool: return _listos.size() == clientes + 1, ARRANQUE),
		"no entran los %d clientes: %s" % [clientes, _listos])

## Trafico como el de una partida mientras se espera.
func _jugar_hasta(condicion: Callable, segundos: float) -> bool:
	var ultimo: Array[int] = [0]
	return await esperar_hasta(func() -> bool:
		if Time.get_ticks_msec() - ultimo[0] >= 1000.0 / Valores.ENVIOS_POR_SEGUNDO:
			ultimo[0] = Time.get_ticks_msec()
			_red.difundir_evento(&"nada", {})
			_red.enviar_estado_robot({"p": Vector3.ZERO})
		return condicion.call(), segundos)

func _nunca() -> bool:
	return false

## Byte "en curso" de la respuesta del anfitrion a una pregunta de busqueda.
func _en_curso_anunciado() -> int:
	var enlace: PacketPeerUDP = PacketPeerUDP.new()
	enlace.bind(0, "127.0.0.1")
	enlace.set_dest_address("127.0.0.1", _puerto_busqueda)
	var pregunta: PackedByteArray = "GRB?".to_ascii_buffer()
	pregunta.resize(24)
	enlace.put_packet(pregunta)
	if not await esperar_hasta(func() -> bool: return enlace.get_available_packet_count() > 0, 2.0):
		return -1
	return enlace.get_packet().decode_u8(20)

func prueba_entradas_cerradas() -> void:
	if not await _abrir(1):
		return
	igual(await _en_curso_anunciado(), 0, "se anuncia abierta")
	# Uno que aun esta cargando cuando se cierra la entrada.
	_lanzar(["--unirse=127.0.0.1", "--listo=1.5"])
	if not comprobar(await _espera_anotado(1, "iniciada", ARRANQUE) != "", "el segundo es aceptado"):
		return
	_red.permitir_entradas(false)
	igual(await _en_curso_anunciado(), 1, "se anuncia en curso")
	_lanzar(["--unirse=127.0.0.1", "--listo=0"])
	igual(await _espera_anotado(1, "terminada", 5.0), EMPEZADA, "quien estaba cargando sale con el motivo")
	igual(await _espera_anotado(2, "fallida", ARRANQUE), EMPEZADA, "quien intenta entrar")
	comprobar(_anotado(2, "tardo").to_int() < 3000, "el rechazo tarda %s ms" % _anotado(2, "tardo"))
	igual(_anotado(2, "iniciada"), "", "el rechazado no llega a entrar")
	igual(_anotado(0, "terminada"), "", "el jugador que estaba listo sigue")
	igual(_listos.size(), 2, "nadie nuevo mientras esta cerrada")
	igual(_salieron.size(), 0, "no se anuncia la salida de quien nunca estuvo")
	_red.permitir_entradas(true)
	igual(await _en_curso_anunciado(), 0, "se vuelve a anunciar abierta")
	_lanzar(["--unirse=127.0.0.1", "--listo=0"])
	comprobar(await esperar_hasta(func() -> bool: return _listos.size() == 3, ARRANQUE), "al reabrir se puede entrar")

func prueba_partida_nueva_admite_entradas() -> void:
	igual(_red.crear_partida(_puerto), OK, "crear la partida")
	_red.permitir_entradas(false)
	_red.salir()
	igual(await _reabrir(), 0, "la partida nueva empieza abierta")

func _reabrir() -> int:
	igual(_red.crear_partida(_puerto), OK, "crear otra partida")
	return await _en_curso_anunciado()

func prueba_tirones_no_expulsan() -> void:
	if not await _abrir(3):
		return
	_red.enviar_evento_a(_listos[1], &"tiron", {"segundos": TIRON})
	_red.enviar_evento_a(_listos[2], &"tiron", {"segundos": TIRON})
	await _jugar_hasta(_nunca, TIRON + 1.5)
	igual(_salieron.size(), 0, "tiron de dos clientes")
	OS.delay_msec(int(TIRON * 1000.0))
	await _jugar_hasta(_nunca, 1.5)
	igual(_salieron.size(), 0, "tiron del anfitrion")
	for i: int in 3:
		igual(_anotado(i, "terminada"), "", "el cliente %d sigue dentro" % i)
	var tirones: int = 0
	for i: int in 3:
		tirones += 1 if _anotado(i, "tiron") == "hecho" else 0
	igual(tirones, 2, "los clientes se congelaron de verdad")

func prueba_varios_clientes_cortados() -> void:
	if not await _abrir(3):
		return
	var inicio: int = Time.get_ticks_msec()
	OS.kill(_pids[0])
	OS.kill(_pids[1])
	comprobar(await _jugar_hasta(func() -> bool: return _salieron.size() == 2, LIMITE_CORTE),
		"se detectan los dos cortes en %.0f s: %s" % [LIMITE_CORTE, _salieron])
	print("       cortes de clientes detectados en %d ms" % (Time.get_ticks_msec() - inicio))
	await _jugar_hasta(_nunca, 0.5)
	igual(_salieron.size(), 2, "el tercero sigue")
	igual(_anotado(2, "terminada"), "", "el tercero sigue dentro")
	_lanzar(["--unirse=127.0.0.1", "--listo=0"])
	comprobar(await _jugar_hasta(func() -> bool: return _listos.size() == 5, ARRANQUE), "su plaza queda libre")

func prueba_anfitrion_cortado() -> void:
	_lanzar(["--anfitrion", "--listo=0"])
	for i: int in 2:
		_lanzar(["--unirse=127.0.0.1", "--listo=0"])
	var fin: int = Time.get_ticks_msec() + int(ARRANQUE * 1000.0)
	while _iniciadas == 0 and Time.get_ticks_msec() < fin and not cancelado:
		_red.unirse("127.0.0.1", _puerto)
		await esperar_hasta(func() -> bool: return _iniciadas > 0 or _fallida != "", 9.0)
	_red.avisar_listo()
	for i: int in [1, 2]:
		comprobar(await _espera_anotado(i, "iniciada", ARRANQUE) != "", "entra el cliente %d" % i)
	await esperar(0.5)
	var inicio: int = Time.get_ticks_msec()
	OS.kill(_pids[0])
	comprobar(await esperar_hasta(func() -> bool:
		_red.enviar_estado_jugador({"p": Vector3.ZERO})
		return _terminada != "", LIMITE_CORTE), "no se detecta que el anfitrion se ha cortado")
	print("       corte del anfitrion detectado en %d ms" % (Time.get_ticks_msec() - inicio))
	for i: int in [1, 2]:
		var resto: float = LIMITE_CORTE - (Time.get_ticks_msec() - inicio) / 1000.0
		comprobar((await _espera_anotado(i, "terminada", resto)).contains("anfitrión"),
			"el cliente %d recibe un motivo claro" % i)
