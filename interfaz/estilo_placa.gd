@tool
extends StyleBox
## Placa de fabrica: contorno, canto inferior con volumen, cara y, si se pide,
## remaches o franjas de peligro. Sirve para paneles, botones y teclas.

const Dibujo := preload("res://interfaz/dibujo.gd")

@export var cara: Color = Color.WHITE
@export var canto: Color = Color.GRAY
@export var contorno: Color = Color.BLACK
@export var grosor: float = 3.0
## Alto visible del canto inferior.
@export var alto_canto: float = 4.0
## Cuanto baja la placa al pulsarla.
@export var hundido: float = 0.0
@export var radio: float = 8.0
@export var brillo: float = 0.16
## Color de los remaches; transparente si no lleva.
@export var remaches: Color = Color.TRANSPARENT
## Alto de las franjas de peligro; 0 si no lleva.
@export var alto_franjas: float = 0.0
## Solo dibuja un anillo interior, para marcar el foco.
@export var solo_anillo: bool = false


func _draw(lienzo: RID, rect: Rect2) -> void:
	rect = rect.grow_individual(0.0, -hundido, 0.0, 0.0)
	if solo_anillo:
		Dibujo.marco(lienzo, rect, contorno, grosor, radio)
		Dibujo.marco(lienzo, rect.grow(-grosor), cara, grosor, radio - grosor)
		return
	Dibujo.caja(lienzo, rect, contorno, radio)
	var dentro: Rect2 = rect.grow(-grosor)
	Dibujo.caja(lienzo, dentro, canto, radio - grosor)
	var frente: Rect2 = dentro.grow_individual(0.0, 0.0, 0.0, -alto_canto)
	Dibujo.caja(lienzo, frente, cara, radio - grosor)
	if alto_franjas > 0.0:
		Dibujo.franjas(lienzo, Rect2(frente.position, Vector2(frente.size.x, alto_franjas)), contorno)
		Dibujo.franjas(lienzo, Rect2(frente.position + Vector2(0.0, frente.size.y - alto_franjas),
				Vector2(frente.size.x, alto_franjas)), contorno)
	elif brillo > 0.0:
		Dibujo.caja(lienzo, Rect2(frente.position + Vector2(radio * 0.6, 2.0),
				Vector2(frente.size.x - radio * 1.2, 2.0)), Color(1, 1, 1, brillo), 1.0)
	if remaches.a > 0.0:
		var esquinas: Rect2 = frente.grow(-9.0)
		for punto: Vector2 in [esquinas.position, esquinas.end,
				Vector2(esquinas.position.x, esquinas.end.y),
				Vector2(esquinas.end.x, esquinas.position.y)]:
			Dibujo.remache(lienzo, punto, 3.5, remaches)
