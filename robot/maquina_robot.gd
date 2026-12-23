class_name MaquinaRobot
extends RefCounted
## Reglas de estado del robot (DISENO.md 3 y 4), sin nodos ni red.
## Todo cambio de estado pasa por _cambiar().

signal estado_cambiado(anterior: Tipos.EstadoRobot, nuevo: Tipos.EstadoRobot)
signal llamada_resuelta(llamador_id: int, resultado: Tipos.ResultadoLlamada)

const _TRANSICIONES: Dictionary = {
	Tipos.EstadoRobot.BOVEDA: [Tipos.EstadoRobot.ESPERA],
	Tipos.EstadoRobot.ESPERA: [
		Tipos.EstadoRobot.SIGUIENDO, Tipos.EstadoRobot.LLAMADO, Tipos.EstadoRobot.APAGADO,
		Tipos.EstadoRobot.CARGADO, Tipos.EstadoRobot.CONFUNDIDO],
	Tipos.EstadoRobot.SIGUIENDO: [
		Tipos.EstadoRobot.ESPERA, Tipos.EstadoRobot.LLAMADO, Tipos.EstadoRobot.APAGADO,
		Tipos.EstadoRobot.CARGADO, Tipos.EstadoRobot.CONFUNDIDO],
	Tipos.EstadoRobot.LLAMADO: [
		Tipos.EstadoRobot.ESPERA, Tipos.EstadoRobot.SIGUIENDO, Tipos.EstadoRobot.APAGADO,
		Tipos.EstadoRobot.CARGADO, Tipos.EstadoRobot.CONFUNDIDO],
	# A ESPERA solo por devolver_a_espera() o retirar_jugador().
	Tipos.EstadoRobot.APAGADO: [
		Tipos.EstadoRobot.ESPERA, Tipos.EstadoRobot.SIGUIENDO, Tipos.EstadoRobot.CARGADO],
	Tipos.EstadoRobot.CARGADO: [Tipos.EstadoRobot.ESPERA, Tipos.EstadoRobot.APAGADO],
	Tipos.EstadoRobot.CONFUNDIDO: [Tipos.EstadoRobot.ESPERA],
}
## Tolerancia de redondeo al sumar muchos pasos de tiempo.
const _EPSILON: float = 0.0001

var estado: Tipos.EstadoRobot = Tipos.EstadoRobot.BOVEDA
var poseedor_id: int = Tipos.NADIE
var llamador_id: int = Tipos.NADIE

## id del llamador -> segundos que faltan.
var _avisos: Dictionary = {}
## Lo que queda de LLAMADO o CONFUNDIDO; infinito en los demas estados.
var _tiempo_estado: float = INF


func abrir_boveda() -> bool:
	if estado != Tipos.EstadoRobot.BOVEDA:
		return false
	return _cambiar(Tipos.EstadoRobot.ESPERA)


func reclamar(id: int) -> bool:
	if id == Tipos.NADIE:
		return false
	if estado != Tipos.EstadoRobot.ESPERA and estado != Tipos.EstadoRobot.APAGADO:
		return false
	return _cambiar(Tipos.EstadoRobot.SIGUIENDO, id)


func apagar() -> bool:
	if not encendido():
		return false
	return _cambiar(Tipos.EstadoRobot.APAGADO)


func cargar(id: int) -> bool:
	if id == Tipos.NADIE:
		return false
	return _cambiar(Tipos.EstadoRobot.CARGADO, id)


func soltar(id: int) -> bool:
	if estado != Tipos.EstadoRobot.CARGADO or poseedor_id != id:
		return false
	return _cambiar(Tipos.EstadoRobot.APAGADO)


func iniciar_llamada(id: int) -> bool:
	if id == Tipos.NADIE or estado == Tipos.EstadoRobot.BOVEDA:
		return false
	if id == poseedor_id or id == llamador_id or _avisos.has(id):
		return false
	if estado == Tipos.EstadoRobot.LLAMADO:
		_confundir([llamador_id, id])
		return true
	_avisos[id] = Valores.DURACION_AVISO_LLAMADA
	_comprobar_solape()
	return true


func golpear_robot() -> bool:
	if estado != Tipos.EstadoRobot.SIGUIENDO and estado != Tipos.EstadoRobot.LLAMADO:
		return false
	return _cambiar(Tipos.EstadoRobot.CONFUNDIDO)


## Golpear al cargador tiene el mismo efecto que obligarle a soltar.
func golpear_jugador(id: int) -> bool:
	return soltar(id)


func llegar_a_llamador() -> bool:
	if estado != Tipos.EstadoRobot.LLAMADO:
		return false
	return _cambiar(Tipos.EstadoRobot.SIGUIENDO, llamador_id)


