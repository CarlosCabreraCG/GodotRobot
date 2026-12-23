extends RefCounted
## Viste de fabrica de hojalata los solidos de generar_mapa_gris.gd. Solo crea nodos
## visuales: nada de aqui tiene colision.
##
## REGLAS
##   - Lo que se puede tocar no sobresale de su colision: los paneles se meten HUNDIDO hacia
##     dentro y losas, postes y coronas quedan al ras.
##   - Lo que no tiene colision (focos, carteles, engranajes) va por encima de 3,6 m, fuera del
##     alcance de quien salta desde el suelo; la nave, por encima de los muros de 8 m.
##   - Las piezas se agrupan por celdas de 12,5 m: menos llamadas, descarte fuera de camara y
##     menos de 8 luces por grupo, que es el limite de Compatibility.

const Piezas := preload("res://mapas/piezas_repetidas.gd")
const MODELOS := "res://arte/modelos/%s.glb"

const LADO := 25.0
const CELDA := 12.5
const HUNDIDO := 0.1
const LOSA := 0.4
const CORONA := 0.16
const POSTE := 0.16
const RIBETE := 0.12
const PILAR := 0.3
const ALTO_MURO := 8.0
const FONDO_NAVE := 26.6
const TECHO := 15.0

enum Tono { PETROLEO, LATON, CREMA, NARANJA, SUELO, SUELO_B, MURO, NORTE, ESTE, SUR, OESTE,
		AZUL, TORRE, VIOLETA, ESCALON, AZUL_SUELO, TORRE_SUELO, VIOLETA_SUELO, ESCALON_SUELO,
		VENTANA, FOSO, NAVE, LAMPARA, BRASA, PELIGRO = 31 }

## Apagados: lo mas saturado son los jugadores, el robot y los avisos.
const COLORES: Dictionary = {
	Tono.PETROLEO: "16323a", Tono.LATON: "a87f38", Tono.CREMA: "d9c9a8", Tono.NARANJA: "e06c2a",
	Tono.SUELO: "75695a", Tono.SUELO_B: "6d6254", Tono.MURO: "35686a",
	Tono.NORTE: "46607a", Tono.ESTE: "75653f", Tono.SUR: "6e4a52", Tono.OESTE: "40695a",
	Tono.AZUL: "34587e", Tono.TORRE: "8a4e33", Tono.VIOLETA: "5b4470", Tono.ESCALON: "8f7340",
	Tono.AZUL_SUELO: "57708a", Tono.TORRE_SUELO: "87634c", Tono.VIOLETA_SUELO: "6c5f82",
	Tono.ESCALON_SUELO: "a8905e", Tono.VENTANA: "ffdf9e", Tono.FOSO: "5a3a38",
	Tono.NAVE: "2b5058", Tono.LAMPARA: "fff0cc", Tono.BRASA: "ff4a1c",
}
## Zona: [tono de la pared, tono del suelo].
const ZONAS: Dictionary = {
	"suelo": [Tono.FOSO, Tono.SUELO], "muro": [Tono.MURO, Tono.PETROLEO],
	"azul": [Tono.AZUL, Tono.AZUL_SUELO], "naranja": [Tono.TORRE, Tono.TORRE_SUELO],
	"violeta": [Tono.VIOLETA, Tono.VIOLETA_SUELO], "escalon": [Tono.ESCALON, Tono.ESCALON_SUELO],
	"norte": [Tono.NORTE, 0], "este": [Tono.ESTE, 0], "sur": [Tono.SUR, 0], "oeste": [Tono.OESTE, 0],
}

var _dentro: Callable
var _huecos: Array[AABB] = []
var _padre: Node3D
var _material: ShaderMaterial
var _grupos: Dictionary = {}
var _capa: String = "Mapa"


## solidos: [{nombre, tipo, caja, rampa}]. dentro(punto) dice si un punto cae en un solido.
func vestir(raiz: Node3D, solidos: Array[Dictionary], dentro: Callable,
		huecos: Array[AABB]) -> void:
	_dentro = dentro
	_huecos = huecos
	_padre = Node3D.new()
	_padre.name = "Vestido"
	raiz.add_child(_padre)
	_crear_material()
	for solido: Dictionary in solidos:
		var caja: AABB = solido["caja"]
		var tipo: String = solido["tipo"]
		if solido["rampa"] != "":
			_rampa(caja, ZONAS[tipo], solido["rampa"] == "norte")
		elif tipo == "trepable":
			_trepable(caja)
		elif tipo == "muro":
			_muro(caja)
		elif tipo in ["norte", "sur", "este", "oeste"]:
			_limite(caja, ZONAS[tipo][0])
		else:
			_plataforma(caja, ZONAS[tipo], tipo)
	# Esquinas de la sala: tapan la rendija entre los paneles hundidos de dos limites.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_cubo(sx * LADO - 0.12, sx * LADO + 0.12, 0, ALTO_MURO - 0.2, sz * LADO - 0.12, sz * LADO + 0.12, Tono.PETROLEO)
	_sombra(solidos)
	_foso()
	_plaza()
	_parkour()
	_carteles()
	_focos()
	_engranajes()
	_capa = "Nave"
	_nave()
	_volcar()


