extends SceneTree
## Crea tema.tres con los colores de paleta.gd.
## Uso: --headless --path . --script res://interfaz/generar_tema.gd

const P := preload("res://interfaz/paleta.gd")
const EstiloPlaca := preload("res://interfaz/estilo_placa.gd")
const RUTA: String = "res://interfaz/tema.tres"

var _tema: Theme = Theme.new()
var _negrita: FontVariation = _crear_fuente(0.7, 0)
var _titular: FontVariation = _crear_fuente(1.1, 1)


func _init() -> void:
	_tema.default_font_size = 16
	_textos()
	_placas()
	_botones()
	_campos()
	_separaciones()
	var error: Error = ResourceSaver.save(_tema, RUTA)
	print("tema.tres: ", error_string(error))
	quit(0 if error == OK else 1)


func _textos() -> void:
	_tema.set_color(&"font_color", &"Label", P.CREMA)
	# Sobre placas oscuras
	_texto(&"TextoMedio", 20, P.CREMA)
	_texto(&"Subtitulo", 18, P.CREMA)
	_texto(&"TextoGrande", 24, P.CREMA_CLARA, _negrita)
	_texto(&"TextoDestacado", 18, P.AMBAR, _negrita)
	_texto(&"UsoTecla", 16, P.CREMA)
	_texto(&"TituloMedidor", 16, P.CREMA_CLARA, _negrita)
	# Blanco: el medidor lo tine con el color de su estado.
	_texto(&"EstadoMedidor", 15, Color.WHITE)
	_texto(&"Reloj", 30, P.CREMA_CLARA, _titular)
	_texto(&"RelojUrgente", 30, P.NARANJA_CLARO, _titular)
	_texto(&"Objetivo", 21, P.CREMA_CLARA, _negrita)
	# Sobre placas crema
	_texto(&"FilaPapel", 20, P.TINTA)
	_texto(&"FilaPapelDestacada", 22, P.TINTA, _titular)
	_texto(&"TextoPapel", 17, P.TINTA)
	_texto(&"TextoPapelSuave", 16, P.TEXTO_APAGADO)
	_texto(&"SeccionPapel", 18, P.TINTA, _negrita)
	_texto(&"Titulo", 32, P.TINTA, _titular)
	# Sobre naranja
	_texto(&"TituloAviso", 30, P.TINTA, _titular)
	_texto(&"CuentaAviso", 38, P.TINTA, _titular)
	_texto(&"DetalleAviso", 20, P.TINTA, _negrita)
	_texto(&"CuentaEscape", 76, P.TINTA, _titular)
	# Con placa propia
	_texto(&"MensajeCentral", 24, P.CREMA_CLARA, _negrita)
	_tema.set_stylebox(&"normal", &"MensajeCentral",
			_placa(P.PETROLEO, P.VERDE_SOMBRA, P.TINTA, 18, 7))
	_texto(&"TextoError", 17, P.TINTA, _negrita)
	_texto(&"Tecla", 15, P.TINTA, _negrita)
	_tema.set_stylebox(&"normal", &"Tecla", _tecla(P.CREMA_CLARA, 8, 1))
	# Suelta sobre el mundo: contorno grueso en lugar de placa.
	_texto(&"CuentaGrande", 130, P.CREMA_CLARA, _titular)
	_tema.set_color(&"font_outline_color", &"CuentaGrande", P.TINTA)
	_tema.set_constant(&"outline_size", &"CuentaGrande", 26)
	_texto(&"EtiquetaIp", 22, P.TINTA, _titular)
	_tema.set_stylebox(&"normal", &"EtiquetaIp",
			_placa(P.CREMA, P.CREMA_SOMBRA, P.TINTA, 12, 4))


