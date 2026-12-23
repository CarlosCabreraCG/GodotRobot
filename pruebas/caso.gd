extends RefCounted
## Base de los archivos de prueba. Cada metodo "prueba_*" es un caso y recibe una instancia nueva.

var arbol: SceneTree
## Tiempo maximo de cada caso, incluidas sus esperas.
var limite_segundos: float = 10.0
var cancelado: bool = false
var fallos: PackedStringArray = []
var comprobaciones: int = 0

func antes() -> void:
	pass

## Se ejecuta siempre, tambien tras un fallo, un error de script o un limite agotado.
func despues() -> void:
	pass

func comprobar(condicion: bool, mensaje: String) -> bool:
	comprobaciones += 1
	if not condicion:
		fallos.append(mensaje)
	return condicion

func igual(real: Variant, esperado: Variant, mensaje: String) -> bool:
	return comprobar(typeof(real) == typeof(esperado) and real == esperado,
		"%s: esperado %s, real %s" % [mensaje, esperado, real])

## Espera a que la condicion se cumpla. Devuelve false si se agota el tiempo.
func esperar_hasta(condicion: Callable, segundos: float) -> bool:
	var fin: int = Time.get_ticks_msec() + int(segundos * 1000.0)
	while not cancelado:
		if condicion.call():
			return true
		if Time.get_ticks_msec() >= fin:
			return false
		await arbol.process_frame
	return false

## Registro de una instancia recien cerrada: Windows lo retiene hasta que el proceso acaba.
func _borrar_registro(ruta: String) -> void:
	var fin: int = Time.get_ticks_msec() + 2000
	while DirAccess.remove_absolute(ruta) != OK and Time.get_ticks_msec() < fin:
		await arbol.process_frame

func esperar(segundos: float) -> void:
	await esperar_hasta(func() -> bool: return false, segundos)