func _crear_material() -> void:
	_material = ShaderMaterial.new()
	_material.shader = load("res://mapas/hojalata.gdshader")
	var tonos := PackedColorArray()
	tonos.resize(32)
	for tono: int in COLORES:
		tonos[tono] = Color(COLORES[tono] as String)
	_material.set_shader_parameter("tonos", tonos)


# --- Copias ---

func _poner(pieza: String, lugar: Transform3D, tono: int, giro: float = 0.0, fase: float = 0.0,
		emision: float = 0.0) -> void:
	var x: int = clampi(floori((lugar.origin.x + LADO) / CELDA), 0, 3)
	var z: int = clampi(floori((lugar.origin.z + LADO) / CELDA), 0, 3)
	var clave := "%s/%s_%d_%d" % [_capa, pieza, x, z]
	var b: Basis = lugar.basis
	var o: Vector3 = lugar.origin
	var datos: PackedFloat32Array = _grupos.get(clave, PackedFloat32Array())
	datos.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y,
			b.x.z, b.y.z, b.z.z, o.z, tono, giro, fase, emision]))
	_grupos[clave] = datos


func _cubo(x1: float, x2: float, y1: float, y2: float, z1: float, z2: float, tono: int,
		emision: float = 0.0) -> void:
	_poner("cubo", Transform3D(Basis.from_scale(Vector3(x2 - x1, y2 - y1, z2 - z1)),
			Vector3(x1 + x2, y1 + y2, z1 + z2) / 2.0), tono, 0.0, 0.0, emision)


func _volcar() -> void:
	var capas: Dictionary = {}
	for clave: String in _grupos:
		var partes: PackedStringArray = clave.split("/")
		if not capas.has(partes[0]):
			var capa := Node3D.new()
			capa.name = partes[0]
			_padre.add_child(capa)
			capas[partes[0]] = capa
		var pieza: String = partes[1].left(-4)
		var nodo: Node3D = Piezas.new()
		nodo.name = partes[1].to_pascal_case()
		match pieza:
			"cubo": nodo.set("forma", Piezas.Forma.CUBO)
			"cuna": nodo.set("forma", Piezas.Forma.CUNA)
			"losa":
				nodo.set("forma", Piezas.Forma.LOSA)
				nodo.set("modelo", load(MODELOS % "bloque_suelo"))
			_: nodo.set("modelo", load(MODELOS % pieza))
		nodo.set("material", _material)
		nodo.set("copias", _grupos[clave])
		(capas[partes[0]] as Node3D).add_child(nodo)


## Base de una pieza de pared cuyo frente mira hacia la normal.
func _hacia(normal: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(-normal.x, -normal.z))


# --- Solidos ---

func _plataforma(caja: AABB, tonos: Array, tipo: String) -> void:
	var a: Vector3 = caja.position
	var b: Vector3 = caja.end
	var es_suelo: bool = tipo == "suelo"
	if es_suelo:
		a = Vector3(maxf(a.x, -LADO), a.y, maxf(a.z, -LADO))
		b = Vector3(minf(b.x, LADO), b.y, minf(b.z, LADO))
	_losas(a, b, tonos[1], es_suelo)
	_cubo(a.x + 0.05, b.x - 0.05, b.y - LOSA + 0.02, b.y - 0.07, a.z + 0.05, b.z - 0.05, Tono.PETROLEO)
	var alto: float = b.y - LOSA
	if alto - a.y < 0.1:
		return
	var modulo: float = 1.0 if tipo == "escalon" else 2.0
	_caras(a, b, a.y, alto, POSTE, POSTE, tonos[0], modulo)
	for x: float in [a.x, b.x]:
		for z: float in [a.z, b.z]:
			var sx: float = 1.0 if x == b.x else -1.0
			var sz: float = 1.0 if z == b.z else -1.0
			var medio: float = (a.y + alto) / 2.0
			if (_visible(Vector3(x + sx * 0.05, medio, z - sz * 0.05))
					or _visible(Vector3(x - sx * 0.05, medio, z + sz * 0.05))):
				_cubo(minf(x, x - sx * POSTE), maxf(x, x - sx * POSTE), a.y, alto,
						minf(z, z - sz * POSTE), maxf(z, z - sz * POSTE), Tono.PETROLEO)


