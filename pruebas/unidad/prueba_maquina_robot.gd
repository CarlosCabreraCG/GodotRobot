extends "res://pruebas/caso.gd"
## Reglas de DISENO.md 3 y 4 e interfaz de MaquinaRobot en CONTRATO.md.

const E = Tipos.EstadoRobot
const R = Tipos.ResultadoLlamada
const NADIE: int = Tipos.NADIE
## Jugadores con papel fijo en los estados preparados por _en.
const DUENO: int = 1
const LLAMADOR: int = 2
const TERCERO: int = 3
const CUARTO: int = 4
const POCO: float = 0.01

var m: MaquinaRobot
var cambios: Array = []
var resueltas: Array = []

func despues() -> void:
	# Las senales de la maquina apuntan a este objeto: sin esto se retendrian mutuamente.
	m = null

func _nombre(estado: int) -> String:
	return E.find_key(estado)

## Deja la maquina recien puesta en un estado, usando solo metodos del contrato.
func _en(estado: E) -> void:
	m = MaquinaRobot.new()
	if estado != E.BOVEDA:
		m.abrir_boveda()
	match estado:
		E.SIGUIENDO:
			m.reclamar(DUENO)
		E.LLAMADO:
			m.iniciar_llamada(LLAMADOR)
			m.avanzar(Valores.DURACION_AVISO_LLAMADA + POCO)
		E.APAGADO:
			m.apagar()
		E.CARGADO:
			m.cargar(DUENO)
		E.CONFUNDIDO:
			m.reclamar(DUENO)
			m.golpear_robot()
	igual(m.estado, estado, "preparar " + _nombre(estado))
	cambios.clear()
	resueltas.clear()
	m.estado_cambiado.connect(_al_cambiar)
	m.llamada_resuelta.connect(func(id: int, resultado: R) -> void: resueltas.append([id, resultado]))

func _al_cambiar(anterior: E, nuevo: E) -> void:
	cambios.append([anterior, nuevo])
	igual(m.estado, nuevo, "estado visible al emitir la senal")
	_invariantes("durante la senal")

func _invariantes(cuando: String) -> void:
	igual(m.poseedor_id != NADIE, m.estado in [E.SIGUIENDO, E.CARGADO],
		"solo hay poseedor en SIGUIENDO y CARGADO (%s, %s)" % [_nombre(m.estado), cuando])
	igual(m.llamador_id != NADIE, m.estado == E.LLAMADO,
		"solo hay llamador en LLAMADO (%s, %s)" % [_nombre(m.estado), cuando])

func _situacion(estado: E, poseedor: int, llamador: int, mensaje: String) -> void:
	igual(_nombre(m.estado), _nombre(estado), mensaje + ", estado")
	igual(m.poseedor_id, poseedor, mensaje + ", poseedor")
	igual(m.llamador_id, llamador, mensaje + ", llamador")

## Prueba un metodo en los siete estados. "validos" asocia origen con [destino, poseedor, llamador];
## en los demas debe devolver false sin cambiar nada ni emitir senales.
func _tabla(nombre: String, accion: Callable, validos: Dictionary) -> void:
	for origen: E in E.values():
		_en(origen)
		var antes_de: Array = [m.estado, m.poseedor_id, m.llamador_id]
		var devuelto: Variant = accion.call()
		var texto: String = "%s en %s" % [nombre, _nombre(origen)]
		if validos.has(origen):
			var esperado: Array = validos[origen]
			igual(devuelto, true, texto)
			_situacion(esperado[0], esperado[1], esperado[2], texto)
			igual(cambios, [[origen, esperado[0]]], texto + ", senales")
		else:
			igual(devuelto, false, texto)
			_situacion(antes_de[0], antes_de[1], antes_de[2], texto)
			igual(cambios, [], texto + ", senales")

func _avisar(id: int) -> void:
	igual(m.iniciar_llamada(id), true, "aviso de %d aceptado" % id)

func _vencer_aviso() -> void:
	m.avanzar(Valores.DURACION_AVISO_LLAMADA + POCO)

