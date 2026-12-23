class_name OrdenesJugador
extends RefCounted
## Intencion de movimiento. La rellenan el teclado, un bot o una prueba.

## x: derecha, y: adelante. Longitud maxima 1.
var movimiento: Vector2 = Vector2.ZERO
var saltar: bool = false
var deslizar: bool = false
## Radianes: giro horizontal e inclinacion de la vista.
var giro: float = 0.0
var inclinacion: float = 0.0
