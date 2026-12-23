extends Node
## Une Mecanismos con el mapa y la red. En el anfitrion valida quien acciona y difunde los
## cambios; en todas las instancias los aplica a los nodos del grupo "mecanismo", cuyo
## comportamiento esta en CONTRATO.md.

var partida: Partida

var _reglas: Mecanismos = Mecanismos.new()
## numero -> nodo.
var _nodos: Dictionary[int, Node3D] = {}
## Ultimo [numero, disponible] anunciado en Eventos.mecanismo_cercano.
var _anunciado: Array = [-1, false]


func _ready() -> void:
	for nodo: Node in get_tree().get_nodes_in_group(&"mecanismo"):
		if _reglas.registrar(nodo.numero, nodo.tipo):
			_nodos[nodo.numero] = nodo
		else:
			push_error("Mecanismo %s: numero repetido o tipo desconocido." % nodo.get_path())
	if Red.es_anfitrion():
		_reglas.cambiado.connect(func(numero: int, _activo: bool, _restante: float) -> void:
			Red.difundir_evento(&"mecanismo", _reglas.datos(numero)))


# --- Anfitrion ---

func accionar(jugador: Jugador) -> bool:
	var numero: int = mas_cercano(jugador)
	if numero < 0:
		return false
	var nodo: Node3D = _nodos[numero]
	return _reglas.accionar(numero, not nodo.has_method(&"despejado") or nodo.despejado())


func reiniciar() -> void:
	_reglas.reiniciar()


func instantanea() -> Array[Dictionary]:
	var datos: Array[Dictionary] = []
	for numero: int in _nodos:
		datos.append(_reglas.datos(numero))
	return datos


# --- Todas las instancias ---

func avanzar(delta: float) -> void:
	_reglas.avanzar(delta)


## Devuelve false si el evento no es de un mecanismo.
func recibir(nombre: StringName, datos: Dictionary) -> bool:
	if nombre != &"mecanismo":
		return false
	aplicar(datos)
	return true


func aplicar(datos: Dictionary) -> void:
	var numero: int = datos["numero"]
	if not _nodos.has(numero):
		return
	if not Red.es_anfitrion():
		_reglas.sincronizar(datos)
	# Lo que falta para que cambie: volver al reposo o, ya en el, terminar la recarga.
	_nodos[numero].fijar(datos["activo"], maxf(datos["restante"], datos["recarga"]))


## El que puede accionar desde donde esta, o -1. Prefiere uno disponible.
func mas_cercano(jugador: Jugador) -> int:
	var elegido: int = -1
	var mejor: float = INF
	for numero: int in _nodos:
		for punto: Vector3 in _nodos[numero].puntos():
			var distancia: float = jugador.posicion_confirmada().distance_to(punto)
			if not _reglas.disponible(numero):
				distancia += Valores.DISTANCIA_ACCIONAR * 2.0
			if distancia < mejor and partida.al_alcance(jugador, punto, Valores.ALTURA_JUGADOR, Valores.DISTANCIA_ACCIONAR):
				mejor = distancia
				elegido = numero
	return elegido


## Lo que el jugador local tiene a mano. Emite solo los cambios.
func anunciar_cercano(jugador: Jugador, permitido: bool) -> void:
	var numero: int = mas_cercano(jugador) if permitido else -1
	var anuncio: Array = [numero, _reglas.disponible(numero)]
	if anuncio != _anunciado:
		_anunciado = anuncio
		Eventos.mecanismo_cercano.emit(numero, _reglas.tipo(numero), anuncio[1])


## Velocidad que dan las cintas a lo que este apoyado ahi.
func empuje_en(posicion: Vector3) -> Vector3:
	var total: Vector3 = Vector3.ZERO
	for nodo: Node3D in _nodos.values():
		total += nodo.empuje_en(posicion)
	return total


func vapor_en(posicion: Vector3) -> bool:
	return _nodos.values().any(func(nodo: Node3D) -> bool: return nodo.vapor_en(posicion))