## Las resoluciones simultaneas no tienen orden definido en el contrato.
func _resueltas_son(esperadas: Array, mensaje: String) -> void:
	var reales: Array = resueltas.duplicate()
	reales.sort()
	esperadas.sort()
	igual(reales, esperadas, mensaje)

# --- Transiciones por metodo y estado ---

func prueba_estado_inicial() -> void:
	m = MaquinaRobot.new()
	_situacion(E.BOVEDA, NADIE, NADIE, "inicial")

func prueba_abrir_boveda() -> void:
	_tabla("abrir_boveda", func() -> bool: return m.abrir_boveda(),
		{E.BOVEDA: [E.ESPERA, NADIE, NADIE]})

func prueba_reclamar() -> void:
	_tabla("reclamar", func() -> bool: return m.reclamar(TERCERO), {
		E.ESPERA: [E.SIGUIENDO, TERCERO, NADIE],
		E.APAGADO: [E.SIGUIENDO, TERCERO, NADIE],
	})

func prueba_reclamar_primero_gana() -> void:
	_en(E.ESPERA)
	igual(m.reclamar(DUENO), true, "primero")
	igual(m.reclamar(TERCERO), false, "segundo")
	_situacion(E.SIGUIENDO, DUENO, NADIE, "tras dos reclamaciones")

func prueba_apagar() -> void:
	_tabla("apagar", func() -> bool: return m.apagar(), {
		E.ESPERA: [E.APAGADO, NADIE, NADIE],
		E.SIGUIENDO: [E.APAGADO, NADIE, NADIE],
		E.LLAMADO: [E.APAGADO, NADIE, NADIE],
	})

func prueba_cargar_un_rival() -> void:
	_tabla("cargar por un tercero", func() -> bool: return m.cargar(TERCERO), {
		E.ESPERA: [E.CARGADO, TERCERO, NADIE],
		E.SIGUIENDO: [E.CARGADO, TERCERO, NADIE],
		E.LLAMADO: [E.CARGADO, TERCERO, NADIE],
		E.APAGADO: [E.CARGADO, TERCERO, NADIE],
	})

func prueba_cargar_el_poseedor() -> void:
	_en(E.SIGUIENDO)
	igual(m.cargar(DUENO), true, "cargar el robot propio")
	_situacion(E.CARGADO, DUENO, NADIE, "cargar el robot propio")
	igual(m.cargar(DUENO), false, "cargarlo otra vez")

func prueba_soltar() -> void:
	_tabla("soltar por el cargador", func() -> bool: return m.soltar(DUENO),
		{E.CARGADO: [E.APAGADO, NADIE, NADIE]})
	_tabla("soltar por otro", func() -> bool: return m.soltar(TERCERO), {})

func prueba_golpear_robot() -> void:
	_tabla("golpear_robot", func() -> bool: return m.golpear_robot(), {
		E.SIGUIENDO: [E.CONFUNDIDO, NADIE, NADIE],
		E.LLAMADO: [E.CONFUNDIDO, NADIE, NADIE],
	})

func prueba_golpear_jugador() -> void:
	_tabla("golpear al cargador", func() -> bool: return m.golpear_jugador(DUENO),
		{E.CARGADO: [E.APAGADO, NADIE, NADIE]})
	_tabla("golpear a otro", func() -> bool: return m.golpear_jugador(TERCERO), {})

func prueba_llegar_a_llamador() -> void:
	_tabla("llegar_a_llamador", func() -> bool: return m.llegar_a_llamador(),
		{E.LLAMADO: [E.SIGUIENDO, LLAMADOR, NADIE]})

func prueba_perder_seguimiento() -> void:
	_tabla("perder_seguimiento", func() -> bool: return m.perder_seguimiento(),
		{E.SIGUIENDO: [E.ESPERA, NADIE, NADIE]})

func prueba_iniciar_llamada_solo_abre_aviso() -> void:
	for origen: E in [E.ESPERA, E.SIGUIENDO, E.APAGADO, E.CARGADO, E.CONFUNDIDO]:
		_en(origen)
		var poseedor: int = m.poseedor_id
		var texto: String = "aviso en " + _nombre(origen)
		igual(m.iniciar_llamada(TERCERO), true, texto)
		_situacion(origen, poseedor, NADIE, texto)
		igual(cambios, [], texto + ", senales")
		igual(resueltas, [], texto + ", resoluciones")

