extends RefCounted
## Quien es quien: nombre, simbolo y color de cada id. Lo alimenta el HUD con
## Eventos.jugadores_cambio. Recuerda a los que se van, para los resultados.

const NOMBRES: Array[String] = ["Estrella", "Rayo", "Trébol", "Corona"]
const SIN_INDICE: int = -1

static var _indices: Dictionary[int, int] = {}
static var _presentes: Array[int] = []
static var _anfitrion_id: int = Tipos.NADIE


static func olvidar() -> void:
	_indices.clear()
	_presentes.clear()
	_anfitrion_id = Tipos.NADIE


static func actualizar(jugadores: Array[Dictionary]) -> void:
	_presentes.clear()
	_anfitrion_id = Tipos.NADIE
	var orden: Array[Dictionary] = jugadores.duplicate()
	orden.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["indice"] < b["indice"])
	for jugador: Dictionary in orden:
		_indices[jugador["id"]] = jugador["indice"]
		_presentes.append(jugador["id"])
		if jugador["es_anfitrion"]:
			_anfitrion_id = jugador["id"]


## Ids por orden de puesto.
static func presentes() -> Array[int]:
	return _presentes


static func es_anfitrion(id: int) -> bool:
	return id != Tipos.NADIE and id == _anfitrion_id


static func soy_anfitrion() -> bool:
	return Red.es_anfitrion() if _anfitrion_id == Tipos.NADIE else es_anfitrion(Red.id_local())


static func indice(id: int) -> int:
	return _indices.get(id, SIN_INDICE)


## Nombre para mostrar: "Tú" si es el jugador de esta pantalla.
static func nombre(id: int) -> String:
	if id == Tipos.NADIE:
		return _traducir("Nadie")
	return _traducir("Tú") if id == Red.id_local() else nombre_propio(id)


## El nombre del simbolo, aunque sea el jugador de esta pantalla.
static func nombre_propio(id: int) -> String:
	var puesto: int = indice(id)
	return _traducir("Jugador" if puesto == SIN_INDICE else NOMBRES[puesto % NOMBRES.size()])


static func _traducir(texto: String) -> String:
	return TranslationServer.translate(texto)
