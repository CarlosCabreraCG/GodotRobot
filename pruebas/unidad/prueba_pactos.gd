extends "res://pruebas/caso.gd"
## Reglas y secreto de los pactos (DISENO.md 5; CONTRATO.md "Pactos").

const Fin = Tipos.FinPacto
const NADIE: int = Tipos.NADIE

var p: Pactos
## Lo enviado, en orden: [para, nombre, datos].
var avisos: Array = []

func antes() -> void:
	p = Pactos.new()
	p.aviso.connect(func(para: int, nombre: StringName, datos: Dictionary) -> void:
		avisos.append([para, nombre, datos]))

func despues() -> void:
	p = null

func _cerca(ids: Array) -> Array[int]:
	var cercanos: Array[int] = []
	cercanos.assign(ids)
	return cercanos

func _para(id: int, nombre: StringName) -> Array:
	return avisos.filter(func(a: Array) -> bool: return a[0] == id and a[1] == nombre).map(
		func(a: Array) -> Dictionary: return a[2])

func _unir(uno: int, otro: int, jugadores: int = 4) -> void:
	p.pactar(uno, _cerca([otro]), jugadores)
	p.pactar(otro, _cerca([uno]), jugadores)

func prueba_proponer_y_aceptar() -> void:
	igual(p.pactar(1, _cerca([2, 3]), 3), true, "propone")
	igual(p.companero(1), NADIE, "aun sin pacto")
	for id: int in [1, 2]:
		igual(_para(id, Pactos.PROPUESTO), [{"de": 1, "a": 2, "duracion": Valores.DURACION_PROPUESTA}], "propuesta para %d" % id)
	igual(p.pactar(2, _cerca([1]), 3), true, "acepta")
	igual([p.companero(1), p.companero(2)], [2, 1], "unidos")
	igual([_para(1, Pactos.HECHO), _para(2, Pactos.HECHO)], [[{"companero": 2}], [{"companero": 1}]], "avisados")
	igual(_para(3, Pactos.HECHO) + _para(3, Pactos.PROPUESTO), [], "el tercero no sabe nada")

func prueba_exige_tres_jugadores_y_cercania() -> void:
	igual(p.pactar(1, _cerca([2]), 2), false, "con dos no")
	igual(p.pactar(1, _cerca([]), 4), false, "sin nadie cerca")
	igual(avisos, [], "ni un aviso")

func prueba_aceptar_exige_seguir_cerca() -> void:
	p.pactar(1, _cerca([2]), 3)
	p.pactar(2, _cerca([]), 3)
	igual(p.companero(2), NADIE, "lejos no acepta")

func prueba_la_propuesta_caduca() -> void:
	p.pactar(1, _cerca([2]), 3)
	igual(p.pactar(1, _cerca([2]), 3), false, "no se repite")
	p.avanzar(Valores.DURACION_PROPUESTA - 0.01)
	igual(_para(2, Pactos.CERRADA), [], "justo antes")
	p.avanzar(0.02)
	for id: int in [1, 2]:
		igual(_para(id, Pactos.CERRADA), [{"de": 1, "a": 2}], "caduca para %d" % id)
	p.pactar(2, _cerca([1]), 3)
	igual(p.companero(2), NADIE, "tarde: ahora propone el otro")
	igual(_para(1, Pactos.PROPUESTO).size(), 2, "propuesta nueva")

func prueba_proponer_a_otro_retira_la_anterior() -> void:
	p.pactar(1, _cerca([2]), 4)
	p.pactar(1, _cerca([3]), 4)
	igual(_para(2, Pactos.CERRADA).size(), 1, "se retira")
	p.pactar(2, _cerca([1]), 4)
	igual(p.companero(1), NADIE, "ya no se puede aceptar")
	p.pactar(3, _cerca([1]), 4)
	igual(p.companero(1), 3, "vale la segunda")

func prueba_romper_y_esperar() -> void:
	_unir(1, 2)
	igual(p.pactar(2, _cerca([]), 4), true, "se rompe desde lejos")
	igual(p.companero(1), NADIE, "sin pacto")
	igual(_para(1, Pactos.TERMINADO), [{"companero": 2, "fin": Fin.ROTO, "autor": 2}], "sabe quien lo rompio")
	igual(_para(2, Pactos.TERMINADO), [{"companero": 1, "fin": Fin.ROTO, "autor": 2}], "y quien lo rompe")
	for id: int in [1, 2]:
		igual(_para(id, Pactos.BLOQUEADO).size(), 1, "espera para %d" % id)
	avisos.clear()
	p.avanzar(10.0)
	igual(p.pactar(1, _cerca([2]), 4), false, "bloqueados")
	igual(avisos, [[1, Pactos.BLOQUEADO, {"companero": 2, "duracion": Valores.ESPERA_REPETIR_PACTO - 10.0}]], "solo se le recuerda a el")
	igual(p.pactar(1, _cerca([2, 3]), 4), true, "con otro si")
	p.avanzar(Valores.ESPERA_REPETIR_PACTO - 10.0)
	igual(p.pactar(1, _cerca([2]), 4), true, "pasado el tiempo, de nuevo")