func perder_seguimiento() -> bool:
	if estado != Tipos.EstadoRobot.SIGUIENDO:
		return false
	return _cambiar(Tipos.EstadoRobot.ESPERA)


func retirar_jugador(id: int) -> void:
	if id == Tipos.NADIE:
		return
	_avisos.erase(id)
	if poseedor_id == id or llamador_id == id:
		_cambiar(Tipos.EstadoRobot.ESPERA)


## El robot cayo fuera del mapa y vuelve a su aparicion.
func devolver_a_espera() -> bool:
	if estado == Tipos.EstadoRobot.BOVEDA:
		return false
	return _cambiar(Tipos.EstadoRobot.ESPERA)


## Nueva ronda: vuelve a la boveda desde cualquier estado.
func encerrar() -> void:
	descartar_avisos()
	if estado != Tipos.EstadoRobot.BOVEDA:
		_cambiar(Tipos.EstadoRobot.BOVEDA, Tipos.NADIE, Tipos.NADIE, true)


## Sin emitir llamada_resuelta, como al irse el llamador.
func descartar_avisos() -> void:
	_avisos.clear()


## Procesa los vencimientos en orden cronologico, aunque delta abarque varios.
func avanzar(delta: float) -> void:
	var restante: float = maxf(delta, 0.0)
	while true:
		var paso: float = minf(restante, _tiempo_estado)
		for falta: float in _avisos.values():
			paso = minf(paso, falta)
		paso = maxf(paso, 0.0)
		restante -= paso
		_tiempo_estado -= paso
		for id: int in _avisos:
			_avisos[id] -= paso
		if not _procesar_vencimiento() and restante <= 0.0:
			return


## Copia en un cliente el estado confirmado por el anfitrion.
func sincronizar(nuevo: Tipos.EstadoRobot, poseedor: int, llamador: int) -> void:
	_cambiar(nuevo, poseedor, llamador, true)


## Se puede apagar.
func encendido() -> bool:
	return estado in [
		Tipos.EstadoRobot.ESPERA, Tipos.EstadoRobot.SIGUIENDO, Tipos.EstadoRobot.LLAMADO]


## Avisos en curso: id del llamador -> segundos que faltan.
func obtener_avisos() -> Dictionary:
	return _avisos.duplicate()


func _procesar_vencimiento() -> bool:
	if _tiempo_estado <= _EPSILON:
		return _cambiar(Tipos.EstadoRobot.ESPERA)
	for id: int in _avisos:
		if _avisos[id] <= _EPSILON:
			_avisos.erase(id)
			_resolver_aviso(id)
			return true
	return false


func _resolver_aviso(id: int) -> void:
	var obedece: bool = (
		estado == Tipos.EstadoRobot.ESPERA or estado == Tipos.EstadoRobot.SIGUIENDO)
	if obedece and id != poseedor_id:
		_cambiar(Tipos.EstadoRobot.LLAMADO, Tipos.NADIE, id)
		llamada_resuelta.emit(id, Tipos.ResultadoLlamada.EXITO)
	else:
		llamada_resuelta.emit(id, Tipos.ResultadoLlamada.FALLIDA)


func _comprobar_solape() -> void:
	if _avisos.size() < 2:
		return
	if estado == Tipos.EstadoRobot.ESPERA or estado == Tipos.EstadoRobot.SIGUIENDO:
		_confundir(_avisos.keys())


func _confundir(llamadores: Array) -> void:
	_avisos.clear()
	_cambiar(Tipos.EstadoRobot.CONFUNDIDO)
	for id: int in llamadores:
		llamada_resuelta.emit(id, Tipos.ResultadoLlamada.CONFUSION)


## Unico punto que cambia el estado. "forzar" es para sincronizar clientes y encerrar().
func _cambiar(
		nuevo: Tipos.EstadoRobot, poseedor: int = Tipos.NADIE,
		llamador: int = Tipos.NADIE, forzar: bool = false) -> bool:
	if not forzar and nuevo not in _TRANSICIONES[estado]:
		return false
	var anterior: Tipos.EstadoRobot = estado
	estado = nuevo
	poseedor_id = poseedor
	llamador_id = llamador
	match nuevo:
		Tipos.EstadoRobot.LLAMADO:
			_tiempo_estado = Valores.DURACION_LLAMADA_MAXIMA
		Tipos.EstadoRobot.CONFUNDIDO:
			_tiempo_estado = Valores.DURACION_CONFUSION
		_:
			_tiempo_estado = INF
	estado_cambiado.emit(anterior, nuevo)
	# Dos avisos abiertos con el robot apagado chocan en cuanto vuelve a obedecer.
	_comprobar_solape()
	return true
