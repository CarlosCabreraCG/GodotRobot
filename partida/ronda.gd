class_name Ronda
extends RefCounted
## Reglas de la ronda (DISENO.md 2, 6 y 7), sin nodos ni red. Solo la usa el anfitrion.
## Partida le da el tiempo y los hechos; ella decide fases, palancas, salidas y puntos.
## Todo cambio de fase pasa por _cambiar_fase().

signal fase_cambiada(fase: Tipos.FaseRonda, ronda: int)
## Segundo entero desde que se abrio la ronda.
signal tiempo_cambiado(transcurrido: int)
signal palancas_cambiadas
signal salidas_cambiadas
## Tambien al reanudarse tras una pausa, con lo que quedaba.
## y al llegar o irse el complice, que cambia lo que dura.
signal escape_iniciado(jugador_id: int, numero: int, duracion: float)
signal escape_cancelado
signal ronda_terminada(fin: Tipos.FinRonda, protagonista_id: int, ganados: Dictionary, totales: Dictionary)
signal partida_acabada(orden: Array[int], totales: Dictionary)

const Fase = Tipos.FaseRonda
const PALANCAS: int = 2
## Ninguna salida: los numeros empiezan en 1.
const SIN_SALIDA: int = 0
const _TRANSICIONES: Dictionary = {
	Fase.SALA: [Fase.PREPARACION],
	Fase.PREPARACION: [Fase.INFILTRACION, Fase.SALA],
	Fase.INFILTRACION: [Fase.PERSECUCION, Fase.RESULTADO, Fase.SALA],
	Fase.PERSECUCION: [Fase.EMERGENCIA, Fase.RESULTADO, Fase.SALA],
	Fase.EMERGENCIA: [Fase.RESULTADO, Fase.SALA],
	Fase.RESULTADO: [Fase.PREPARACION, Fase.FINAL, Fase.SALA],
	Fase.FINAL: [Fase.SALA],
}
## Un avance largo se reparte en pasos, para que cada fase dure lo suyo.
const _PASO_MAXIMO: float = 0.1
## Tolerancia de redondeo al sumar muchos pasos de tiempo.
const _EPSILON: float = 0.0001

var fase: Fase = Fase.SALA
## De 1 a Valores.RONDAS; 0 en SALA.
var ronda: int = 0
## Segundos desde el fin de PREPARACION.
var tiempo: float = 0.0
## id -> puntos, de quienes siguen en la partida.
var puntos: Dictionary = {}
## Id de quien sostiene cada palanca, o Tipos.NADIE.
var ocupantes: Array[int] = [Tipos.NADIE, Tipos.NADIE]
## Solo las activas: {"numero": int, "dueno_id": int, "para_todos": bool}.
var salidas: Array[Dictionary] = []
var escape_id: int = Tipos.NADIE
var escape_numero: int = SIN_SALIDA
var escape_restante: float = 0.0
## Con quien pacto el que escapa, mientras este en su misma salida.
var escape_complice: int = Tipos.NADIE
var azar: RandomNumberGenerator = RandomNumberGenerator.new()

var _numeros: Array[int] = []
## Lo que falta de PREPARACION o RESULTADO.
var _restante: float = 0.0
var _tiempo_palancas: float = 0.0
var _segundo: int = -1
## La cuenta de escape esta detenida porque quien escapa no responde.
var _en_pausa: bool = false


## "numeros" son las salidas que tiene el mapa.
func empezar(ids: Array[int], numeros: Array[int]) -> bool:
	if fase != Fase.SALA or ids.size() < Valores.JUGADORES_MINIMOS:
		return false
	puntos.clear()
	for id: int in ids:
		puntos[id] = 0
	_numeros = numeros.duplicate()
	_abrir_ronda(1)
	return true


func volver_a_sala() -> bool:
	return _ir_a_sala() if fase == Fase.FINAL else false


func retirar_jugador(id: int) -> void:
	if not puntos.erase(id):
		return
	soltar_palanca(id)
	if escape_id == id:
		_cancelar_escape()
	if puntos.size() < Valores.JUGADORES_MINIMOS:
		_ir_a_sala()
		return
	var quedan: Array[Dictionary] = salidas.filter(
			func(salida: Dictionary) -> bool: return salida["dueno_id"] != id)
	if quedan.size() != salidas.size():
		salidas = quedan
		salidas_cambiadas.emit()


## Se puede actuar sobre el robot.
func permite_robot() -> bool:
	return fase in [Fase.SALA, Fase.PERSECUCION, Fase.EMERGENCIA]