func _visible(punto: Vector3) -> bool:
	return absf(punto.x) < LADO and absf(punto.z) < LADO and not _dentro.call(punto)


func _losas(a: Vector3, b: Vector3, tono: int, es_suelo: bool) -> void:
	var nx: int = maxi(1, roundi((b.x - a.x) / 2.0))
	var nz: int = maxi(1, roundi((b.z - a.z) / 2.0))
	var paso := Vector3((b.x - a.x) / nx, 0, (b.z - a.z) / nz)
	for i: int in nx:
		for j: int in nz:
			var centro := Vector3(a.x + paso.x * (i + 0.5), b.y, a.z + paso.z * (j + 0.5))
			if _tapado(centro + Vector3.UP * 0.05, Vector3(paso.x, 0, 0), Vector3(0, 0, paso.z)):
				continue
			var canto: bool = false
			for lado: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				var fuera: Vector3 = centro + lado * (lado.abs().dot(paso) / 2.0 + 0.05)
				if not _visible(fuera + Vector3.DOWN * 0.2):
					continue
				canto = true
				if not es_suelo:
					# Ribete claro en los bordes por los que se cae o se salta.
					var largo: Vector3 = Vector3(lado.z, 0, lado.x).abs() * paso
					var medidas: Vector3 = largo + lado.abs() * RIBETE + Vector3.UP * 0.02
					var medio: Vector3 = centro + lado * (lado.abs().dot(paso) - RIBETE) / 2.0
					_poner("cubo", Transform3D(Basis.from_scale(medidas), medio), Tono.CREMA)
			var propio: int = tono + ((i + j) % 2 if es_suelo else 0)
			_poner("bloque_suelo" if canto else "losa", Transform3D(
					Basis.from_scale(Vector3(paso.x / 2.0, 1.0, paso.z / 2.0)), centro), propio)


## Si una pieza de medidas u x v centrada ahi queda del todo dentro de otros solidos.
func _tapado(centro: Vector3, u: Vector3, v: Vector3) -> bool:
	for i: int in 5:
		for j: int in 5:
			if _visible(centro + u * (i - 2) * 0.24 + v * (j - 2) * 0.24):
				return false
	return true


## Paneles en las cuatro caras verticales, hundidos para no pasar de la colision.
func _caras(a: Vector3, b: Vector3, y1: float, y2: float, margen_x: float, margen_z: float,
		tono: int, modulo: float = 2.0) -> void:
	_cara(Vector3(a.x + margen_x, y1, b.z), Vector3.RIGHT, b.x - a.x - margen_x * 2.0, y2 - y1, Vector3.BACK, tono, modulo)
	_cara(Vector3(a.x + margen_x, y1, a.z), Vector3.RIGHT, b.x - a.x - margen_x * 2.0, y2 - y1, Vector3.FORWARD, tono, modulo)
	_cara(Vector3(b.x, y1, a.z + margen_z), Vector3.BACK, b.z - a.z - margen_z * 2.0, y2 - y1, Vector3.RIGHT, tono, modulo)
	_cara(Vector3(a.x, y1, a.z + margen_z), Vector3.BACK, b.z - a.z - margen_z * 2.0, y2 - y1, Vector3.LEFT, tono, modulo)


func _cara(origen: Vector3, avance: Vector3, largo: float, alto: float, normal: Vector3, tono: int,
		modulo: float) -> void:
	if largo < 0.5:
		return
	# Filas de 3 y 2 m, de abajo arriba; en los escalones, chapas cuadradas de 1 m.
	var filas: Array[float] = []
	if modulo < 2.0:
		for i: int in maxi(1, roundi(alto / modulo)):
			filas.append(modulo)
	else:
		var resto: float = alto + 0.45
		while resto >= 1.9:
			var fila: float = 3.0 if resto >= 5.4 or (resto >= 2.9 and resto < 3.9) or (resto >= 4.9) else 2.0
			filas.append(fila)
			resto -= fila
	var suma: float = 0.0
	for fila: float in filas:
		suma += fila
	var columnas: int = maxi(1, roundi(largo / modulo))
	var ancho: float = largo / columnas
	var giro: Basis = _hacia(normal)
	var y: float = 0.0
	for fila: float in filas:
		var alto_fila: float = fila * alto / suma
		for i: int in columnas:
			var base: Vector3 = origen + avance * ancho * (i + 0.5) + Vector3.UP * y
			var centro: Vector3 = base + Vector3.UP * alto_fila / 2.0 + normal * 0.05
			if (_tapado(centro, avance * ancho, Vector3.UP * alto_fila)
					or _huecos.any(func(hueco: AABB) -> bool: return hueco.has_point(centro))):
				continue
			var alta: bool = fila == 3.0
			_poner("panel_pared" if alta else "panel_pared_bajo", Transform3D(giro * Basis.from_scale(
					Vector3(ancho / 2.0, alto_fila / (3.0 if alta else 2.0), 1.0 if modulo == 2.0 else 0.8)),
					base - normal * HUNDIDO), tono)
		y += alto_fila


