extends "res://pruebas/caso.gd"
## Recargas del interruptor y del golpe (DISENO.md 4, CONTRATO.md "Recargas").

const A = Tipos.Accion
const CON_RECARGA: Dictionary = {
	A.LLAMAR: Valores.RECARGA_INTERRUPTOR,
	A.GOLPEAR: Valores.RECARGA_GOLPE,
}

var r: Recargas

func antes() -> void:
	r = Recargas.new()

func _restante(id: int, accion: A, esperado: float, mensaje: String) -> void:
	var real: float = r.restante(id, accion)
	comprobar(absf(real - esperado) < 0.001, "%s: esperado %.3f, real %.3f" % [mensaje, esperado, real])

func prueba_todo_disponible_al_empezar() -> void:
	for accion: A in A.values():
		igual(r.disponible(1, accion), true, "disponible %s" % A.find_key(accion))
		_restante(1, accion, 0.0, "restante %s" % A.find_key(accion))

func prueba_gastar_y_recuperar() -> void:
	for accion: A in CON_RECARGA:
		var duracion: float = CON_RECARGA[accion]
		var texto: String = A.find_key(accion)
		r.gastar(1, accion)
		igual(r.disponible(1, accion), false, texto + " recien gastada")
		_restante(1, accion, duracion, texto + " recien gastada")
		r.avanzar(duracion - 0.01)
		igual(r.disponible(1, accion), false, texto + " justo antes")
		_restante(1, accion, 0.01, texto + " justo antes")
		r.avanzar(0.02)
		igual(r.disponible(1, accion), true, texto + " cumplida")
		_restante(1, accion, 0.0, texto + " nunca negativa")
		r.gastar(1, accion)
		_restante(1, accion, duracion, texto + " se puede gastar otra vez entera")

func prueba_jugadores_independientes() -> void:
	r.gastar(1, A.LLAMAR)
	r.avanzar(10.0)
	igual(r.disponible(2, A.LLAMAR), true, "el otro jugador puede llamar")
	r.gastar(2, A.LLAMAR)
	_restante(1, A.LLAMAR, Valores.RECARGA_INTERRUPTOR - 10.0, "jugador 1")
	_restante(2, A.LLAMAR, Valores.RECARGA_INTERRUPTOR, "jugador 2")
	r.avanzar(Valores.RECARGA_INTERRUPTOR - 10.0 + 0.01)
	igual(r.disponible(1, A.LLAMAR), true, "jugador 1 recuperado")
	igual(r.disponible(2, A.LLAMAR), false, "jugador 2 aun no")

func prueba_acciones_independientes() -> void:
	r.gastar(1, A.GOLPEAR)
	igual(r.disponible(1, A.LLAMAR), true, "golpear no gasta la llamada")
	r.gastar(1, A.LLAMAR)
	r.avanzar(Valores.RECARGA_GOLPE + 0.01)
	igual(r.disponible(1, A.GOLPEAR), true, "golpe recuperado")
	igual(r.disponible(1, A.LLAMAR), false, "llamada pendiente")

func prueba_acciones_sin_recarga() -> void:
	for accion: A in A.values():
		if CON_RECARGA.has(accion):
			continue
		r.gastar(1, accion)
		igual(r.disponible(1, accion), true, "%s no tiene recarga" % A.find_key(accion))
		_restante(1, accion, 0.0, "%s no tiene recarga" % A.find_key(accion))

func prueba_pasos_pequenos() -> void:
	r.gastar(1, A.GOLPEAR)
	var pasos: int = 0
	while not r.disponible(1, A.GOLPEAR) and pasos < 200:
		r.avanzar(1.0 / 60.0)
		pasos += 1
	comprobar(absi(pasos - 90) <= 1, "el golpe tarda 90 pasos de 1/60 s: real %d" % pasos)
