extends "res://pruebas/caso.gd"
## ESTILO.md pide un contraste minimo de 4,5:1 entre cada texto y su placa.

const P := preload("res://interfaz/paleta.gd")
const MINIMO: float = 4.5


func prueba_textos_sobre_placas() -> void:
	var tema: Theme = load("res://interfaz/tema.tres")
	# Variante de texto y placa sobre la que se usa.
	var parejas: Dictionary[StringName, Color] = {
		&"Label": P.PETROLEO, &"TextoMedio": P.PETROLEO, &"Subtitulo": P.PETROLEO,
		&"TextoGrande": P.PETROLEO, &"TextoDestacado": P.PETROLEO, &"UsoTecla": P.PETROLEO,
		&"TituloMedidor": P.PETROLEO, &"Reloj": P.PETROLEO, &"RelojUrgente": P.PETROLEO,
		&"Objetivo": P.PETROLEO, &"FilaPapel": P.CREMA, &"FilaPapelDestacada": P.CREMA,
		&"CuentaEscape": P.NARANJA, &"MensajeCentral": P.PETROLEO,
		&"TextoPapel": P.CREMA, &"TextoPapelSuave": P.CREMA, &"SeccionPapel": P.CREMA,
		&"Titulo": P.CREMA, &"EtiquetaIp": P.CREMA, &"Tecla": P.CREMA_CLARA,
		&"TituloAviso": P.NARANJA, &"CuentaAviso": P.NARANJA, &"DetalleAviso": P.NARANJA,
		&"TextoError": P.AMBAR,
	}
	for variante: StringName in parejas:
		_comprobar(tema.get_color(&"font_color", variante), parejas[variante], variante)
	_comprobar(P.AMBAR, P.VERDE_HONDO, "Entrar en la lista")


func prueba_botones() -> void:
	var tema: Theme = load("res://interfaz/tema.tres")
	for tipo: StringName in [&"Button", &"BotonPrincipal", &"BotonEmpezar", &"BotonPartida", &"BotonTecla", &"BotonActivo"]:
		for estado: String in ["normal", "hover", "pressed", "disabled"]:
			var letra: StringName = "font_color" if estado == "normal" else StringName("font_%s_color" % estado)
			_comprobar(tema.get_color(letra, tipo), tema.get_stylebox(estado, tipo).cara,
					"%s %s" % [tipo, estado])


func prueba_estados() -> void:
	for estado: Tipos.EstadoRobot in P.ESTADOS:
		_comprobar(P.TINTA, P.ESTADOS[estado], "icono del estado %d" % estado)
	for color: Color in [P.LISTO, P.AMBAR, P.CREMA_APAGADA]:
		_comprobar(color, P.PETROLEO, "estado del medidor")


func _comprobar(texto: Color, fondo: Color, caso: String) -> void:
	var a: float = _luz(texto)
	var b: float = _luz(fondo)
	var contraste: float = (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)
	comprobar(contraste >= MINIMO, "%s: %.2f" % [caso, contraste])


func _luz(color: Color) -> float:
	var lineal: Color = color.srgb_to_linear()
	return 0.2126 * lineal.r + 0.7152 * lineal.g + 0.0722 * lineal.b
