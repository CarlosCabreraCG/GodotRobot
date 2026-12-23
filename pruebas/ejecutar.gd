extends SceneTree
## Ejecutor de pruebas sin ventana. Devuelve 0 solo si hay casos y todos pasan.
##
##   ... --headless --path . --script res://pruebas/ejecutar.gd
##
## Opciones, detras de "--":
##   --solo=TEXTO     solo los casos cuyo "archivo::metodo" contiene TEXTO
##   --carpeta=RUTA   busca en otra carpeta (la usan los ejemplos que fallan a proposito)

const RegistroErrores = preload("res://pruebas/registro_errores.gd")
const Caso = preload("res://pruebas/caso.gd")
const CARPETA: String = "res://pruebas"
const EXCLUIDA: String = "res://pruebas/ejemplos"
const PREFIJO: String = "prueba_"
const LIMITE_TOTAL_SEGUNDOS: float = 900.0

var _registro: RegistroErrores = RegistroErrores.new()
var _solo: String = ""
var _carpeta: String = CARPETA
var _correctos: int = 0
var _fallidos: PackedStringArray = []

func _initialize() -> void:
	OS.add_logger(_registro)
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--solo="):
			_solo = argumento.trim_prefix("--solo=")
		elif argumento.begins_with("--carpeta="):
			_carpeta = argumento.trim_prefix("--carpeta=").trim_suffix("/")
		else:
			_fallo("argumentos", ["argumento desconocido: " + argumento])
	_ejecutar_todo()

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > LIMITE_TOTAL_SEGUNDOS * 1000.0:
		print("FALLO  limite total de %d s agotado" % int(LIMITE_TOTAL_SEGUNDOS))
		quit(1)
	return false

func _ejecutar_todo() -> void:
	# Los autoload terminan de entrar en el arbol durante el primer fotograma.
	await process_frame
	_anotar_errores("arranque")
	for ruta: String in _buscar(_carpeta):
		await _ejecutar_archivo(ruta)
	if _correctos == 0 and _fallidos.is_empty():
		_fallo("busqueda", ["no se encontro ninguna prueba en " + _carpeta])
	print("\n%d correctos, %d fallidos" % [_correctos, _fallidos.size()])
	for nombre: String in _fallidos:
		print("  - " + nombre)
	quit(0 if _fallidos.is_empty() else 1)

func _buscar(carpeta: String) -> PackedStringArray:
	var rutas: PackedStringArray = []
	if not DirAccess.dir_exists_absolute(carpeta):
		_fallo("busqueda", ["no existe la carpeta " + carpeta])
		return rutas
	for archivo: String in DirAccess.get_files_at(carpeta):
		if archivo.begins_with(PREFIJO) and archivo.ends_with(".gd"):
			rutas.append(carpeta.path_join(archivo))
	for sub: String in DirAccess.get_directories_at(carpeta):
		var ruta: String = carpeta.path_join(sub)
		if ruta != EXCLUIDA:
			rutas.append_array(_buscar(ruta))
	return rutas

func _ejecutar_archivo(ruta: String) -> void:
	var nombre: String = ruta.trim_prefix(CARPETA + "/")
	var guion: GDScript = load(ruta) as GDScript
	if guion == null or not guion.can_instantiate():
		_fallo(nombre, _con_errores(["el archivo no carga"]))
		return
	if _anotar_errores(nombre):
		return
	var objeto: Object = guion.new()
	if not objeto is Caso:
		_fallo(nombre, ["no extiende res://pruebas/caso.gd"])
		if not objeto is RefCounted:
			objeto.free()
		return
	var metodos: PackedStringArray = []
	for metodo: Dictionary in guion.get_script_method_list():
		var nombre_metodo: String = metodo["name"]
		if nombre_metodo.begins_with(PREFIJO) and not metodos.has(nombre_metodo):
			metodos.append(nombre_metodo)
	if metodos.is_empty():
		_fallo(nombre, ["no contiene ningun metodo " + PREFIJO + "*"])
	for metodo: String in metodos:
		var completo: String = nombre + "::" + metodo
		if _solo == "" or completo.contains(_solo):
			await _ejecutar_caso(guion, metodo, completo)

func _ejecutar_caso(guion: GDScript, metodo: String, nombre: String) -> void:
	var inicio: int = Time.get_ticks_msec()
	var caso: Caso = guion.new()
	caso.arbol = self
	await _ejecutar_paso(caso, [&"antes", StringName(metodo)])
	caso.cancelado = true
	await _ejecutar_paso(caso, [&"despues"])
	var problemas: PackedStringArray = _con_errores(caso.fallos)
	if problemas.is_empty() and caso.comprobaciones == 0:
		problemas.append("no hizo ninguna comprobacion")
	if not problemas.is_empty():
		_fallo(nombre, problemas)
		return
	_correctos += 1
	print("ok     %s (%d ms)" % [nombre, Time.get_ticks_msec() - inicio])

## Un error de script tras un await corta la funcion sin avisar a quien la espera,
## por eso se vigila desde fuera en lugar de esperarla directamente.
func _ejecutar_paso(caso: Caso, metodos: Array[StringName]) -> void:
	var fin: Dictionary = {"hecho": false}
	var limite: int = Time.get_ticks_msec() + int(caso.limite_segundos * 1000.0)
	_llamar(caso, metodos, fin)
	while not fin["hecho"] and not _registro.hay_errores():
		if Time.get_ticks_msec() > limite:
			caso.fallos.append("limite de %.1f s agotado en %s" % [caso.limite_segundos, metodos[-1]])
			return
		await process_frame

func _llamar(caso: Caso, metodos: Array[StringName], fin: Dictionary) -> void:
	for metodo: StringName in metodos:
		await caso.call(metodo)
	fin["hecho"] = true

func _con_errores(problemas: PackedStringArray) -> PackedStringArray:
	var todos: PackedStringArray = problemas.duplicate()
	for texto: String in _registro.recoger():
		todos.append("error: " + texto)
	return todos

func _anotar_errores(nombre: String) -> bool:
	var errores: PackedStringArray = _con_errores([])
	if errores.is_empty():
		return false
	_fallo(nombre, errores)
	return true

func _fallo(nombre: String, problemas: PackedStringArray) -> void:
	_fallidos.append(nombre)
	print("FALLO  " + nombre)
	for problema: String in problemas:
		print("       " + problema.replace("\n", "\n       "))
