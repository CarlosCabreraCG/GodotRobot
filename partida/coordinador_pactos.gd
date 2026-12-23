extends Node
## Une Pactos con la partida. El anfitrion envia cada aviso solo a su destinatario; las
## demas instancias, incluida la suya si no es miembro, nunca llegan a saber del pacto.

const _FASES: Array[Tipos.FaseRonda] = [
	Tipos.FaseRonda.INFILTRACION, Tipos.FaseRonda.PERSECUCION, Tipos.FaseRonda.EMERGENCIA]
## El anfitrion ve a los clientes con retraso.
const _TOLERANCIA_CLIENTE: float = 0.75

var partida: Partida

## Solo cambia en el anfitrion.
var _reglas: Pactos = Pactos.new()


func _ready() -> void:
	if Red.es_anfitrion():
		_reglas.aviso.connect(func(para_id: int, nombre: StringName, datos: Dictionary) -> void:
			if partida.jugadores.has(para_id):
				Red.enviar_evento_a(para_id, nombre, datos))


# --- Anfitrion ---

func companero(id: int) -> int:
	return _reglas.companero(id)


## Aturdido solo se puede romper.
func pactar(jugador: Jugador, fase: Tipos.FaseRonda) -> void:
	if fase not in _FASES or (jugador.aturdido and companero(jugador.id_jugador) == Tipos.NADIE):
		return
	var distancias: Dictionary[int, float] = {}
	for otro: Jugador in partida.jugadores.values():
		var distancia: float = otro.posicion_confirmada().distance_to(jugador.posicion_confirmada())
		var remoto: bool = not otro.es_local or not jugador.es_local
		if otro != jugador and distancia <= Valores.DISTANCIA_PACTO + (_TOLERANCIA_CLIENTE if remoto else 0.0):
			distancias[otro.id_jugador] = distancia
	var cercanos: Array[int] = distancias.keys()
	cercanos.sort_custom(func(a: int, b: int) -> bool: return distancias[a] < distancias[b])
	_reglas.pactar(jugador.id_jugador, cercanos, partida.jugadores.size())


func avanzar(delta: float) -> void:
	_reglas.avanzar(delta)


func retirar_jugador(id: int) -> void:
	var quedan: int = partida.jugadores.size() - int(partida.jugadores.has(id))
	_reglas.retirar_jugador(id, quedan)


func al_cambiar_fase(nueva: Tipos.FaseRonda) -> void:
	if nueva == Tipos.FaseRonda.SALA:
		_reglas.reiniciar()
	elif nueva not in _FASES:
		_reglas.acabar_ronda()


# --- Instancia del miembro ---

## Devuelve false si el evento no es de un pacto.
func recibir(nombre: StringName, datos: Dictionary) -> bool:
	match nombre:
		Pactos.PROPUESTO:
			Eventos.pacto_propuesto.emit(datos["de"], datos["a"], datos["duracion"])
		Pactos.CERRADA:
			Eventos.pacto_propuesta_cerrada.emit(datos["de"], datos["a"])
		Pactos.HECHO:
			Eventos.pacto_hecho.emit(datos["companero"])
		Pactos.TERMINADO:
			Eventos.pacto_terminado.emit(datos["companero"], datos["fin"], datos["autor"])
		Pactos.BLOQUEADO:
			Eventos.pacto_bloqueado.emit(datos["companero"], datos["duracion"])
		_:
			return false
	return true
