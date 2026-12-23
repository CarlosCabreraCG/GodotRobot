extends "res://pruebas/caso.gd"
## Reglas de puerta, cinta y vapor (ADICIONAL.md 2; CONTRATO.md "Mecanismos").

var m: Mecanismos
var cambios: Array = []

func antes() -> void:
	m = Mecanismos.new()
	m.registrar(1, Mecanismos.PUERTA)
	m.registrar(2, Mecanismos.CINTA)
	m.registrar(3, Mecanismos.VAPOR)
	m.cambiado.connect(func(numero: int, activo: bool, restante: float) -> void:
		cambios.append([numero, activo, restante]))

func despues() -> void:
	m = null

func prueba_empiezan_en_reposo() -> void:
	for numero: int in m.numeros():
		igual([m.activo(numero), m.disponible(numero)], [false, true], "mecanismo %d" % numero)
	igual(m.registrar(1, Mecanismos.VAPOR), false, "numero repetido")
	igual(m.registrar(4, &"trampa"), false, "tipo desconocido")
	igual([m.accionar(9), m.disponible(9), m.tipo(9)], [false, false, &""], "no existe")

func prueba_vuelven_solos_y_recargan() -> void:
	for caso: Array in [[1, Valores.DURACION_PUERTA_CERRADA, Valores.RECARGA_PUERTA],
			[3, Valores.DURACION_VAPOR, Valores.RECARGA_VAPOR]]:
		cambios.clear()
		var numero: int = caso[0]
		igual(m.accionar(numero), true, "accionar %d" % numero)
		igual(m.accionar(numero), false, "ya en marcha")
		m.avanzar(caso[1] - 0.01)
		igual(m.activo(numero), true, "justo antes")
		m.avanzar(0.01)
		igual(cambios, [[numero, true, caso[1]], [numero, false, 0.0]], "cambios de %d" % numero)
		igual(m.accionar(numero), false, "recargando")
		m.avanzar(caso[2] - 0.01)
		igual(m.disponible(numero), false, "casi")
		m.avanzar(0.02)
		igual(m.accionar(numero), true, "otra vez")

func prueba_la_cinta_se_invierte_y_se_queda() -> void:
	m.accionar(2)
	igual(m.activo(2), true, "invertida")
	igual(m.accionar(2), false, "recarga")
	m.avanzar(100.0)
	igual(m.activo(2), true, "no vuelve sola")
	m.accionar(2)
	igual(m.activo(2), false, "sentido inicial")
	igual(m.disponible(2), false, "tambien recarga al volver")

func prueba_puerta_ocupada_no_gasta() -> void:
	igual(m.accionar(1, false), false, "hay alguien en el hueco")
	igual([m.activo(1), m.disponible(1), cambios.size()], [false, true, 0], "como si nada")

func prueba_avance_largo_y_pasos_cortos() -> void:
	m.accionar(1)
	m.avanzar(Valores.DURACION_PUERTA_CERRADA + 2.0)
	igual(m.datos(1), {"numero": 1, "activo": false, "restante": 0.0, "recarga": Valores.RECARGA_PUERTA - 2.0}, "de una vez")
	m.accionar(3)
	for i: int in int(Valores.DURACION_VAPOR * 60.0):
		m.avanzar(1.0 / 60.0)
	igual(m.activo(3), false, "en pasos de fisica")

func prueba_reiniciar_solo_anuncia_lo_que_cambia() -> void:
	m.accionar(1)
	m.accionar(2)
	cambios.clear()
	m.reiniciar()
	igual(cambios, [[1, false, 0.0], [2, false, 0.0]], "vuelven al reposo")
	igual(m.disponible(1) and m.disponible(2), true, "sin recarga")

func prueba_copia_en_un_cliente() -> void:
	var copia: Mecanismos = Mecanismos.new()
	copia.registrar(1, Mecanismos.PUERTA)
	m.accionar(1)
	m.avanzar(4.0)
	copia.sincronizar(m.datos(1))
	igual(copia.datos(1), m.datos(1), "igual al llegar")
	copia.avanzar(7.0)
	m.avanzar(7.0)
	igual(copia.datos(1), m.datos(1), "y despues")
	copia.sincronizar({"numero": 8, "activo": true, "restante": 1.0, "recarga": 0.0})
	igual(copia.numeros(), [1] as Array[int], "un numero desconocido no se anade")
