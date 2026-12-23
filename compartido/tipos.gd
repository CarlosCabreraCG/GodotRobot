class_name Tipos
extends RefCounted

enum EstadoRobot { BOVEDA, ESPERA, SIGUIENDO, LLAMADO, APAGADO, CARGADO, CONFUNDIDO }
## PALANCA_USAR y PALANCA_DEJAR: mantener o soltar la palanca mas cercana.
enum Accion { RECLAMAR, APAGAR, CARGAR, SOLTAR, LLAMAR, GOLPEAR, PALANCA_USAR, PALANCA_DEJAR,
		ACCIONAR, ESCANEAR, PACTAR }
## Como se mueve un jugador; viaja en su estado de red para dibujarlo.
enum Postura { NORMAL, DESLIZANDO, TREPANDO }
enum FinPacto { ROTO, BAJA, FIN_RONDA }
enum FaseRonda { SALA, PREPARACION, INFILTRACION, PERSECUCION, EMERGENCIA, RESULTADO, FINAL }
enum FinRonda { ESCAPE, FORZADO_CON_POSEEDOR, FORZADO_SIN_POSEEDOR }
enum ResultadoLlamada { EXITO, FALLIDA, CONFUSION }

## Identificador que significa "ningun jugador".
const NADIE: int = 0
