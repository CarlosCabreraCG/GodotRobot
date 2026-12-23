class_name Recargas
extends RefCounted
## Recargas por jugador. Solo LLAMAR y GOLPEAR tienen recarga.

const _DURACIONES: Dictionary = {
	Tipos.Accion.LLAMAR: Valores.RECARGA_INTERRUPTOR,
	Tipos.Accion.GOLPEAR: Valores.RECARGA_GOLPE,
}
const _EPSILON: float = 0.0001

## Vector2i(id, accion) -> segundos que faltan.
var _restantes: Dictionary = {}


func disponible(id: int, accion: Tipos.Accion) -> bool:
	return restante(id, accion) <= 0.0


func gastar(id: int, accion: Tipos.Accion) -> void:
	if _DURACIONES.has(accion):
		_restantes[Vector2i(id, accion)] = _DURACIONES[accion]


func restante(id: int, accion: Tipos.Accion) -> float:
	return _restantes.get(Vector2i(id, accion), 0.0)


func avanzar(delta: float) -> void:
	for clave: Vector2i in _restantes.keys():
		_restantes[clave] -= delta
		if _restantes[clave] <= _EPSILON:
			_restantes.erase(clave)


func duracion(accion: Tipos.Accion) -> float:
	return _DURACIONES.get(accion, 0.0)


func reiniciar() -> void:
	_restantes.clear()


func retirar_jugador(id: int) -> void:
	for clave: Vector2i in _restantes.keys():
		if clave.x == id:
			_restantes.erase(clave)