func _muro(caja: AABB) -> void:
	var a: Vector3 = caja.position
	var b: Vector3 = caja.end
	var alto: float = b.y - CORONA
	var a_lo_largo_de_x: bool = caja.size.x > caja.size.z
	_caras(a, b, a.y, alto, PILAR if a_lo_largo_de_x else 0.3, 0.3 if a_lo_largo_de_x else PILAR, Tono.MURO)
	_cubo(a.x, b.x, alto, b.y, a.z, b.z, Tono.PETROLEO)
	if a.y > 0.5:
		# Dintel. El de un hueco bajo lleva el canto claro: por ahi se pasa deslizandose.
		var bajo: bool = a.y < 1.8
		_cubo(a.x, b.x, a.y, a.y + (0.2 if bajo else 0.1), a.z, b.z, Tono.CREMA if bajo else Tono.PETROLEO)
		if bajo:
			_senalar_hueco(caja)
	for extremo: int in 2:
		var p: Vector3 = a
		var q := Vector3(b.x, alto, b.z)
		if a_lo_largo_de_x:
			p.x = a.x if extremo == 0 else b.x - PILAR
			q.x = p.x + PILAR
		else:
			p.z = a.z if extremo == 0 else b.z - PILAR
			q.z = p.z + PILAR
		var m: float = 0.004
		_cubo(p.x + m, q.x - m, p.y, q.y, p.z + m, q.z - m, Tono.PETROLEO)
		for y: float in [a.y + 0.3, alto - 0.34]:
			_cubo(p.x, q.x, y, y + 0.08, p.z, q.z, Tono.LATON)


func _limite(caja: AABB, tono: int) -> void:
	var centro: Vector3 = caja.get_center()
	var normal := (Vector3(-signf(centro.x), 0, 0) if caja.size.x < caja.size.z
			else Vector3(0, 0, -signf(centro.z)))
	var avance := Vector3(absf(normal.z), 0, absf(normal.x))
	var origen: Vector3 = -normal * LADO - avance * LADO
	_cara(origen, avance, LADO * 2.0, ALTO_MURO - 0.2, normal, tono, 2.0)
	# Cierra la junta entre la ultima losa y el panel hundido.
	var medidas: Vector3 = avance * LADO * 2.0 + normal.abs() * 0.2 + Vector3.UP * 0.3
	_poner("cubo", Transform3D(Basis.from_scale(medidas), -normal * (LADO + 0.08) + Vector3.DOWN * 0.154),
			Tono.PETROLEO)


## Losas inclinadas al ras de la colision y listones antideslizantes: asi se reconocen.
func _rampa(caja: AABB, tonos: Array, al_norte: bool) -> void:
	var largo: float = caja.size.z if al_norte else caja.size.x
	var ancho: float = caja.size.x if al_norte else caja.size.z
	var alto: float = caja.size.y
	var giro := Basis(Vector3.UP, PI / 2.0 if al_norte else 0.0)
	var centro: Vector3 = caja.get_center()
	_poner("cuna", Transform3D(giro * Basis.from_scale(Vector3(largo, alto, ancho - 0.1)),
			centro + Vector3.DOWN * 0.1), tonos[0])
	var cuesta: Basis = giro * Basis(Vector3.BACK, atan2(alto, largo))
	var hipotenusa: float = Vector2(largo, alto).length()
	var filas: int = roundi(hipotenusa / 2.0)
	var columnas: int = roundi(ancho / 2.0)
	var paso := Vector2(hipotenusa / filas, ancho / columnas)
	for i: int in filas:
		for j: int in columnas:
			var local := Vector3(-hipotenusa / 2.0 + paso.x * (i + 0.5), 0, -ancho / 2.0 + paso.y * (j + 0.5))
			_poner("bloque_suelo", Transform3D(cuesta * Basis.from_scale(Vector3(paso.x / 2.0, 1, paso.y / 2.0)),
					centro + cuesta * local), tonos[1])
	# Costillas y zocalo en los costados, al ras de la colision.
	for lado: float in [-1.0, 1.0]:
		var z: float = lado * (ancho / 2.0 - 0.05)
		for i: int in range(1, 4):
			var x: float = -largo / 2.0 + largo * i / 4.0
			var tope: float = alto * i / 4.0 - 0.3
			_poner("cubo", Transform3D(giro * Basis.from_scale(Vector3(0.14, tope, 0.1)),
					centro + giro * Vector3(x, tope / 2.0 - alto / 2.0, z)), Tono.PETROLEO)
		_poner("cubo", Transform3D(giro * Basis.from_scale(Vector3(largo - 1.2, 0.26, 0.1)),
				centro + giro * Vector3(0.6, 0.13 - alto / 2.0, z)), Tono.PETROLEO)
	for i: int in filas * 2:
		var local := Vector3(-hipotenusa / 2.0 + paso.x * (i + 0.5) / 2.0, 0, 0)
		_poner("cubo", Transform3D(cuesta * Basis.from_scale(Vector3(0.1, 0.024, ancho - 0.4)),
				centro + cuesta * local), Tono.CREMA)


