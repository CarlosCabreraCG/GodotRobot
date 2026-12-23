extends RefCounted
## Pacto del jugador de esta pantalla. Es secreto: solo llega a sus dos miembros.
## Lo alimenta el HUD con las senales de "Eventos".

const Jugadores := preload("res://interfaz/jugadores.gd")

static var _companero_id: int = Tipos.NADIE
## Id -> instante (ms) en que se podra volver a pactar.
static var _bloqueos: Dictionary[int, int] = {}


static func olvidar() -> void:
	_companero_id = Tipos.NADIE
	_bloqueos.clear()


static func al_hacerse(companero_id: int) -> void:
	_companero_id = companero_id


static func al_terminar(_id: int, _fin: Tipos.FinPacto, _autor_id: int) -> void:
	_companero_id = Tipos.NADIE


static func al_bloquear(companero_id: int, duracion: float) -> void:
	_bloqueos[companero_id] = Time.get_ticks_msec() + roundi(duracion * 1000.0)


static func companero() -> int:
	return _companero_id


static func es_companero(id: int) -> bool:
	return id != Tipos.NADIE and id == _companero_id


## Segundos hasta poder pactar otra vez con ese jugador.
static func espera(id: int) -> int:
	return maxi(0, ceili((_bloqueos.get(id, 0) - Time.get_ticks_msec()) / 1000.0))


## Con menos jugadores no hay pactos y no se ofrecen.
static func disponible() -> bool:
	return Jugadores.presentes().size() >= Valores.JUGADORES_PACTO


static func hay_con_quien() -> bool:
	return disponible() and Jugadores.presentes().any(
			func(id: int) -> bool: return id != Red.id_local() and espera(id) == 0)