func _placas() -> void:
	var panel: EstiloPlaca = _placa(P.PETROLEO, P.TINTA, P.LATON, 20, 14)
	panel.remaches = P.LATON
	_tema.set_stylebox(&"panel", &"PanelContainer", panel)
	# En partida, sin remaches y con menos margen.
	_variante(&"PanelHud", &"PanelContainer",
			{&"panel": _placa(P.PETROLEO, P.TINTA, P.VERDE, 15, 9)})
	var papel: EstiloPlaca = _placa(P.CREMA, P.CREMA_SOMBRA, P.TINTA, 24, 16)
	papel.remaches = P.LATON_SOMBRA
	papel.grosor = 4.0
	papel.alto_canto = 6.0
	papel.radio = 12.0
	_variante(&"PanelPapel", &"PanelContainer", {&"panel": papel})
	var ventana: EstiloPlaca = papel.duplicate()
	_margenes(ventana, 32, 18)
	_variante(&"PanelVentana", &"PanelContainer", {&"panel": ventana})
	var alarma: EstiloPlaca = _placa(P.NARANJA, P.NARANJA_SOMBRA, P.TINTA, 26, 16)
	alarma.alto_franjas = 10.0
	alarma.grosor = 4.0
	_variante(&"PanelAlarma", &"PanelContainer", {&"panel": alarma})
	_variante(&"PanelError", &"PanelContainer",
			{&"panel": _placa(P.AMBAR, P.LATON_SOMBRA, P.TINTA, 14, 6)})
	_variante(&"Velo", &"Panel", {&"panel": _liso(Color(P.TINTA, 0.78))})
	_variante(&"BarraAviso", &"ProgressBar",
			{&"background": _liso(P.TINTA, 4), &"fill": _liso(P.CREMA_CLARA, 4)})
	_variante(&"BarraApagado", &"ProgressBar",
			{&"background": _liso(P.TINTA, 4), &"fill": _liso(P.AMBAR, 4)})


func _botones() -> void:
	_boton(&"Button", P.VERDE_HONDO, P.VERDE_MEDIO, P.VERDE_SOMBRA, P.CREMA_CLARA, P.AMBAR, 16, 7)
	_tema.set_font_size(&"font_size", &"Button", 18)
	_tema.set_font(&"font", &"Button", _negrita)

	_tema.set_type_variation(&"BotonPrincipal", &"Button")
	_boton(&"BotonPrincipal", P.NARANJA, P.NARANJA_CLARO, P.NARANJA_SOMBRA, P.TINTA,
			P.CREMA_CLARA, 20, 12)
	_tema.set_font_size(&"font_size", &"BotonPrincipal", 28)
	_tema.set_font(&"font", &"BotonPrincipal", _titular)

	# El mismo naranja, para los paneles pequenos de la partida.
	_tema.set_type_variation(&"BotonEmpezar", &"Button")
	_boton(&"BotonEmpezar", P.NARANJA, P.NARANJA_CLARO, P.NARANJA_SOMBRA, P.TINTA,
			P.CREMA_CLARA, 12, 6)
	_tema.set_font_size(&"font_size", &"BotonEmpezar", 18)
	_tema.set_font(&"font", &"BotonEmpezar", _negrita)

	_tema.set_type_variation(&"BotonPartida", &"Button")
	_boton(&"BotonPartida", P.VERDE_HONDO, P.VERDE_MEDIO, P.VERDE_SOMBRA, P.CREMA_CLARA,
			P.AMBAR, 14, 5)
	_tema.set_font_size(&"font_size", &"BotonPartida", 17)

	_tema.set_type_variation(&"BotonTecla", &"Button")
	_boton(&"BotonTecla", P.CREMA_CLARA, Color.WHITE, P.CREMA_SOMBRA, P.TINTA, P.NARANJA, 10, 5)
	_tema.set_type_variation(&"BotonActivo", &"Button")
	_boton(&"BotonActivo", P.NARANJA, P.NARANJA, P.NARANJA_SOMBRA, P.TINTA, P.NARANJA, 10, 5)


