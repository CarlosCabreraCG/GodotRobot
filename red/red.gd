extends Node
## Autoload "Red". Base local sin conexion; el agente red la completa.
## Interfaz publica: ver compartido/CONTRATO.md.

@warning_ignore_start("unused_signal")
signal partida_iniciada
signal conexion_fallida(motivo: String)
signal partida_terminada(motivo: String)
signal jugador_listo(id: int)
signal jugador_salio(id: int)
signal solicitud_recibida(id: int, accion: Tipos.Accion)
signal evento_recibido(nombre: StringName, datos: Dictionary)
signal estado_jugador_recibido(id: int, estado: Dictionary)
signal estado_robot_recibido(estado: Dictionary)
@warning_ignore_restore("unused_signal")

## Motivo del ultimo fin de partida, para mostrarlo en el menu.
var ultimo_motivo: String = ""

func es_anfitrion() -> bool:
	return true

func id_local() -> int:
	return 1

func crear_partida(_puerto: int = Valores.PUERTO) -> Error:
	partida_iniciada.emit()
	return OK

func unirse(_direccion: String, _puerto: int = Valores.PUERTO) -> Error:
	return ERR_UNAVAILABLE

func salir() -> void:
	partida_terminada.emit("")

func avisar_listo() -> void:
	jugador_listo.emit(id_local())

func solicitar(accion: Tipos.Accion) -> void:
	solicitud_recibida.emit(id_local(), accion)

func difundir_evento(nombre: StringName, datos: Dictionary) -> void:
	evento_recibido.emit(nombre, datos)

func enviar_evento_a(id: int, nombre: StringName, datos: Dictionary) -> void:
	if id == id_local():
		evento_recibido.emit(nombre, datos)

func enviar_estado_jugador(_estado: Dictionary) -> void:
	pass

func enviar_estado_robot(_estado: Dictionary) -> void:
	pass