func prueba_iniciar_llamada_rechazada() -> void:
	_en(E.BOVEDA)
	igual(m.iniciar_llamada(TERCERO), false, "nadie llama en la boveda")
	for origen: E in [E.SIGUIENDO, E.CARGADO]:
		_en(origen)
		igual(m.iniciar_llamada(DUENO), false, "el poseedor no llama en " + _nombre(origen))
	_en(E.LLAMADO)
	igual(m.iniciar_llamada(LLAMADOR), false, "el llamador actual no repite")
	_situacion(E.LLAMADO, NADIE, LLAMADOR, "tras repetir")
	_en(E.ESPERA)
	_avisar(TERCERO)
	igual(m.iniciar_llamada(TERCERO), false, "un solo aviso por jugador")
	_situacion(E.ESPERA, NADIE, NADIE, "el aviso repetido no confunde")
	igual(resueltas, [], "el aviso repetido no resuelve nada")

# --- Una llamada ---

func prueba_llamada_con_exito() -> void:
	for origen: E in [E.ESPERA, E.SIGUIENDO]:
		_en(origen)
		var poseedor: int = m.poseedor_id
		var texto: String = "llamada desde " + _nombre(origen)
		_avisar(LLAMADOR)
		m.avanzar(Valores.DURACION_AVISO_LLAMADA - POCO)
		_situacion(origen, poseedor, NADIE, texto + " antes de vencer")
		igual(resueltas, [], texto + " antes de vencer")
		m.avanzar(POCO * 2.0)
		_situacion(E.LLAMADO, NADIE, LLAMADOR, texto)
		igual(resueltas, [[LLAMADOR, R.EXITO]], texto)
		igual(cambios, [[origen, E.LLAMADO]], texto)
		m.llegar_a_llamador()
		_situacion(E.SIGUIENDO, LLAMADOR, NADIE, texto + " al llegar")

func prueba_llamada_fallida_por_estado() -> void:
	for origen: E in [E.APAGADO, E.CARGADO, E.CONFUNDIDO]:
		_en(origen)
		var poseedor: int = m.poseedor_id
		_avisar(TERCERO)
		_vencer_aviso()
		var texto: String = "llamada en " + _nombre(origen)
		_situacion(origen, poseedor, NADIE, texto)
		igual(resueltas, [[TERCERO, R.FALLIDA]], texto)

func prueba_apagar_durante_el_aviso() -> void:
	_en(E.SIGUIENDO)
	_avisar(LLAMADOR)
	m.avanzar(1.0)
	igual(m.apagar(), true, "apagar durante el aviso")
	igual(resueltas, [], "el aviso sigue abierto")
	_vencer_aviso()
	_situacion(E.APAGADO, NADIE, NADIE, "tras el aviso")
	igual(resueltas, [[LLAMADOR, R.FALLIDA]], "resultado")

func prueba_cargar_durante_el_aviso() -> void:
	_en(E.SIGUIENDO)
	_avisar(LLAMADOR)
	igual(m.cargar(DUENO), true, "cargar durante el aviso")
	_vencer_aviso()
	_situacion(E.CARGADO, DUENO, NADIE, "tras el aviso")
	igual(resueltas, [[LLAMADOR, R.FALLIDA]], "resultado")

func prueba_apagar_y_reclamar_durante_el_aviso() -> void:
	# Lo que cuenta es el estado al terminar el aviso.
	_en(E.SIGUIENDO)
	_avisar(LLAMADOR)
	m.apagar()
	m.reclamar(DUENO)
	_vencer_aviso()
	_situacion(E.LLAMADO, NADIE, LLAMADOR, "robot encendido otra vez")
	igual(resueltas, [[LLAMADOR, R.EXITO]], "resultado")

func prueba_golpear_robot_durante_el_aviso() -> void:
	_en(E.SIGUIENDO)
	_avisar(LLAMADOR)
	igual(m.golpear_robot(), true, "golpe durante el aviso")
	_vencer_aviso()
	_situacion(E.CONFUNDIDO, NADIE, NADIE, "tras el aviso")
	igual(resueltas, [[LLAMADOR, R.FALLIDA]], "resultado")