## Tablero crema con barrotes naranjas: no hay nada igual en el mapa.
func _trepable(caja: AABB) -> void:
	var a: Vector3 = caja.position
	var b: Vector3 = caja.end
	var en_x: bool = caja.size.x > caja.size.z
	var normal := Vector3.BACK if en_x else Vector3.RIGHT
	if not _dentro.call(caja.get_center() - normal * 0.2):
		normal = -normal
	var giro: Basis = _hacia(normal)
	var ancho: float = caja.size.x if en_x else caja.size.z
	var cara: Vector3 = caja.get_center() + normal * 0.05
	cara.y = a.y
	var pieza := func(x: float, y: float, medidas: Vector3, fondo: float, tono: int) -> void:
		_poner("cubo", Transform3D(giro * Basis.from_scale(medidas),
				cara + giro * Vector3(x, y, fondo + medidas.z / 2.0)), tono)
	var alto: float = b.y - a.y
	pieza.call(0.0, alto / 2.0, Vector3(ancho, alto, 0.04), 0.06, Tono.CREMA)
	for lado: float in [-1.0, 1.0]:
		pieza.call(lado * (ancho / 2.0 - 0.08), alto / 2.0, Vector3(0.16, alto, 0.1), 0.0, Tono.PETROLEO)
	var barrotes: int = roundi(alto / 0.5)
	for i: int in barrotes:
		pieza.call(0.0, (i + 0.5) * alto / barrotes, Vector3(ancho - 0.32, 0.13, 0.095), 0.005, Tono.NARANJA)


## Una sola malla sencilla proyecta toda la sombra. Se encoge en las caras a la vista para
## que los paneles hundidos no queden a oscuras.
func _sombra(solidos: Array[Dictionary]) -> void:
	var obra := SurfaceTool.new()
	obra.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cubo := BoxMesh.new()
	cubo.size = Vector3.ONE
	var cuna := PrismMesh.new()
	cuna.size = Vector3.ONE
	cuna.left_to_right = 1.0
	for solido: Dictionary in solidos:
		if solido["tipo"] == "trepable":
			continue
		var caja: AABB = solido["caja"]
		var m: float = HUNDIDO * 2.0
		if solido["rampa"] != "":
			var al_norte: bool = solido["rampa"] == "norte"
			var medidas := (Vector3(caja.size.z, caja.size.y, caja.size.x - m) if al_norte
					else Vector3(caja.size.x, caja.size.y, caja.size.z - m))
			obra.append_from(cuna, 0, Transform3D(Basis(Vector3.UP, PI / 2.0 if al_norte else 0.0)
					* Basis.from_scale(medidas), caja.get_center() + Vector3.DOWN * 0.08))
			continue
		var a: Vector3 = caja.position
		var b: Vector3 = caja.end - Vector3.UP * 0.06
		var c: Vector3 = caja.get_center()
		var media: Vector3 = caja.size / 2.0
		# Si otro solido tapa toda la cara, se alarga para no dejar una rendija de luz.
		var alto := Vector3(0, caja.size.y, 0)
		var a_lo_ancho := Vector3(caja.size.x, 0, 0)
		var a_lo_hondo := Vector3(0, 0, caja.size.z)
		a.x += -m if _tapado(c + Vector3.LEFT * (media.x + 0.05), a_lo_hondo, alto) else m
		b.x -= -m if _tapado(c + Vector3.RIGHT * (media.x + 0.05), a_lo_hondo, alto) else m
		a.z += -m if _tapado(c + Vector3.FORWARD * (media.z + 0.05), a_lo_ancho, alto) else m
		b.z -= -m if _tapado(c + Vector3.BACK * (media.z + 0.05), a_lo_ancho, alto) else m
		obra.append_from(cubo, 0, Transform3D(Basis.from_scale(b - a), (a + b) / 2.0))
	obra.index()
	var sombra := MeshInstance3D.new()
	sombra.name = "Sombra"
	sombra.mesh = obra.commit()
	sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_padre.add_child(sombra)


