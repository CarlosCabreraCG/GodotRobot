class_name Pactos
extends RefCounted
## Reglas de los pactos (DISENO.md 5), sin nodos ni red. Solo las usa el anfitrion.
##
## Son secretos: cada aviso lleva a quien va dirigido y nadie mas debe recibirlo.

## "nombre" y "datos" son un evento de red para "para_id", siempre uno de los implicados.
signal aviso(para_id: int, nombre: StringName, datos: Dictionary)

const PROPUESTO: StringName = &"pacto_propuesto"
const CERRADA: StringName = &"pacto_propuesta_cerrada"
const HECHO: StringName = &"pacto_hecho"
const TERMINADO: StringName = &"pacto_terminado"
const BLOQUEADO: StringName = &"pacto_bloqueado"
const _EPSILON: float = 0.0001

## id -> id, en los dos sentidos.
var _companeros: Dictionary[int, int] = {}
## Quien propone -> {"a": int, "restante": float, "oculta": bool}. Una por jugador.
## "oculta": quien la recibio ya no la ve, porque pacto con otro, pero quien la hizo no debe notarlo.
var _propuestas: Dictionary[int, Dictionary] = {}
## Vector2i(id menor, id mayor) -> segundos.
var _bloqueos: Dictionary[Vector2i, float] = {}


## El companero de pacto, o Tipos.NADIE.
func companero(id: int) -> int:
	return _companeros.get(id, Tipos.NADIE)


## Un solo boton: rompe, acepta o propone, por ese orden. "cercanos", del mas proximo al
## mas lejano. "jugadores" son los que hay en la partida. Romper se puede siempre.
func pactar(id: int, cercanos: Array[int], jugadores: int) -> bool:
	if _companeros.has(id):
		_terminar(id, Tipos.FinPacto.ROTO, id)
		return true
	if jugadores < Valores.JUGADORES_PACTO:
		return false
	for otro: int in cercanos:
		if _propuestas.has(otro) and _propuestas[otro]["a"] == id and not _propuestas[otro]["oculta"]:
			_unir(otro, id)
			return true
	var bloqueado: int = Tipos.NADIE
	for otro: int in cercanos:
		if otro == id or _companeros.has(otro):
			continue
		if _bloqueos.has(_par(id, otro)):
			bloqueado = otro if bloqueado == Tipos.NADIE else bloqueado
			continue
		return _proponer(id, otro)
	if bloqueado != Tipos.NADIE:
		aviso.emit(id, BLOQUEADO, {"companero": bloqueado, "duracion": _bloqueos[_par(id, bloqueado)]})
	return false


func avanzar(delta: float) -> void:
	for de: int in _propuestas.keys():
		_propuestas[de]["restante"] -= delta
		if _propuestas[de]["restante"] <= _EPSILON:
			_cerrar(de)
	for par: Vector2i in _bloqueos.keys():
		_bloqueos[par] -= delta
		if _bloqueos[par] <= _EPSILON:
			_bloqueos.erase(par)


## "quedan" son los jugadores que siguen: con muy pocos no puede haber pactos.
func retirar_jugador(id: int, quedan: int) -> void:
	if _companeros.has(id):
		_terminar(id, Tipos.FinPacto.BAJA)
	if quedan < Valores.JUGADORES_PACTO:
		_acabar_todos(Tipos.FinPacto.BAJA)
	for de: int in _propuestas.keys():
		if de == id or _propuestas[de]["a"] == id:
			_cerrar(de)
	for par: Vector2i in _bloqueos.keys():
		if par.x == id or par.y == id:
			_bloqueos.erase(par)


## Las esperas para repetir pacto continuan en la ronda siguiente.
func acabar_ronda() -> void:
	_acabar_todos(Tipos.FinPacto.FIN_RONDA)


## De vuelta en la sala no queda nada.
func reiniciar() -> void:
	acabar_ronda()
	_bloqueos.clear()


func _acabar_todos(fin: Tipos.FinPacto) -> void:
	for de: int in _propuestas.keys():
		_cerrar(de)
	for id: int in _companeros.keys():
		if _companeros.has(id):
			_terminar(id, fin)


func _proponer(id: int, otro: int) -> bool:
	if _propuestas.has(id):
		if _propuestas[id]["a"] == otro:
			return false
		_cerrar(id)
	_propuestas[id] = {"a": otro, "restante": Valores.DURACION_PROPUESTA, "oculta": false}
	for para: int in [id, otro]:
		aviso.emit(para, PROPUESTO, {"de": id, "a": otro, "duracion": Valores.DURACION_PROPUESTA})
	return true


func _cerrar(de: int) -> void:
	var propuesta: Dictionary = _propuestas[de]
	_propuestas.erase(de)
	aviso.emit(de, CERRADA, {"de": de, "a": propuesta["a"]})
	if not propuesta["oculta"]:
		aviso.emit(propuesta["a"], CERRADA, {"de": de, "a": propuesta["a"]})


func _unir(uno: int, otro: int) -> void:
	for de: int in _propuestas.keys():
		var propuesta: Dictionary = _propuestas[de]
		if de == uno or de == otro:
			_cerrar(de)
		elif not propuesta["oculta"] and (propuesta["a"] == uno or propuesta["a"] == otro):
			# Quien la hizo vera que caduca a su hora: cerrarsela ahora delataria el pacto.
			propuesta["oculta"] = true
			aviso.emit(propuesta["a"], CERRADA, {"de": de, "a": propuesta["a"]})
	_companeros[uno] = otro
	_companeros[otro] = uno
	aviso.emit(uno, HECHO, {"companero": otro})
	aviso.emit(otro, HECHO, {"companero": uno})


func _terminar(id: int, fin: Tipos.FinPacto, autor: int = Tipos.NADIE) -> void:
	var otro: int = _companeros[id]
	_companeros.erase(id)
	_companeros.erase(otro)
	for par: Vector2i in [Vector2i(id, otro), Vector2i(otro, id)]:
		aviso.emit(par.x, TERMINADO, {"companero": par.y, "fin": fin, "autor": autor})
	if fin == Tipos.FinPacto.ROTO:
		_bloqueos[_par(id, otro)] = Valores.ESPERA_REPETIR_PACTO
		for par: Vector2i in [Vector2i(id, otro), Vector2i(otro, id)]:
			aviso.emit(par.x, BLOQUEADO, {"companero": par.y, "duracion": Valores.ESPERA_REPETIR_PACTO})


func _par(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))