func prueba_llamador_reclama_durante_su_aviso() -> void:
	_en(E.ESPERA)
	_avisar(LLAMADOR)
	igual(m.reclamar(LLAMADOR), true, "el llamador reclama")
	_vencer_aviso()
	_situacion(E.SIGUIENDO, LLAMADOR, NADIE, "conserva el robot")
	igual(resueltas, [[LLAMADOR, R.FALLIDA]], "resultado")

func prueba_llamador_carga_durante_su_aviso() -> void:
	_en(E.SIGUIENDO)
	_avisar(LLAMADOR)
	igual(m.cargar(LLAMADOR), true, "el llamador carga")
	_vencer_aviso()
	_situacion(E.CARGADO, LLAMADOR, NADIE, "conserva el robot")
	igual(resueltas, [[LLAMADOR, R.FALLIDA]], "resultado")

func prueba_llamada_que_termina_despues_de_la_confusion() -> void:
	_en(E.CONFUNDIDO)
	m.avanzar(Valores.DURACION_CONFUSION - 1.0)
	_avisar(TERCERO)
	m.avanzar(1.0 + POCO)
	igual(_nombre(m.estado), "ESPERA", "termina la confusion")
	m.avanzar(Valores.DURACION_AVISO_LLAMADA - 1.0)
	_situacion(E.LLAMADO, NADIE, TERCERO, "aviso vencido en ESPERA")
	igual(resueltas, [[TERCERO, R.EXITO]], "resultado")

func prueba_puede_volver_a_llamar_tras_resolverse() -> void:
	_en(E.APAGADO)
	_avisar(TERCERO)
	_vencer_aviso()
	_avisar(TERCERO)

# --- Llamadas simultaneas ---

func prueba_avisos_solapados() -> void:
	for origen: E in [E.ESPERA, E.SIGUIENDO]:
		for separacion: float in [0.0, Valores.DURACION_AVISO_LLAMADA - POCO]:
			_en(origen)
			var texto: String = "avisos en %s separados %.2f s" % [_nombre(origen), separacion]
			_avisar(LLAMADOR)
			if separacion > 0.0:
				m.avanzar(separacion)
			_avisar(TERCERO)
			# "En cuanto hay dos avisos": se admite que se resuelva en el siguiente paso.
			m.avanzar(POCO / 10.0)
			_situacion(E.CONFUNDIDO, NADIE, NADIE, texto)
			_resueltas_son([[LLAMADOR, R.CONFUSION], [TERCERO, R.CONFUSION]], texto)
			_vencer_aviso()
			igual(resueltas.size(), 2, texto + ", no se resuelven otra vez")
			igual(cambios, [[origen, E.CONFUNDIDO]], texto + ", un solo cambio")

func prueba_avisos_seguidos_no_solapados() -> void:
	# El segundo llega cuando el robot ya esta LLAMADO.
	_en(E.SIGUIENDO)
	_avisar(LLAMADOR)
	_vencer_aviso()
	igual(m.iniciar_llamada(TERCERO), true, "segunda llamada")
	_situacion(E.CONFUNDIDO, NADIE, NADIE, "de inmediato")

func prueba_llamada_sobre_llamado() -> void:
	# DUENO ya no posee el robot, asi que tambien puede llamarlo.
	for id: int in [DUENO, TERCERO]:
		_en(E.LLAMADO)
		igual(m.iniciar_llamada(id), true, "llamada nueva")
		_situacion(E.CONFUNDIDO, NADIE, NADIE, "de inmediato, sin avanzar")
		_resueltas_son([[LLAMADOR, R.CONFUSION], [id, R.CONFUSION]], "ambas en confusion")
		_vencer_aviso()
		igual(resueltas.size(), 2, "sin avisos pendientes")
		_situacion(E.CONFUNDIDO, NADIE, NADIE, "sigue confundido")

