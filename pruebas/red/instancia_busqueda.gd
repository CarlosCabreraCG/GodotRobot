extends Node
## Instancia minima para las pruebas de Red, sin entrar en Partida.
## Red procesa sus argumentos; aqui se anaden:
##   --version=N   version del juego que dice tener
##   --listo=S     avisa de que esta lista S segundos despues de entrar
##   --vida=S      segundos hasta cerrarse sola (tambien si la prueba se interrumpe)
## Anota lo que le ocurre en su registro, en lineas "@clave=valor".
## El evento "tiron" la congela los segundos indicados, como una carga larga.

var _vida: float = 45.0
var _listo: float = -1.0

func _ready() -> void:
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--version="):
			Red.version_juego = argumento.trim_prefix("--version=").to_int()
		elif argumento.begins_with("--listo="):
			_listo = argumento.trim_prefix("--listo=").to_float()
		elif argumento.begins_with("--vida="):
			_vida = argumento.trim_prefix("--vida=").to_float()
	var inicio: int = Time.get_ticks_msec()
	Red.partida_iniciada.connect(_al_iniciar)
	Red.conexion_fallida.connect(func(motivo: String) -> void:
		print("@tardo=%d" % (Time.get_ticks_msec() - inicio))
		print("@fallida=" + motivo))
	Red.partida_terminada.connect(func(motivo: String) -> void: print("@terminada=" + motivo))
	Red.evento_recibido.connect(func(nombre: StringName, datos: Dictionary) -> void:
		if nombre == &"tiron":
			OS.delay_msec(int(datos["segundos"] * 1000.0))
			print("@tiron=hecho"))
	await get_tree().create_timer(_vida).timeout
	get_tree().quit()

func _al_iniciar() -> void:
	print("@iniciada=si")
	if _listo >= 0.0:
		await get_tree().create_timer(_listo).timeout
		Red.avisar_listo()