func permite_golpe() -> bool:
	return permite_robot() or fase == Fase.INFILTRACION


func usar_palanca(id: int, cual: int) -> bool:
	if fase != Fase.INFILTRACION or not puntos.has(id) or cual < 0 or cual >= PALANCAS:
		return false
	if ocupantes[cual] != Tipos.NADIE or ocupantes.has(id):
		return false
	ocupantes[cual] = id
	_tiempo_palancas = 0.0
	palancas_cambiadas.emit()
	return true


func soltar_palanca(id: int) -> bool:
	var cual: int = ocupantes.find(id)
	if id == Tipos.NADIE or cual < 0:
		return false
	ocupantes[cual] = Tipos.NADIE
	_tiempo_palancas = 0.0
	palancas_cambiadas.emit()
	return true


func salida_vale(id: int, numero: int) -> bool:
	return salidas.any(func(salida: Dictionary) -> bool:
		return salida["numero"] == numero and (salida["para_todos"] or salida["dueno_id"] == id))


## Hechos de este paso: quien posee al robot, la salida en la que esta (o SIN_SALIDA)
## y si lo lleva en brazos o le sigue de cerca. Si no "responde", su cuenta de escape se
## detiene donde estaba y no empieza ninguna. "complice" es su companero de pacto, solo si
## esta en esa misma salida.
func avanzar(delta: float, poseedor: int = Tipos.NADIE, numero: int = SIN_SALIDA,
		robot_con_el: bool = false, responde: bool = true, complice: int = Tipos.NADIE) -> void:
	var falta: float = maxf(delta, 0.0)
	while falta > 0.0:
		var paso: float = minf(falta, _PASO_MAXIMO)
		falta -= paso
		_avanzar_paso(paso, poseedor, numero, robot_con_el, responde, complice)


func _avanzar_paso(paso: float, poseedor: int, numero: int, robot_con_el: bool,
		responde: bool, complice: int) -> void:
	match fase:
		Fase.PREPARACION:
			if _vence(paso):
				_cambiar_fase(Fase.INFILTRACION)
		Fase.INFILTRACION:
			_correr_tiempo(paso)
			if not ocupantes.has(Tipos.NADIE):
				_tiempo_palancas += paso
			if _tiempo_palancas >= Valores.DURACION_PALANCAS - _EPSILON:
				_soltar_palancas()
				_cambiar_fase(Fase.PERSECUCION)
				_comprobar_emergencia()
			elif _agotado():
				_terminar(Tipos.FinRonda.FORZADO_SIN_POSEEDOR, Tipos.NADIE)
		Fase.PERSECUCION, Fase.EMERGENCIA:
			_correr_tiempo(paso)
			_perseguir(paso, poseedor, numero, robot_con_el, responde, complice)
		Fase.RESULTADO:
			if _vence(paso):
				if ronda < Valores.RONDAS:
					_abrir_ronda(ronda + 1)
				else:
					_acabar()


func _perseguir(paso: float, poseedor: int, numero: int, robot_con_el: bool,
		responde: bool, complice: int) -> void:
	_comprobar_emergencia()
	var escapa: bool = poseedor != Tipos.NADIE and robot_con_el and salida_vale(poseedor, numero)
	if escape_id != Tipos.NADIE:
		if escapa and poseedor == escape_id and numero == escape_numero:
			if not responde:
				_en_pausa = true
				return
			var antes: float = _duracion_escape()
			escape_complice = complice
			# Lo ya transcurrido se conserva.
			escape_restante += _duracion_escape() - antes
			if (_en_pausa or _duracion_escape() != antes) and escape_restante > _EPSILON:
				escape_iniciado.emit(escape_id, escape_numero, escape_restante)
			_en_pausa = false
			escape_restante -= paso
			if escape_restante <= _EPSILON:
				_terminar(Tipos.FinRonda.ESCAPE, poseedor)
			return
		_cancelar_escape()
	# Agotado el tiempo solo se respeta la cuenta que ya estaba en marcha.
	if _agotado():
		_terminar(Tipos.FinRonda.FORZADO_SIN_POSEEDOR if poseedor == Tipos.NADIE
				else Tipos.FinRonda.FORZADO_CON_POSEEDOR, poseedor)
	elif escapa and responde:
		escape_id = poseedor
		escape_numero = numero
		escape_complice = complice
		escape_restante = _duracion_escape()
		escape_iniciado.emit(poseedor, numero, escape_restante)


func _duracion_escape() -> float:
	return (Valores.DURACION_ESCAPE if escape_complice == Tipos.NADIE
			else Valores.DURACION_ESCAPE_PACTO)