func prueba_tres_llamadas() -> void:
	_en(E.SIGUIENDO)
	for id: int in [LLAMADOR, TERCERO, CUARTO]:
		_avisar(id)
	_vencer_aviso()
	_situacion(E.CONFUNDIDO, NADIE, NADIE, "tres llamadas")
	igual(resueltas.size(), 3, "una resolucion por llamada")
	comprobar(not resueltas.any(func(r: Array) -> bool: return r[1] == R.EXITO),
		"ninguna tiene exito: %s" % [resueltas])

func prueba_dos_avisos_con_robot_inmune() -> void:
	for origen: E in [E.APAGADO, E.CARGADO]:
		_en(origen)
		var poseedor: int = m.poseedor_id
		_avisar(LLAMADOR)
		_avisar(TERCERO)
		_vencer_aviso()
		var texto: String = "dos avisos en " + _nombre(origen)
		_situacion(origen, poseedor, NADIE, texto)
		_resueltas_son([[LLAMADOR, R.FALLIDA], [TERCERO, R.FALLIDA]], texto)

func prueba_reclamar_con_dos_avisos_abiertos() -> void:
	_en(E.APAGADO)
	_avisar(LLAMADOR)
	_avisar(TERCERO)
	igual(m.reclamar(DUENO), true, "encender con dos avisos")
	m.avanzar(POCO)
	_situacion(E.CONFUNDIDO, NADIE, NADIE, "dos avisos y robot encendido")
	_resueltas_son([[LLAMADOR, R.CONFUSION], [TERCERO, R.CONFUSION]], "resultado")

# --- Limites de tiempo ---

func prueba_llamada_maxima() -> void:
	_en(E.ESPERA)
	_avisar(LLAMADOR)
	_vencer_aviso()
	m.avanzar(Valores.DURACION_LLAMADA_MAXIMA - 0.1)
	_situacion(E.LLAMADO, NADIE, LLAMADOR, "antes del limite")
	m.avanzar(0.2)
	_situacion(E.ESPERA, NADIE, NADIE, "pasado el limite")
	_avisar(LLAMADOR)
	_vencer_aviso()
	m.avanzar(Valores.DURACION_LLAMADA_MAXIMA - 0.1)
	_situacion(E.LLAMADO, NADIE, LLAMADOR, "el limite empieza de cero en cada llamada")

func prueba_duracion_de_la_confusion() -> void:
	_en(E.CONFUNDIDO)
	for vez: int in 2:
		m.avanzar(Valores.DURACION_CONFUSION - POCO)
		_situacion(E.CONFUNDIDO, NADIE, NADIE, "antes del limite, vez %d" % vez)
		m.avanzar(POCO * 2.0)
		_situacion(E.ESPERA, NADIE, NADIE, "pasado el limite, vez %d" % vez)
		m.reclamar(DUENO)
		m.golpear_robot()

func prueba_confusion_interrumpe_el_limite_de_llamada() -> void:
	_en(E.LLAMADO)
	m.avanzar(Valores.DURACION_LLAMADA_MAXIMA - 1.0)
	m.golpear_robot()
	m.avanzar(2.0)
	_situacion(E.CONFUNDIDO, NADIE, NADIE, "la confusion dura lo suyo")

func prueba_estados_sin_limite() -> void:
	for origen: E in [E.BOVEDA, E.ESPERA, E.SIGUIENDO, E.APAGADO, E.CARGADO]:
		_en(origen)
		var poseedor: int = m.poseedor_id
		for paso: int in 600:
			m.avanzar(0.2)
		_situacion(origen, poseedor, NADIE, "120 s en " + _nombre(origen))
		igual(cambios, [], "120 s en " + _nombre(origen))

func prueba_paso_pequeno() -> void:
	_en(E.SIGUIENDO)
	_avisar(LLAMADOR)
	var pasos: int = 0
	while m.estado != E.LLAMADO and pasos < 200:
		m.avanzar(1.0 / 60.0)
		pasos += 1
	comprobar(absi(pasos - 90) <= 1, "el aviso dura 90 pasos de 1/60 s: real %d" % pasos)

# --- Jugadores que se van ---

