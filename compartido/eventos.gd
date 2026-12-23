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
## --- Ronda (F2.1). Se emiten en todas las instancias. ---
## Cada elemento: {"id": int, "indice": int 0-3, "es_anfitrion": bool}. Al cambiar quien esta.
signal jugadores_cambio(jugadores: Array[Dictionary])
## "ronda" va de 1 a Valores.RONDAS; 0 en SALA.
signal fase_cambio(fase: Tipos.FaseRonda, ronda: int)
## Segundos desde que se abrio la ronda; una vez por segundo entero.
signal tiempo_cambio(transcurrido: int)
## Id de quien sostiene cada palanca, o Tipos.NADIE.
signal palancas_cambio(ocupantes: Array[int])
## Solo las activas: {"numero": int 1-8, "dueno_id": int, "para_todos": bool, "posicion": Vector3}.
signal salidas_cambio(salidas: Array[Dictionary])
signal escape_iniciado(jugador_id: int, numero: int, duracion: float)
signal escape_cancelado
## "ganados" y "totales": id -> puntos. "protagonista_id" es quien escapo o tenia al robot, o NADIE.
signal ronda_terminada(fin: Tipos.FinRonda, protagonista_id: int, ganados: Dictionary, totales: Dictionary)
## Ids de mayor a menor puntuacion y totales. Los empates comparten puesto.
signal partida_acabada(orden: Array[int], totales: Dictionary)
## --- F2.2 ---
## En todas las instancias: quien escanea ve al robot y los demas lo ven a el.
signal escaneo_iniciado(jugador_id: int, duracion: float)
## Mecanismo que el jugador local puede accionar, o -1. "disponible" es falso durante su recarga.
signal mecanismo_cercano(numero: int, tipo: StringName, disponible: bool)
## Los pactos son secretos: solo se emiten en las instancias de sus dos miembros.
signal pacto_propuesto(de_id: int, a_id: int, duracion: float)
signal pacto_propuesta_cerrada(de_id: int, a_id: int)
signal pacto_hecho(companero_id: int)
## "autor_id" es quien lo rompio, o NADIE si no fue por ROTO.
signal pacto_terminado(companero_id: int, fin: Tipos.FinPacto, autor_id: int)
## El jugador local acaba de hacer: carrerilla, deslizar, trepar o pared.
signal movimiento_usado(movimiento: StringName)
## Segundos en los que no puede volver a pactar con ese jugador.
signal pacto_bloqueado(companero_id: int, duracion: float)
@warning_ignore_restore("unused_signal")