# --- Detalles ---

func _foso() -> void:
	# Borde de peligro al ras del hueco, visible tambien desde el lado contrario.
	for borde: Array in [[-10.4, 12.0, 7.6, 8.0], [-10.4, 4.0, 12.2, 12.6], [3.6, 4.0, 12.6, 15.7], [4.0, 12.0, 15.3, 15.7],
			[-10.4, -10.0, 8.0, 12.2]]:
		_cubo(borde[0], borde[1], -0.13, 0.012, borde[2], borde[3], Tono.PELIGRO)
	# Fondo solo visual: quien cae vuelve al mapa antes de llegar.
	_cubo(-10, 12, -8.1, -7.9, 8, 15.3, Tono.BRASA, 0.5)
	var tumbado := Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3.ONE * 2.3)
	for i: int in 7:
		_poner("engranaje", Transform3D(tumbado, Vector3(-8.8 + i * 3.27, -7.0, 10.1)), 0,
				0.35 if i % 2 == 0 else -0.35, 0.0 if i % 2 == 0 else deg_to_rad(18))


## Engranaje de laton incrustado donde aparece el robot. Sobresale 1 cm.
func _plaza() -> void:
	_poner("engranaje", Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(2.6, 2.6, 0.05)),
			Vector3.ZERO), 0, 0.0, 0.0, -0.45)


## Galon pintado en el plano de la base, con la punta hacia su +Y.
func _galon(lugar: Vector3, base: Basis, ancho: float, tono: int) -> void:
	for lado: float in [-1.0, 1.0]:
		var giro: Basis = base * Basis(Vector3.BACK, -lado * deg_to_rad(40))
		_poner("cubo", Transform3D(giro * Basis.from_scale(Vector3(ancho * 0.68, ancho * 0.2, 0.03)),
				lugar + base * Vector3(lado * ancho * 0.24, 0, 0)), tono)


## Galones hacia abajo a los lados del hueco y flechas en el suelo que lo cruzan.
func _senalar_hueco(caja: AABB) -> void:
	var en_x: bool = caja.size.x > caja.size.z
	var centro: Vector3 = caja.get_center()
	for lado: float in [-1.0, 1.0]:
		var normal: Vector3 = (Vector3.BACK if en_x else Vector3.RIGHT) * lado
		var cara: Vector3 = Vector3(centro.x, 0, centro.z) + normal * 0.3
		_rotulo("DESLIZA", cara + Vector3.UP * 2.1, normal, 0.3)
		var suelo := Basis(Vector3.UP.cross(normal), -normal, Vector3.UP)
		for i: int in 2:
			_galon(cara + normal * (0.5 + i * 0.55), suelo, 1.1, Tono.CREMA)


func _parkour() -> void:
	# Pozo de salto de pared: galones que suben alternando de muro.
	for i: int in 6:
		var en_torre: bool = i % 2 == 0
		var normal := Vector3.FORWARD if en_torre else Vector3.BACK
		var z: float = -19.0 if en_torre else -21.3
		var base := Basis(Vector3.UP.cross(normal), Vector3.UP, normal)
		_galon(Vector3(9, 1.0 + i * 0.95, z) , base, 1.3, Tono.CREMA)
	# Carrera hacia el tramo ancho del foso.
	var hacia_sur := Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
	for i: int in 4:
		_galon(Vector3(8, 0, 2.6 + i * 1.4), hacia_sur, 1.6, Tono.CREMA)


## Texto pintado sobre una placa al ras de la pared.
func _rotulo(texto: String, lugar: Vector3, normal: Vector3, alto: float, claro: bool = true) -> void:
	var ancho: float = alto * (0.8 * texto.length() + 0.7)
	var giro: Basis = _hacia(normal)
	_poner("cubo", Transform3D(giro * Basis.from_scale(Vector3(ancho, alto * 1.5, 0.08)),
			lugar - normal * 0.055), Tono.PETROLEO)
	_poner("cubo", Transform3D(giro * Basis.from_scale(Vector3(ancho - 0.14, alto * 1.5 - 0.14, 0.08)),
			lugar - normal * 0.045), Tono.CREMA if claro else Tono.PETROLEO)
	var rotulo := Label3D.new()
	rotulo.name = "Rotulo" + texto.to_pascal_case()
	rotulo.text = texto
	var fuente := FontVariation.new()
	fuente.variation_embolden = 1.1
	rotulo.font = fuente
	rotulo.font_size = 96
	rotulo.outline_size = 0
	rotulo.pixel_size = alto / 78.0
	rotulo.modulate = Color("10242a") if claro else Color("e6d6b4")
	rotulo.shaded = true
	rotulo.double_sided = false
	rotulo.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	rotulo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	rotulo.transform = Transform3D(Basis(Vector3.UP, atan2(normal.x, normal.z)), lugar + normal * 0.002)
	_padre.add_child(rotulo, true)


