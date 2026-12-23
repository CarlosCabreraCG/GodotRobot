class_name Valores
extends RefCounted
## Valores ajustables. Las reglas estan en DISENO.md.

# Jugador
const VELOCIDAD_JUGADOR: float = 7.0
const FACTOR_CARGANDO: float = 0.65
const GRAVEDAD: float = 20.0
const IMPULSO_SALTO: float = 8.0
const IMPULSO_SALTO_CARGANDO: float = 6.5
const ALTURA_JUGADOR: float = 1.8
const RADIO_JUGADOR: float = 0.4

# Parkour. Nada de esto vale cargando, salvo trepar mas despacio.
const TIEMPO_CARRERILLA: float = 1.0
const FACTOR_SALTO_CARRERILLA: float = 1.3
const VELOCIDAD_DESLIZAR: float = 9.5
const DURACION_DESLIZAR: float = 0.8
const RECARGA_DESLIZAR: float = 0.7
const ALTURA_DESLIZANDO: float = 0.9
const VELOCIDAD_TREPAR: float = 3.5
const VELOCIDAD_TREPAR_CARGANDO: float = 1.75
const IMPULSO_SALTO_PARED: float = 8.0
const SEPARACION_SALTO_PARED: float = 6.5
const MARGEN_SALTO_PARED: float = 0.25

# Robot
const VELOCIDAD_ROBOT_SIGUIENDO: float = 7.0
const VELOCIDAD_ROBOT_LLAMADO: float = 10.0
const VELOCIDAD_ROBOT_CONFUNDIDO: float = 4.0
const ALTURA_ROBOT: float = 1.2
const RADIO_ROBOT: float = 0.35
const DISTANCIA_PERDER_ROBOT: float = 25.0
const DISTANCIA_LLEGADA_LLAMADA: float = 2.0
const DISTANCIA_INTERACCION: float = 2.0
const DURACION_APAGAR: float = 0.5
const DURACION_LLAMADA_MAXIMA: float = 20.0
const DURACION_CONFUSION: float = 4.0

# Herramientas
const RECARGA_INTERRUPTOR: float = 30.0
const DURACION_AVISO_LLAMADA: float = 1.5
const ALCANCE_GOLPE: float = 2.0
const RECARGA_GOLPE: float = 1.5
const DURACION_ATURDIMIENTO: float = 0.6
const EMPUJE_GOLPE: float = 7.0

const DURACION_ESCANEO: float = 4.0
const RECARGA_ESCANEO: float = 25.0

# Pactos
const JUGADORES_PACTO: int = 3
const DISTANCIA_PACTO: float = 3.0
const DURACION_PROPUESTA: float = 8.0
const ESPERA_REPETIR_PACTO: float = 60.0
const DURACION_ESCAPE_PACTO: float = 3.0
const PUNTOS_PACTO_POSEEDOR: int = 3
const PUNTOS_PACTO_COMPLICE: int = 2

# Mecanismos
const DISTANCIA_ACCIONAR: float = 2.0
const DURACION_PUERTA_CERRADA: float = 10.0
const RECARGA_PUERTA: float = 5.0
const VELOCIDAD_CINTA: float = 3.0
const RECARGA_CINTA: float = 3.0
const DURACION_VAPOR: float = 5.0
const RECARGA_VAPOR: float = 15.0
const FACTOR_ROBOT_VAPOR: float = 0.5

# Ronda
const RONDAS: int = 3
const JUGADORES_MINIMOS: int = 2
const DURACION_PREPARACION: float = 3.0
const DURACION_PALANCAS: float = 1.5
const TIEMPO_EMERGENCIA: float = 480.0
const TIEMPO_FINAL_FORZADO: float = 600.0
const DURACION_RESULTADO: float = 8.0
const SALIDAS_POR_JUGADOR: int = 2
const DURACION_ESCAPE: float = 5.0
const DISTANCIA_ESCAPE_SIGUIENDO: float = 4.0
## Mayor que la anterior para que la cuenta no parpadee en el limite.
const DISTANCIA_CANCELAR_ESCAPE: float = 5.5
const PUNTOS_ESCAPE: int = 4
const PUNTOS_FINAL_FORZADO: int = 1

# Red
const PUERTO: int = 24567
const PUERTO_BUSQUEDA: int = 24568
## Se sube con cada cambio de reglas o mensajes que impida jugar entre copias distintas.
const VERSION_JUEGO: int = 5
const MAXIMO_JUGADORES: int = 4
const ENVIOS_POR_SEGUNDO: float = 20.0

# Capas de fisica (valor de bits)
const CAPA_MUNDO: int = 1
const CAPA_JUGADORES: int = 2
const CAPA_ROBOT: int = 4
const CAPA_TREPABLE: int = 8
const CAPA_ZONAS: int = 16