func prueba_uno_por_jugador() -> void:
	_unir(1, 2)
	avisos.clear()
	igual(p.pactar(3, _cerca([1, 2]), 4), false, "nadie libre")
	igual(p.pactar(3, _cerca([1, 4]), 4), true, "pasa al siguiente")
	igual(avisos.map(func(a: Array) -> int: return a[0]), [3, 4], "sin avisar a los que ya tienen")

## Quien propuso a alguien que pacta con otro no debe deducirlo.
func prueba_no_se_delata_al_que_propuso() -> void:
	p.pactar(3, _cerca([2]), 4)
	p.pactar(1, _cerca([2]), 4)
	avisos.clear()
	p.pactar(2, _cerca([1, 3]), 4)
	igual(p.companero(2), 1, "acepta al mas cercano")
	igual(avisos.filter(func(a: Array) -> bool: return a[0] == 3), [], "el tercero no recibe nada")
	igual(_para(2, Pactos.CERRADA).size(), 2, "el que acepta deja de ver las dos")
	p.avanzar(Valores.DURACION_PROPUESTA)
	igual(_para(3, Pactos.CERRADA), [{"de": 3, "a": 2}], "caduca a su hora")
	igual(_para(2, Pactos.CERRADA).size(), 2, "sin repetirlo")

func prueba_bajas() -> void:
	_unir(1, 2)
	p.pactar(3, _cerca([4]), 4)
	p.retirar_jugador(1, 3)
	igual(_para(2, Pactos.TERMINADO), [{"companero": 1, "fin": Fin.BAJA, "autor": NADIE}], "se va un miembro")
	igual(_para(2, Pactos.BLOQUEADO), [], "sin espera")
	p.retirar_jugador(4, 3)
	igual(_para(3, Pactos.CERRADA).size(), 1, "se va a quien proponia")

func prueba_menos_de_tres_lo_acaba() -> void:
	_unir(1, 2, 3)
	p.retirar_jugador(3, 2)
	igual([p.companero(1), p.companero(2)], [NADIE, NADIE], "se acaba")
	for id: int in [1, 2]:
		igual(_para(id, Pactos.TERMINADO), [{"companero": 3 - id, "fin": Fin.BAJA, "autor": NADIE}], "baja para %d" % id)
	igual(_para(1, Pactos.BLOQUEADO), [], "sin espera")
	avisos.clear()
	_unir(1, 2, 4)
	p.retirar_jugador(3, 3)
	igual(p.companero(1), 2, "con tres sigue")

func prueba_fin_de_ronda() -> void:
	_unir(1, 2)
	p.pactar(3, _cerca([4]), 4)
	p.acabar_ronda()
	for id: int in [1, 2]:
		igual(_para(id, Pactos.TERMINADO).size(), 1, "una vez para %d" % id)
	igual(_para(1, Pactos.TERMINADO)[0], {"companero": 2, "fin": Fin.FIN_RONDA, "autor": NADIE}, "motivo")
	igual(_para(4, Pactos.CERRADA).size(), 1, "propuestas cerradas")
	_unir(1, 2)
	p.pactar(1, _cerca([]), 4)
	p.acabar_ronda()
	igual(p.pactar(1, _cerca([2]), 4), false, "la espera sigue en la ronda siguiente")
	p.reiniciar()
	igual(p.pactar(1, _cerca([2]), 4), true, "en la sala se olvida")

## En cualquier secuencia, cada aviso habla de su destinatario.
func prueba_nadie_recibe_lo_ajeno() -> void:
	var azar := RandomNumberGenerator.new()
	azar.seed = 5
	for i: int in 3000:
		var id: int = azar.randi_range(1, 4)
		var otros: Array = [1, 2, 3, 4].filter(func(otro: int) -> bool: return otro != id and azar.randf() < 0.7)
		p.pactar(id, _cerca(otros), 4)
		p.avanzar(azar.randf() * 6.0)
		for uno: int in [1, 2, 3, 4]:
			if p.companero(uno) != NADIE and p.companero(p.companero(uno)) != uno:
				comprobar(false, "pacto a medias de %d" % uno)
	var ajenos: int = 0
	for a: Array in avisos:
		var datos: Dictionary = a[2]
		if datos.has("de"):
			ajenos += int(a[0] != datos["de"] and a[0] != datos["a"])
		else:
			ajenos += int(a[0] == datos["companero"])
	igual(ajenos, 0, "avisos ajenos")
	comprobar(avisos.any(func(a: Array) -> bool: return a[1] == Pactos.TERMINADO), "hubo pactos rotos")