func _carteles() -> void:
	for x: float in [-13.0, 13.0]:
		_rotulo("NORTE", Vector3(x, 6.9, -LADO), Vector3.BACK, 0.95)
		_rotulo("SUR", Vector3(x, 6.9, LADO), Vector3.FORWARD, 0.95)
		_rotulo("OESTE", Vector3(-LADO, 6.9, x), Vector3.RIGHT, 0.95)
		_rotulo("ESTE", Vector3(LADO, 6.9, x), Vector3.LEFT, 0.95)
	_rotulo("TERRAZA AZUL", Vector3(-12.1, 1.95, -10), Vector3.BACK, 0.42)
	_rotulo("TERRAZA AZUL", Vector3(-20, 1.95, -14.5), Vector3.LEFT, 0.5)
	_rotulo("TORRE NARANJA", Vector3(6, 4.6, -14.5), Vector3.LEFT, 0.62)
	_rotulo("TORRE NARANJA", Vector3(19, 4.6, -14.5), Vector3.RIGHT, 0.62)
	_rotulo("VIOLETA", Vector3(12, 1.95, -1.2), Vector3.LEFT, 0.5)
	_rotulo("VIOLETA", Vector3(19, 1.95, 6), Vector3.RIGHT, 0.5)
	# Flechas hacia las subidas. Lugar, normal y hacia donde apuntan.
	for dato: Array in [
			[Vector3(-LADO, 4.2, 1), Vector3.RIGHT, Vector3.FORWARD],
			[Vector3(LADO, 4.2, 18), Vector3.LEFT, Vector3.FORWARD],
			[Vector3(-5.2, 4.1, -4.7), Vector3.BACK, Vector3.LEFT],
			[Vector3(5.7, 4.1, -2.2), Vector3.LEFT, Vector3.FORWARD],
			[Vector3(5.2, 4.1, 16.7), Vector3.FORWARD, Vector3.RIGHT]]:
		var giro: Basis = _hacia(dato[1])
		if (giro * Vector3.RIGHT).dot(dato[2]) < 0.0:
			giro = giro * Basis(Vector3.BACK, PI)
		_poner("cartel_senal", Transform3D(giro, (dato[0] as Vector3) - (dato[1] as Vector3) * 0.02), 0)


## Focos con luz calida y sin sombra: marcan zonas sin que ninguna dependa de ellos.
func _focos() -> void:
	var luces := Node3D.new()
	luces.name = "Luces"
	_padre.add_child(luces)
	for dato: Array in [
			[Vector3(-3.5, 4.3, -4.7), Vector3.BACK], [Vector3(5.7, 4.3, 0), Vector3.LEFT],
			[Vector3(-11.7, 4.3, 1.5), Vector3.RIGHT], [Vector3(-17.3, 4.3, 7), Vector3.LEFT],
			[Vector3(-11.5, 4.3, 15.7), Vector3.FORWARD], [Vector3(8, 4.3, 16.7), Vector3.FORWARD],
			[Vector3(-9.3, 4.3, 19), Vector3.LEFT], [Vector3(0.3, 4.3, 22), Vector3.RIGHT],
			[Vector3(17.3, 4.3, 20.2), Vector3.RIGHT], [Vector3(-6, 4.9, -25), Vector3.BACK],
			[Vector3(9, 4.9, -25), Vector3.BACK], [Vector3(25, 4.9, -2), Vector3.LEFT],
			[Vector3(-25, 4.9, -8), Vector3.RIGHT]]:
		var normal: Vector3 = dato[1]
		_poner("foco", Transform3D(_hacia(normal), (dato[0] as Vector3) - normal * 0.07), 0)
		_luz(luces, (dato[0] as Vector3) + normal * 1.6 + Vector3.DOWN * 0.9)
	# Bajo el puente, pegada a la losa.
	_cubo(0.2, 1.8, 5.5, 5.62, -16.7, -16.3, Tono.LAMPARA, 1.0)
	_luz(luces, Vector3(1, 4.6, -16.5))


func _luz(padre: Node3D, lugar: Vector3) -> void:
	var luz := OmniLight3D.new()
	luz.name = "Luz"
	luz.position = lugar
	luz.light_color = Color("ffc878")
	luz.light_energy = 2.2
	luz.light_specular = 0.3
	luz.omni_range = 9.0
	luz.omni_attenuation = 0.9
	padre.add_child(luz, true)