func _campos() -> void:
	var campo: EstiloPlaca = _placa(P.CREMA_CLARA, P.CREMA_CLARA, P.TINTA, 14, 6)
	campo.brillo = 0.0
	var inactivo: EstiloPlaca = campo.duplicate()
	inactivo.cara = P.CREMA_APAGADA
	inactivo.canto = P.CREMA_APAGADA
	_tema.set_stylebox(&"normal", &"LineEdit", campo)
	_tema.set_stylebox(&"read_only", &"LineEdit", inactivo)
	_tema.set_stylebox(&"focus", &"LineEdit", _foco(P.NARANJA))
	_tema.set_color(&"font_color", &"LineEdit", P.TINTA)
	_tema.set_color(&"font_uneditable_color", &"LineEdit", P.TEXTO_APAGADO)
	_tema.set_color(&"font_placeholder_color", &"LineEdit", P.TEXTO_APAGADO)
	_tema.set_color(&"caret_color", &"LineEdit", P.TINTA)
	_tema.set_color(&"selection_color", &"LineEdit", P.AMBAR)
	_tema.set_color(&"font_selected_color", &"LineEdit", P.TINTA)
	_tema.set_font_size(&"font_size", &"LineEdit", 18)

	var via: StyleBoxFlat = _liso(P.TINTA, 5)
	_margenes(via, 5, 5)
	var lleno: StyleBoxFlat = _liso(P.NARANJA, 5)
	_margenes(lleno, 5, 5)
	_tema.set_stylebox(&"slider", &"HSlider", via)
	_tema.set_stylebox(&"grabber_area", &"HSlider", lleno)
	_tema.set_stylebox(&"grabber_area_highlight", &"HSlider", lleno)
	_tema.set_stylebox(&"focus", &"HSlider", StyleBoxEmpty.new())
	_tema.set_icon(&"grabber", &"HSlider", _tirador(P.CREMA_CLARA))
	_tema.set_icon(&"grabber_highlight", &"HSlider", _tirador(P.AMBAR))

	var riel: StyleBoxFlat = _liso(P.CREMA_APAGADA, 4)
	_margenes(riel, 4, 4)
	_tema.set_stylebox(&"scroll", &"VScrollBar", riel)
	for estado: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		_tema.set_stylebox(estado, &"VScrollBar", _liso(P.VERDE_HONDO, 4))


func _separaciones() -> void:
	_separar(&"ColumnaJunta", &"VBoxContainer", {&"separation": 0})
	_separar(&"ColumnaSeparada", &"VBoxContainer", {&"separation": 12})
	_separar(&"FilaSeparada", &"HBoxContainer", {&"separation": 16})
	_separar(&"FilaMedidor", &"HBoxContainer", {&"separation": 10})
	_separar(&"ColumnasControles", &"HBoxContainer", {&"separation": 28})
	_separar(&"ListaTeclas", &"GridContainer", {&"h_separation": 10, &"v_separation": 5})
	_separar(&"RejillaControles", &"GridContainer", {&"h_separation": 14, &"v_separation": 6})


# --- Piezas ---

func _crear_fuente(peso: float, espacio: int) -> FontVariation:
	# Sin fuente base usa la del motor.
	var fuente: FontVariation = FontVariation.new()
	fuente.variation_embolden = peso
	fuente.spacing_glyph = espacio
	return fuente


func _texto(nombre: StringName, tamano: int, color: Color, fuente: Font = null) -> void:
	_tema.set_type_variation(nombre, &"Label")
	_tema.set_font_size(&"font_size", nombre, tamano)
	_tema.set_color(&"font_color", nombre, color)
	if fuente != null:
		_tema.set_font(&"font", nombre, fuente)


