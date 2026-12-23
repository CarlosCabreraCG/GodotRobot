extends Node
## Autoload "Eventos". Senales locales de cada instancia para interfaz y sonido.
## Las emite jugabilidad despues de aplicar un cambio confirmado por el anfitrion.

@warning_ignore_start("unused_signal")
signal robot_cambio(estado: Tipos.EstadoRobot, poseedor_id: int)
signal aviso_llamada(llamador_id: int, duracion: float)
signal llamada_resuelta(llamador_id: int, resultado: Tipos.ResultadoLlamada)
signal jugador_golpeado(atacante_id: int, victima_id: int)
## Solo para el jugador local.
signal recarga_iniciada(accion: Tipos.Accion, duracion: float)
signal apagado_iniciado(duracion: float)
signal apagado_terminado(completado: bool)
signal camara_cambiada(primera_persona: bool)
## Alguna tecla cambio: hay que volver a pedir los textos a Controles.
signal controles_cambiados
@warning_ignore_restore("unused_signal")
