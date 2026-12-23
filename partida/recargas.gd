class_name Recargas
extends RefCounted
## Recargas por jugador. LLAMAR y GOLPEAR la tienen siempre; otras se anaden al crearla.

const _EPSILON: float = 0.0001

## Vector2i(id, accion) -> segundos que faltan.
var _restantes: Dictionary = {}
var _duraciones: Dictionary = {
	Tipos.Accion.LLAMAR: Valores.RECARGA_INTERRUPTOR,
	Tipos.Accion.GOLPEAR: Valores.RECARGA_GOLPE,
}


func _init(otras: Dictionary = {}) -> void:
	_duraciones.merge(otras)


func disponible(id: int, accion: Tipos.Accion) -> bool:
	return restante(id, accion) <= 0.0


func gastar(id: int, accion: Tipos.Accion) -> void:
	if _duraciones.has(accion):
		_restantes[Vector2i(id, accion)] = _duraciones[accion]


func restante(id: int, accion: Tipos.Accion) -> float:
	return _restantes.get(Vector2i(id, accion), 0.0)


func avanzar(delta: float) -> void:
	for clave: Vector2i in _restantes.keys():
		_restantes[clave] -= delta
		if _restantes[clave] <= _EPSILON:
			_restantes.erase(clave)


func duracion(accion: Tipos.Accion) -> float:
	return _duraciones.get(accion, 0.0)


func reiniciar() -> void:
	_restantes.clear()


func retirar_jugador(id: int) -> void:
	for clave: Vector2i in _restantes.keys():
		if clave.x == id:
			_restantes.erase(clave)