func _comprobar_emergencia() -> void:
	if fase != Fase.PERSECUCION or tiempo < Valores.TIEMPO_EMERGENCIA - _EPSILON:
		return
	_cambiar_fase(Fase.EMERGENCIA)
	for salida: Dictionary in salidas:
		salida["para_todos"] = true
	salidas_cambiadas.emit()


func _agotado() -> bool:
	return tiempo >= Valores.TIEMPO_FINAL_FORZADO - _EPSILON


func _vence(paso: float) -> bool:
	_restante -= paso
	return _restante <= _EPSILON


func _correr_tiempo(paso: float) -> void:
	tiempo += paso
	_anunciar_tiempo()


func _anunciar_tiempo() -> void:
	var entero: int = floori(tiempo + _EPSILON)
	if entero != _segundo:
		_segundo = entero
		tiempo_cambiado.emit(entero)


func _abrir_ronda(numero: int) -> void:
	ronda = numero
	tiempo = 0.0
	_segundo = -1
	_restante = Valores.DURACION_PREPARACION
	_soltar_palancas()
	salidas = []
	for id: int in puntos:
		_dar_salidas(id)
	_cambiar_fase(Fase.PREPARACION)
	_anunciar_tiempo()
	salidas_cambiadas.emit()


func _dar_salidas(id: int) -> void:
	var usadas: Array = salidas.map(func(salida: Dictionary) -> int: return salida["numero"])
	var libres: Array[int] = _numeros.filter(func(numero: int) -> bool: return not usadas.has(numero))
	for i: int in mini(Valores.SALIDAS_POR_JUGADOR, libres.size()):
		var numero: int = libres.pop_at(azar.randi_range(0, libres.size() - 1))
		salidas.append({"numero": numero, "dueno_id": id, "para_todos": false})


func _soltar_palancas() -> void:
	_tiempo_palancas = 0.0
	if ocupantes.count(Tipos.NADIE) < PALANCAS:
		ocupantes.fill(Tipos.NADIE)
		palancas_cambiadas.emit()


func _olvidar_escape() -> void:
	escape_id = Tipos.NADIE
	escape_numero = SIN_SALIDA
	escape_restante = 0.0
	escape_complice = Tipos.NADIE
	_en_pausa = false


func _cancelar_escape() -> void:
	if escape_id != Tipos.NADIE:
		_olvidar_escape()
		escape_cancelado.emit()


func _terminar(fin: Tipos.FinRonda, protagonista: int) -> void:
	var complice: int = escape_complice
	_olvidar_escape()
	_soltar_palancas()
	var ganados: Dictionary = {}
	for id: int in puntos:
		ganados[id] = 0
	if fin == Tipos.FinRonda.ESCAPE and complice != Tipos.NADIE:
		ganados[protagonista] = Valores.PUNTOS_PACTO_POSEEDOR
		ganados[complice] = Valores.PUNTOS_PACTO_COMPLICE
	elif fin == Tipos.FinRonda.ESCAPE:
		ganados[protagonista] = Valores.PUNTOS_ESCAPE
	elif fin == Tipos.FinRonda.FORZADO_CON_POSEEDOR:
		ganados[protagonista] = Valores.PUNTOS_FINAL_FORZADO
	for id: int in puntos:
		puntos[id] += ganados[id]
	_restante = Valores.DURACION_RESULTADO
	_cambiar_fase(Fase.RESULTADO)
	ronda_terminada.emit(fin, protagonista, ganados, puntos.duplicate())


func _acabar() -> void:
	var orden: Array[int] = []
	orden.assign(puntos.keys())
	orden.sort_custom(func(a: int, b: int) -> bool:
		return a < b if puntos[a] == puntos[b] else puntos[a] > puntos[b])
	_quitar_salidas()
	_cambiar_fase(Fase.FINAL)
	partida_acabada.emit(orden, puntos.duplicate())


func _ir_a_sala() -> bool:
	_cancelar_escape()
	_soltar_palancas()
	_quitar_salidas()
	puntos.clear()
	ronda = 0
	tiempo = 0.0
	return _cambiar_fase(Fase.SALA)


func _quitar_salidas() -> void:
	if not salidas.is_empty():
		salidas = []
		salidas_cambiadas.emit()


func _cambiar_fase(nueva: Fase) -> bool:
	if nueva not in _TRANSICIONES[fase]:
		return false
	fase = nueva
	fase_cambiada.emit(nueva, ronda)
	return true
