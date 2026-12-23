extends Logger
## Guarda los errores del motor y de los scripts para que el ejecutor los cuente como fallos.
## Godot puede llamarlo desde otros hilos.

var _errores: PackedStringArray = []
var _cerrojo: Mutex = Mutex.new()

func _log_error(funcion: String, archivo: String, linea: int, codigo: String, razon: String,
		_avisar_editor: bool, tipo: int, trazas: Array[ScriptBacktrace]) -> void:
	if tipo == ERROR_TYPE_WARNING:
		return
	var texto: String = "%s (%s:%d, %s)" % [razon if razon != "" else codigo, archivo, linea, funcion]
	for traza: ScriptBacktrace in trazas:
		if not traza.is_empty():
			texto += "\n" + traza.format(8)
	_cerrojo.lock()
	_errores.append(texto)
	_cerrojo.unlock()

func hay_errores() -> bool:
	_cerrojo.lock()
	var hay: bool = not _errores.is_empty()
	_cerrojo.unlock()
	return hay

## Devuelve los errores acumulados y vacia el registro.
func recoger() -> PackedStringArray:
	_cerrojo.lock()
	var copia: PackedStringArray = _errores.duplicate()
	_errores.clear()
	_cerrojo.unlock()
	return copia