## Trenes de engranajes lentos en lo alto de los limites.
func _engranajes() -> void:
	for dato: Array in [
			[Vector3(-LADO, 6.75, 0), Vector3.RIGHT], [Vector3(LADO, 6.75, 0), Vector3.LEFT],
			[Vector3(0, 6.75, LADO), Vector3.FORWARD], [Vector3(-5, 6.75, -LADO), Vector3.BACK]]:
		var normal: Vector3 = dato[1]
		var giro: Basis = _hacia(normal)
		for i: int in 3:
			_poner("engranaje", Transform3D(giro * Basis.from_scale(Vector3(1.2, 1.2, 1.0)),
					(dato[0] as Vector3) + giro * Vector3((i - 1) * 1.72, 0, 0.0)), 0,
					0.3 if i % 2 == 0 else -0.3, 0.0 if i % 2 == 0 else deg_to_rad(18))


## Parte alta de la fabrica, inalcanzable: repisa, ventanales, vigas y lamparas.
func _nave() -> void:
	var azar := RandomNumberGenerator.new()
	azar.seed = 7
	for k: int in 4:
		var giro := Basis(Vector3.UP, k * PI / 2.0)
		var pieza := func(x: float, y1: float, y2: float, ancho: float, d1: float, d2: float, tono: int,
				emision: float = 0.0) -> void:
			# d es la distancia al centro del mapa.
			_poner("cubo", Transform3D(giro * Basis.from_scale(Vector3(ancho, y2 - y1, d2 - d1)),
					giro * Vector3(x, (y1 + y2) / 2.0, -(d1 + d2) / 2.0)), tono, 0.0, 0.0, emision)
		pieza.call(0.0, ALTO_MURO - 0.2, ALTO_MURO, 53.2, LADO, FONDO_NAVE, Tono.PETROLEO)
		# Muy profundo: si la camara lo atraviesa queda dentro y no tapa nada.
		pieza.call(0.0, ALTO_MURO, TECHO, 53.2, FONDO_NAVE, FONDO_NAVE + 6.0, Tono.NAVE)
		for i: int in 8:
			var x: float = -21.875 + i * 6.25
			pieza.call(x, 9.6, 13.2, 4.4, FONDO_NAVE - 0.06, FONDO_NAVE + 0.1, Tono.PETROLEO)
			for c: int in 3:
				for f: int in 2:
					pieza.call(x + (c - 1) * 1.38, 9.75 + f * 1.7, 11.35 + f * 1.7, 1.26,
							FONDO_NAVE - 0.08, FONDO_NAVE, Tono.VENTANA, 0.75)
			pieza.call(x - 3.125, ALTO_MURO, TECHO, 0.5, FONDO_NAVE - 0.3, FONDO_NAVE, Tono.PETROLEO)
		for i: int in 25:
			_poner("barandilla", Transform3D(giro, giro * Vector3(-24 + i * 2.0, ALTO_MURO, -LADO - 0.2)), 0)
		# Almacen en la repisa: tuberia a un lado y cajas y bidones al otro.
		for i: int in 11:
			_poner("tuberia_recta", Transform3D(giro, giro * Vector3(-24 + i * 2.0, ALTO_MURO + 0.27, -26.1)), Tono.MURO)
		var x: float = 0.5
		while x < 23.0:
			var bidon: bool = azar.randf() < 0.45
			_poner("bidon" if bidon else "caja_juguetes", Transform3D(giro * Basis(Vector3.UP,
					PI + azar.randf_range(-0.25, 0.25)), giro * Vector3(x, ALTO_MURO, -26.0)), Tono.MURO)
			x += azar.randf_range(1.4, 3.2)
	_capa = "Techo"
	for i: int in 4:
		var z: float = -18.75 + i * 12.5
		_cubo(-32, 32, TECHO - 0.5, TECHO, z - 0.2, z + 0.2, Tono.NAVE)
		_cubo(-32, 32, TECHO + 0.9, TECHO + 1.2, z - 0.2, z + 0.2, Tono.NAVE)
		for j: int in 4:
			var x: float = -18.75 + j * 12.5
			_cubo(x - 0.03, x + 0.03, 14.0, TECHO, z - 0.03, z + 0.03, Tono.PETROLEO)
			_cubo(x - 1.3, x + 1.3, 13.85, 14.05, z - 0.3, z + 0.3, Tono.PETROLEO)
			_cubo(x - 1.2, x + 1.2, 13.78, 13.86, z - 0.22, z + 0.22, Tono.LAMPARA, 1.0)