func _placa(cara: Color, canto: Color, contorno: Color, margen_x: float, margen_y: float) -> EstiloPlaca:
	var placa: EstiloPlaca = EstiloPlaca.new()
	placa.cara = cara
	placa.canto = canto
	placa.contorno = contorno
	_margenes(placa, margen_x, margen_y)
	# El canto no cuenta para centrar el contenido.
	placa.content_margin_bottom = margen_y + placa.alto_canto
	return placa


func _tecla(cara: Color, margen_x: float, margen_y: float) -> EstiloPlaca:
	var tecla: EstiloPlaca = _placa(cara, P.CREMA_SOMBRA, P.TINTA, margen_x, margen_y)
	tecla.grosor = 2.0
	tecla.radio = 6.0
	tecla.content_margin_top = margen_y + 1.0
	return tecla


func _boton(tipo: StringName, cara: Color, encima: Color, canto: Color, letra: Color,
		foco: Color, margen_x: float, margen_y: float) -> void:
	var normal: EstiloPlaca = _placa(cara, canto, P.TINTA, margen_x, margen_y)
	normal.alto_canto = 5.0
	normal.content_margin_bottom = margen_y + 5.0
	var sobre: EstiloPlaca = normal.duplicate()
	sobre.cara = encima
	sobre.brillo = 0.4
	var pulsado: EstiloPlaca = normal.duplicate()
	pulsado.hundido = 4.0
	pulsado.alto_canto = 1.0
	pulsado.content_margin_top = margen_y + 4.0
	pulsado.content_margin_bottom = margen_y + 1.0
	var inactivo: EstiloPlaca = normal.duplicate()
	inactivo.cara = P.CREMA_APAGADA
	inactivo.canto = P.CREMA_SOMBRA
	inactivo.contorno = P.TEXTO_APAGADO
	inactivo.brillo = 0.0
	_tema.set_stylebox(&"normal", tipo, normal)
	_tema.set_stylebox(&"hover", tipo, sobre)
	_tema.set_stylebox(&"pressed", tipo, pulsado)
	_tema.set_stylebox(&"hover_pressed", tipo, pulsado)
	_tema.set_stylebox(&"disabled", tipo, inactivo)
	_tema.set_stylebox(&"focus", tipo, _foco(foco))
	for estado: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color",
			&"font_focus_color", &"font_hover_pressed_color"]:
		_tema.set_color(estado, tipo, letra)
	_tema.set_color(&"font_disabled_color", tipo, P.TEXTO_APAGADO)


## Pomo redondo del deslizador; vectorial, para que no se vea borroso al escalar.
func _tirador(color: Color) -> DPITexture:
	return DPITexture.create_from_string(
			("<svg xmlns='http://www.w3.org/2000/svg' width='26' height='26'>"
			+ "<circle cx='13' cy='13' r='11.5' fill='#%s' stroke='#%s' stroke-width='3'/></svg>")
			% [color.to_html(false), P.TINTA.to_html(false)])


func _foco(color: Color) -> EstiloPlaca:
	var foco: EstiloPlaca = EstiloPlaca.new()
	foco.solo_anillo = true
	foco.contorno = P.TINTA
	foco.cara = color
	return foco


func _liso(color: Color, radio: int = 0) -> StyleBoxFlat:
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = color
	estilo.set_corner_radius_all(radio)
	return estilo


func _margenes(estilo: StyleBox, x: float, y: float) -> void:
	estilo.content_margin_left = x
	estilo.content_margin_right = x
	estilo.content_margin_top = y
	estilo.content_margin_bottom = y


func _variante(nombre: StringName, base: StringName, estilos: Dictionary[StringName, StyleBox]) -> void:
	_tema.set_type_variation(nombre, base)
	for estado: StringName in estilos:
		_tema.set_stylebox(estado, nombre, estilos[estado])


func _separar(nombre: StringName, base: StringName, valores: Dictionary[StringName, int]) -> void:
	_tema.set_type_variation(nombre, base)
	for clave: StringName in valores:
		_tema.set_constant(clave, nombre, valores[clave])
