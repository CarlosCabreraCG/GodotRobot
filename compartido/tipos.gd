class_name Tipos
extends RefCounted

enum EstadoRobot { BOVEDA, ESPERA, SIGUIENDO, LLAMADO, APAGADO, CARGADO, CONFUNDIDO }
enum Accion { RECLAMAR, APAGAR, CARGAR, SOLTAR, LLAMAR, GOLPEAR }
enum ResultadoLlamada { EXITO, FALLIDA, CONFUSION }

## Identificador que significa "ningun jugador".
const NADIE: int = 0
