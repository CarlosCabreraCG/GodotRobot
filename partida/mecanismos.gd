class_name Mecanismos
extends RefCounted
## Reglas de puertas, cintas y vapores, sin nodos ni red. Decide el anfitrion; las demas
## instancias copian cada cambio con sincronizar() y solo cuentan el tiempo que falta.
##
## Puerta y vapor vuelven solos al reposo, y entonces empieza su recarga. La cinta
## conserva el sentido hasta que alguien la vuelve a accionar.

## Tambien al volver solo al reposo. "restante" es lo que le queda activo, o 0.
signal cambiado(numero: int, activo: bool, restante: float)

const PUERTA: StringName = &"puerta"
const CINTA: StringName = &"cinta"
const VAPOR: StringName = &"vapor"
const _DURACIONES: Dictionary[StringName, float] = {
	PUERTA: Valores.DURACION_PUERTA_CERRADA, CINTA: 0.0, VAPOR: Valores.DURACION_VAPOR}
const _RECARGAS: Dictionary[StringName, float] = {
	PUERTA: Valores.RECARGA_PUERTA, CINTA: Valores.RECARGA_CINTA, VAPOR: Valores.RECARGA_VAPOR}
## Tolerancia de redondeo al sumar muchos pasos de tiempo.
const _EPSILON: float = 0.0001

## numero -> {"tipo", "activo", "restante", "recarga"}.
var _estados: Dictionary[int, Dictionary] = {}


func registrar(numero: int, tipo: StringName) -> bool:
	if _estados.has(numero) or not _DURACIONES.has(tipo):
		return false
	_estados[numero] = {"tipo": tipo, "activo": false, "restante": 0.0, "recarga": 0.0}
	return true


func numeros() -> Array[int]:
	return _estados.keys()


func tipo(numero: int) -> StringName:
	return _estados[numero]["tipo"] if _estados.has(numero) else &""


func activo(numero: int) -> bool:
	return _estados.has(numero) and _estados[numero]["activo"]


func disponible(numero: int) -> bool:
	if not _estados.has(numero):
		return false
	var estado: Dictionary = _estados[numero]
	return estado["recarga"] <= 0.0 and estado["restante"] <= 0.0


## "despejado" es falso si alguien ocupa el hueco de la puerta: entonces no gasta nada.
func accionar(numero: int, despejado: bool = true) -> bool:
	if not disponible(numero) or not despejado:
		return false
	var estado: Dictionary = _estados[numero]
	if estado["tipo"] == CINTA:
		_cambiar(numero, not estado["activo"], 0.0, Valores.RECARGA_CINTA)
	else:
		_cambiar(numero, true, _DURACIONES[estado["tipo"]], 0.0)
	return true


func avanzar(delta: float) -> void:
	for numero: int in _estados:
		var estado: Dictionary = _estados[numero]
		var falta: float = maxf(delta, 0.0)
		if estado["restante"] > 0.0:
			var paso: float = minf(falta, estado["restante"])
			falta -= paso
			estado["restante"] -= paso
			if estado["restante"] <= _EPSILON:
				_cambiar(numero, false, 0.0, _RECARGAS[estado["tipo"]])
		estado["recarga"] -= falta
		if estado["recarga"] <= _EPSILON:
			estado["recarga"] = 0.0


## Nueva ronda: todos en reposo y sin recarga.
func reiniciar() -> void:
	for numero: int in _estados:
		if not disponible(numero) or activo(numero):
			_cambiar(numero, false, 0.0, 0.0)


## Lo que necesita otra instancia para tener el mismo estado.
func datos(numero: int) -> Dictionary:
	var estado: Dictionary = _estados[numero]
	return {"numero": numero, "activo": estado["activo"], "restante": estado["restante"],
			"recarga": estado["recarga"]}


## Copia lo decidido por el anfitrion, sin emitir nada.
func sincronizar(copia: Dictionary) -> void:
	if _estados.has(copia["numero"]):
		_estados[copia["numero"]].merge({"activo": copia["activo"], "restante": copia["restante"],
				"recarga": copia["recarga"]}, true)


func _cambiar(numero: int, nuevo: bool, restante: float, recarga: float) -> void:
	var estado: Dictionary = _estados[numero]
	estado["activo"] = nuevo
	estado["restante"] = restante
	estado["recarga"] = recarga
	cambiado.emit(numero, nuevo, restante)