func prueba_retirar_implicado() -> void:
	for origen: E in [E.SIGUIENDO, E.CARGADO, E.LLAMADO]:
		_en(origen)
		m.retirar_jugador(LLAMADOR if origen == E.LLAMADO else DUENO)
		_situacion(E.ESPERA, NADIE, NADIE, "se va el implicado en " + _nombre(origen))
		igual(cambios, [[origen, E.ESPERA]], "se va el implicado en " + _nombre(origen))

func prueba_retirar_ajeno() -> void:
	for origen: E in E.values():
		_en(origen)
		var antes_de: Array = [m.estado, m.poseedor_id, m.llamador_id]
		m.retirar_jugador(CUARTO)
		_situacion(antes_de[0], antes_de[1], antes_de[2], "se va un ajeno en " + _nombre(origen))
		igual(cambios, [], "se va un ajeno en " + _nombre(origen))

func prueba_retirar_anula_el_aviso() -> void:
	_en(E.SIGUIENDO)
	_avisar(LLAMADOR)
	m.retirar_jugador(LLAMADOR)
	_vencer_aviso()
	_situacion(E.SIGUIENDO, DUENO, NADIE, "el aviso anulado no actua")
	comprobar(not resueltas.has([LLAMADOR, R.EXITO]), "sin exito tras irse")
	igual(cambios, [], "sin cambios")

func prueba_retirar_un_avisador_no_confunde_al_otro() -> void:
	_en(E.SIGUIENDO)
	_avisar(LLAMADOR)
	m.retirar_jugador(LLAMADOR)
	_avisar(TERCERO)
	_vencer_aviso()
	_situacion(E.LLAMADO, NADIE, TERCERO, "la otra llamada sigue sola")

func prueba_retirar_poseedor_con_aviso_ajeno() -> void:
	_en(E.SIGUIENDO)
	_avisar(LLAMADOR)
	m.retirar_jugador(DUENO)
	_situacion(E.ESPERA, NADIE, NADIE, "se va el poseedor")
	_vencer_aviso()
	_situacion(E.LLAMADO, NADIE, LLAMADOR, "la llamada ajena continua")

func prueba_retirar_poseedor_con_aviso_propio() -> void:
	_en(E.ESPERA)
	_avisar(LLAMADOR)
	m.reclamar(LLAMADOR)
	m.retirar_jugador(LLAMADOR)
	_vencer_aviso()
	_situacion(E.ESPERA, NADIE, NADIE, "pierde el robot y su aviso")

# --- Secuencias ---

func prueba_secuencias_al_azar() -> void:
	var azar: RandomNumberGenerator = RandomNumberGenerator.new()
	azar.seed = 20
	_en(E.BOVEDA)
	var acciones: Array[Callable] = [
		func(_id: int) -> void: m.abrir_boveda(),
		func(id: int) -> void: m.reclamar(id),
		func(_id: int) -> void: m.apagar(),
		func(id: int) -> void: m.cargar(id),
		func(id: int) -> void: m.soltar(id),
		func(id: int) -> void: m.iniciar_llamada(id),
		func(id: int) -> void: m.iniciar_llamada(id),
		func(_id: int) -> void: m.golpear_robot(),
		func(id: int) -> void: m.golpear_jugador(id),
		func(_id: int) -> void: m.llegar_a_llamador(),
		func(_id: int) -> void: m.perder_seguimiento(),
		func(id: int) -> void: m.retirar_jugador(id),
		func(_id: int) -> void: m.avanzar(azar.randf_range(0.01, 2.0)),
		func(_id: int) -> void: m.avanzar(azar.randf_range(0.01, 2.0)),
	]
	for paso: int in 5000:
		acciones[azar.randi_range(0, acciones.size() - 1)].call(azar.randi_range(1, 4))
		_invariantes("paso %d" % paso)
		if not fallos.is_empty():
			return
	var previo: E = E.BOVEDA
	var visitados: Dictionary = {}
	for cambio: Array in cambios:
		if not igual(cambio[0], previo, "cada senal parte del estado anterior"):
			return
		previo = cambio[1]
		visitados[previo] = true
	igual(visitados.size(), 6, "la secuencia recorre todos los estados salvo volver a la boveda")
