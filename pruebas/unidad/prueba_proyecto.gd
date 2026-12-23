extends "res://pruebas/caso.gd"
## Criterio de F0: el proyecto abre sin errores y todos sus guiones y escenas cargan.

const CARPETAS: PackedStringArray = ["compartido", "red", "jugador", "robot", "partida", "mapas", "interfaz", "bots"]

func _init() -> void:
	limite_segundos = 60.0

func _archivos(carpeta: String) -> PackedStringArray:
	var rutas: PackedStringArray = []
	for archivo: String in DirAccess.get_files_at(carpeta):
		if archivo.get_extension() in ["gd", "tscn", "tres"]:
			rutas.append(carpeta.path_join(archivo))
	for sub: String in DirAccess.get_directories_at(carpeta):
		rutas.append_array(_archivos(carpeta.path_join(sub)))
	return rutas

func prueba_todo_carga() -> void:
	for carpeta: String in CARPETAS:
		for ruta: String in _archivos("res://" + carpeta):
			var recurso: Resource = load(ruta)
			comprobar(recurso != null, "no carga " + ruta)
			if recurso is GDScript:
				comprobar((recurso as GDScript).can_instantiate() or (recurso as GDScript).is_abstract(),
					"no compila " + ruta)

func prueba_abre_sin_errores() -> void:
	var salida: Array = []
	var codigo: int = OS.execute(OS.get_executable_path(), ["--headless", "--path",
		ProjectSettings.globalize_path("res://"), "--quit-after", "60"], salida, true)
	var texto: String = "".join(salida)
	igual(codigo, 0, "codigo de salida")
	comprobar(not texto.contains("ERROR:"), "errores al abrir:\n" + texto)
