extends RefCounted
## Unico sitio de los colores de la interfaz (ver ESTILO.md).
## Tras cambiarlos, ejecuta interfaz/generar_tema.gd para rehacer tema.tres.

# Colores base de ESTILO.md
const PETROLEO: Color = Color("16323a")
const VERDE: Color = Color("3e7c7b")
const CREMA: Color = Color("f2e3c2")
const NARANJA: Color = Color("f2762e")
const LATON: Color = Color("d9a441")
const TINTA: Color = Color("10242a")

# Tonos derivados: cantos, luces y estados de los botones
const PETROLEO_CLARO: Color = Color("1f4650")
const VERDE_HONDO: Color = Color("28595f")
const VERDE_MEDIO: Color = Color("306a6f")
const VERDE_SOMBRA: Color = Color("173c42")
const CREMA_CLARA: Color = Color("fff8e6")
const CREMA_SOMBRA: Color = Color("c4ae80")
const CREMA_APAGADA: Color = Color("dccca6")
const NARANJA_CLARO: Color = Color("ff8f49")
const NARANJA_SOMBRA: Color = Color("a84510")
const LATON_SOMBRA: Color = Color("8a611b")
const AMBAR: Color = Color("ffd166")
const TEXTO_APAGADO: Color = Color("47585a")

# Medidores y dibujos
const LISTO: Color = Color(0.4, 0.9, 0.5)
const LUZ_ROBOT: Color = Color("2ef0ff")
const PIEL: Color = Color("f0bf94")
const LADRON_ROJO: Color = Color("e5383b")
const LADRON_AZUL: Color = Color("2f6bff")

## Estrella, Rayo, Trebol y Corona: los mismos que lleva cada ladron.
const JUGADORES: Array[Color] = [
	Color(0.9, 0.22, 0.18), Color(0.15, 0.4, 0.95), Color(0.15, 0.7, 0.25), Color(0.95, 0.72, 0.1)]

## Los mismos que usa el modelo del robot.
const ESTADOS: Dictionary[Tipos.EstadoRobot, Color] = {
	Tipos.EstadoRobot.BOVEDA: Color(0.72, 0.75, 0.8),
	Tipos.EstadoRobot.ESPERA: Color(1.0, 1.0, 1.0),
	Tipos.EstadoRobot.SIGUIENDO: Color(0.4, 0.9, 0.5),
	Tipos.EstadoRobot.LLAMADO: Color(1.0, 0.8, 0.2),
	Tipos.EstadoRobot.APAGADO: Color(0.62, 0.68, 0.78),
	Tipos.EstadoRobot.CARGADO: Color(0.4, 0.75, 1.0),
	Tipos.EstadoRobot.CONFUNDIDO: Color(1.0, 0.5, 0.85),
}
