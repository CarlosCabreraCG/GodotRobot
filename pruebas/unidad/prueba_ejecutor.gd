extends "res://pruebas/caso.gd"
## El ejecutor se prueba a si mismo en procesos aparte: debe detectar cada clase de fallo.

const TEMPORAL: String = "user://pruebas_temporal"

func _init() -> void:
	limite_segundos = 60.0

func _lanzar(carpeta: String, texto_esperado: String, debe_pasar: bool) -> void:
	var salida: Array = []
	var codigo: int = OS.execute(OS.get_executable_path(), ["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--script", "res://pruebas/ejecutar.gd",
		"--", "--carpeta=" + carpeta], salida, true)
	var texto: String = "".join(salida)
	igual(codigo, 0 if debe_pasar else 1, "codigo de salida con " + carpeta)
	comprobar(texto.contains(texto_esperado),
		"la salida no contiene '%s':\n%s" % [texto_esperado, texto])

func _carpeta_temporal(nombre: String) -> String:
	var ruta: String = TEMPORAL.path_join(nombre)
	DirAccess.make_dir_recursive_absolute(ruta)
	return ruta

func prueba_caso_correcto_devuelve_cero() -> void:
	_lanzar("res://pruebas/ejemplos/pasa", "1 correctos, 0 fallidos", true)

func prueba_caso_fallido_devuelve_error() -> void:
	_lanzar("res://pruebas/ejemplos/falla", "esperado 3, real 2", false)

func prueba_error_de_script_devuelve_error() -> void:
	_lanzar("res://pruebas/ejemplos/error_script", "0 correctos, 2 fallidos", false)

func prueba_caso_colgado_devuelve_error() -> void:
	_lanzar("res://pruebas/ejemplos/colgada", "limite de 0.5 s agotado", false)

func prueba_archivo_que_no_carga_devuelve_error() -> void:
	# Se genera fuera del proyecto para no dejar un archivo roto que moleste al editor.
	var ruta: String = _carpeta_temporal("no_carga")
	var archivo: FileAccess = FileAccess.open(ruta.path_join("prueba_rota.gd"), FileAccess.WRITE)
	archivo.store_string("extends \"res://pruebas/caso.gd\"\nfunc prueba_rota( -> void:\n")
	archivo.close()
	_lanzar(ruta, "el archivo no carga", false)

func prueba_sin_pruebas_devuelve_error() -> void:
	_lanzar(_carpeta_temporal("vacia"), "no se encontro ninguna prueba", false)
