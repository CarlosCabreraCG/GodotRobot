extends Node
## Instancia minima para las pruebas de busqueda: solo Red, sin entrar en Partida.
## Red procesa sus argumentos; aqui se anaden:
##   --version=N   version del juego que dice tener
##   --vida=S      segundos hasta cerrarse sola (tambien si la prueba se interrumpe)

var _vida: float = 45.0

func _ready() -> void:
	for argumento: String in OS.get_cmdline_user_args():
		if argumento.begins_with("--version="):
			Red.version_juego = argumento.trim_prefix("--version=").to_int()
		elif argumento.begins_with("--vida="):
			_vida = argumento.trim_prefix("--vida=").to_float()
	await get_tree().create_timer(_vida).timeout
	get_tree().quit()
