extends CanvasLayer
## Muestra el estado de la partida a partir de "Eventos". No decide reglas.

const IconoRobot := preload("res://interfaz/icono_robot.gd")
const EstiloPlaca := preload("res://interfaz/estilo_placa.gd")
const MedidorRecarga := preload("res://interfaz/medidor_recarga.gd")
const ListaTeclas := preload("res://interfaz/lista_teclas.gd")
const Jugadores := preload("res://interfaz/jugadores.gd")
const MiPacto := preload("res://interfaz/mi_pacto.gd")
const PanelPacto := preload("res://interfaz/panel_pacto.gd")
const PanelMecanismo := preload("res://interfaz/panel_mecanismo.gd")
const PanelRonda := preload("res://interfaz/panel_ronda.gd")
const PanelObjetivo := preload("res://interfaz/panel_objetivo.gd")
const MarcasSalidas := preload("res://interfaz/marcas_salidas.gd")
const AlarmaEscape := preload("res://interfaz/alarma_escape.gd")
const PantallaResultado := preload("res://interfaz/pantalla_resultado.gd")
const PantallaControles := preload("res://interfaz/pantalla_controles.gd")

const DURACION_MENSAJE: float = 2.5
## Margen para retirar un aviso cuyo resultado no llega (el llamador se fue).
const MARGEN_AVISO: float = 0.5
const DURACION_EMERGENCIA: float = 4.0
## Fases en las que se puede actuar sobre el robot.
const FASES_ROBOT: Array[Tipos.FaseRonda] = [
		Tipos.FaseRonda.SALA, Tipos.FaseRonda.PERSECUCION, Tipos.FaseRonda.EMERGENCIA]

const NOMBRES_ESTADO: Dictionary[Tipos.EstadoRobot, String] = {
	Tipos.EstadoRobot.BOVEDA: "En la bóveda",
	Tipos.EstadoRobot.ESPERA: "En espera",
	Tipos.EstadoRobot.SIGUIENDO: "Siguiendo",
	Tipos.EstadoRobot.LLAMADO: "Acude a una llamada",
	Tipos.EstadoRobot.APAGADO: "Apagado",
	Tipos.EstadoRobot.CARGADO: "Cargado",
	Tipos.EstadoRobot.CONFUNDIDO: "Confundido",
}

var _fase: Tipos.FaseRonda = Tipos.FaseRonda.SALA
var _estado: Tipos.EstadoRobot = Tipos.EstadoRobot.ESPERA
var _poseedor_id: int = Tipos.NADIE
var _primera_persona: bool = false
## Segundos que le quedan a cada aviso, por id de quien llama.
var _avisos: Dictionary[int, float] = {}
var _mensaje_restante: float = 0.0
var _emergencia_restante: float = 0.0
var _apagado_duracion: float = 0.0
var _apagado_transcurrido: float = 0.0

@onready var _panel_robot: PanelContainer = %PanelRobot
@onready var _icono: IconoRobot = %IconoRobot
@onready var _nombre_estado: Label = %NombreEstado
@onready var _poseedor: Label = %Poseedor
@onready var _panel_aviso: PanelContainer = %PanelAviso
@onready var _aviso_titulo: Label = %AvisoTitulo
@onready var _aviso_cuenta: Label = %AvisoCuenta
@onready var _aviso_barra: ProgressBar = %AvisoBarra
@onready var _aviso_detalle: Label = %AvisoDetalle
@onready var _mensaje: Label = %Mensaje
@onready var _apagado: PanelContainer = %Apagado
@onready var _apagado_barra: ProgressBar = %ApagadoBarra
@onready var _interruptor: MedidorRecarga = %Interruptor
@onready var _golpe: MedidorRecarga = %Golpe
@onready var _escaneo: MedidorRecarga = %Escaneo
@onready var _pacto: PanelPacto = %Pacto
@onready var _mecanismo: PanelMecanismo = %PanelMecanismo
@onready var _ayuda: ListaTeclas = %Ayuda
@onready var _opciones: VBoxContainer = %Opciones
@onready var _ip: Label = %Ip
@onready var _otras_ip: Label = %OtrasIp
@onready var _medidores: VBoxContainer = $Raiz/Medidores
@onready var _paneles: Array[Control] = [
		%PanelRobot, %PanelObjetivo, %PanelEmergencia, %AlarmaEscape, %PanelAviso, %Mensaje,
		%PanelRonda, _medidores, $Raiz/Derecha, %Opciones, $Raiz/Inferior]
@onready var _mira: Control = %Mira
@onready var _panel_ronda: PanelRonda = %PanelRonda
@onready var _objetivo: PanelObjetivo = %PanelObjetivo
@onready var _marcas: MarcasSalidas = %Marcas
@onready var _escape: AlarmaEscape = %AlarmaEscape
@onready var _emergencia: PanelContainer = %PanelEmergencia
@onready var _resultado: PantallaResultado = %PantallaResultado
@onready var _pantalla_controles: PantallaControles = %PantallaControles


func _enter_tree() -> void:
	# Antes que los paneles, para que al recibir el aviso ya conozcan los nombres.
	Jugadores.olvidar()
	Eventos.jugadores_cambio.connect(Jugadores.actualizar)
	MiPacto.olvidar()
	Eventos.pacto_hecho.connect(MiPacto.al_hacerse)
	Eventos.pacto_terminado.connect(MiPacto.al_terminar)
	Eventos.pacto_bloqueado.connect(MiPacto.al_bloquear)


func _exit_tree() -> void:
	Eventos.jugadores_cambio.disconnect(Jugadores.actualizar)
	Eventos.pacto_hecho.disconnect(MiPacto.al_hacerse)
	Eventos.pacto_terminado.disconnect(MiPacto.al_terminar)
	Eventos.pacto_bloqueado.disconnect(MiPacto.al_bloquear)


func _ready() -> void:
	Controles.aplicar_guardados()
	Eventos.controles_cambiados.connect(_actualizar_robot)
	Eventos.robot_cambio.connect(_al_cambiar_robot)
	Eventos.aviso_llamada.connect(_al_avisar_llamada)
	Eventos.llamada_resuelta.connect(_al_resolver_llamada)
	Eventos.jugador_golpeado.connect(_al_golpear)
	Eventos.recarga_iniciada.connect(_al_iniciar_recarga)
	Eventos.apagado_iniciado.connect(_al_iniciar_apagado)
	Eventos.apagado_terminado.connect(_al_terminar_apagado)
	Eventos.camara_cambiada.connect(_al_cambiar_camara)
	Eventos.jugadores_cambio.connect(
			func(_jugadores: Array[Dictionary]) -> void: _actualizar_robot())
	Eventos.fase_cambio.connect(_al_cambiar_fase)
	Eventos.escaneo_iniciado.connect(_al_escanear)
	Eventos.pacto_hecho.connect(func(_id: int) -> void: _actualizar_ayuda())
	Eventos.pacto_terminado.connect(
			func(_id: int, _como: Tipos.FinPacto, _autor: int) -> void: _actualizar_ayuda())
	Eventos.pacto_propuesto.connect(
			func(_de: int, _a: int, _duracion: float) -> void: _actualizar_ayuda())
	Eventos.pacto_propuesta_cerrada.connect(func(_de: int, _a: int) -> void: _actualizar_ayuda())
	_panel_ronda.empezar_pedido.connect(_empezar_partida)
	_resultado.volver_pedido.connect(_volver_a_sala)
	%Salir.pressed.connect(Red.salir)
	%Controles.pressed.connect(_pantalla_controles.abrir)
	_mostrar_ip()
	_panel_aviso.hide()
	_mensaje.hide()
	_apagado.hide()
	_actualizar_robot()


func _process(delta: float) -> void:
	_opciones.visible = Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	_emergencia_restante = maxf(0.0, _emergencia_restante - delta)
	_repartir_espacio()
	if _mensaje_restante > 0.0:
		_mensaje_restante -= delta
		_mensaje.visible = _mensaje_restante > 0.0
	if _apagado.visible:
		_apagado_transcurrido += delta
		_apagado_barra.value = _apagado_transcurrido / _apagado_duracion
	if not _avisos.is_empty():
		for id: int in _avisos.keys():
			_avisos[id] -= delta
			if _avisos[id] < -MARGEN_AVISO:
				_avisos.erase(id)
		_actualizar_aviso()


func _unhandled_key_input(evento: InputEvent) -> void:
	if not Controles.es_confirmar(evento) or _pantalla_controles.visible:
		return
	if _panel_ronda.puede_empezar():
		_empezar_partida()
	elif _resultado.puede_volver():
		_volver_a_sala()


## Unica dependencia con Partida; decide ella, y responde con un cambio de fase.
func _empezar_partida() -> void:
	var partida: Node = get_tree().get_first_node_in_group(&"partida")
	if partida != null and not partida.call(&"empezar_partida"):
		_mostrar_mensaje(tr("Todavía no se puede empezar"))


func _volver_a_sala() -> void:
	get_tree().call_group(&"partida", &"volver_a_sala")


func _al_cambiar_fase(fase: Tipos.FaseRonda, _ronda: int) -> void:
	if fase == Tipos.FaseRonda.EMERGENCIA and _fase != fase:
		_emergencia_restante = DURACION_EMERGENCIA
		_emergencia.modulate = Color(1.8, 1.8, 1.8)
		create_tween().tween_property(_emergencia, ^"modulate", Color.WHITE, 0.25)
	elif fase != Tipos.FaseRonda.EMERGENCIA:
		_emergencia_restante = 0.0
	if fase == Tipos.FaseRonda.SALA and _fase not in [Tipos.FaseRonda.SALA, Tipos.FaseRonda.FINAL]:
		_mostrar_mensaje(tr("Faltan jugadores: volvéis a la sala"))
	if fase == Tipos.FaseRonda.RESULTADO:
		_mensaje_restante = 0.0
		_mensaje.hide()
	if fase == Tipos.FaseRonda.SALA:
		MiPacto.olvidar()
	_fase = fase
	_repartir_espacio()
	_actualizar_robot()


## Arriba solo cabe lo urgente: el escape y las llamadas desplazan al resto.
func _repartir_espacio() -> void:
	var jugando: bool = _fase in FASES_ROBOT or _fase == Tipos.FaseRonda.INFILTRACION
	var hay_llamada: bool = not _avisos.is_empty()
	var escapando: bool = _escape.en_marcha()
	_mira.visible = jugando
	_marcas.visible = not _resultado.visible and _fase != Tipos.FaseRonda.PREPARACION
	_panel_ronda.visible = not _resultado.visible
	_medidores.visible = not _resultado.visible
	_mecanismo.visible = jugando and _mecanismo.hay_mecanismo() and not _pacto.anunciando()
	_panel_robot.visible = jugando and not (escapando and hay_llamada)
	_emergencia.visible = _emergencia_restante > 0.0 and not escapando and not hay_llamada
	_objetivo.visible = (_objetivo.hay_objetivo() and not escapando and not hay_llamada
			and not _emergencia.visible)
	_marcas.obstaculos.clear()
	for panel: Control in _paneles:
		if panel.is_visible_in_tree():
			_marcas.obstaculos.append(panel.get_global_rect())


func _al_cambiar_robot(estado: Tipos.EstadoRobot, poseedor_id: int) -> void:
	_estado = estado
	_poseedor_id = poseedor_id
	_actualizar_robot()


func _actualizar_robot() -> void:
	var es_mio: bool = _poseedor_id == Red.id_local()
	_icono.estado = _estado
	_nombre_estado.text = tr("Robot: %s") % tr(NOMBRES_ESTADO[_estado])
	_poseedor.text = tr("Lo tiene: %s") % Jugadores.nombre(_poseedor_id)
	# El borde lleva el color del estado, y es mas grueso si el robot es mio.
	var estilo: EstiloPlaca = _panel_robot.get_theme_stylebox("panel").duplicate()
	estilo.contorno = IconoRobot.COLORES[_estado]
	estilo.grosor = 6.0 if es_mio else 3.0
	_panel_robot.add_theme_stylebox_override("panel", estilo)
	_poseedor.theme_type_variation = &"TextoDestacado" if es_mio else &"Subtitulo"

	_interruptor.bloqueado = (es_mio or _estado == Tipos.EstadoRobot.BOVEDA
			or _fase not in FASES_ROBOT)
	_golpe.bloqueado = ((es_mio and _estado == Tipos.EstadoRobot.CARGADO)
			or not (_fase in FASES_ROBOT or _fase == Tipos.FaseRonda.INFILTRACION))
	_escaneo.bloqueado = _fase not in FASES_ROBOT
	_actualizar_ayuda()
	_actualizar_aviso()


func _al_avisar_llamada(llamador_id: int, duracion: float) -> void:
	_avisos[llamador_id] = duracion
	_aviso_barra.max_value = duracion
	_mensaje_restante = 0.0
	_mensaje.hide()
	_actualizar_aviso()
	# Destello breve para que se note aunque se mire al centro.
	_panel_aviso.modulate = Color(1.8, 1.8, 1.8)
	create_tween().tween_property(_panel_aviso, ^"modulate", Color.WHITE, 0.25)


func _actualizar_aviso() -> void:
	_panel_aviso.visible = not _avisos.is_empty()
	if _avisos.is_empty():
		return
	if _avisos.size() > 1:
		_aviso_titulo.text = tr("¡Varias llamadas a la vez!")
	elif _avisos.has(Red.id_local()):
		_aviso_titulo.text = tr("¡Llamas al robot!")
	else:
		_aviso_titulo.text = tr("¡%s llama al robot!") % Jugadores.nombre(_avisos.keys()[0])
	var restante: float = maxf(0.0, _avisos.values().min())
	_aviso_cuenta.text = ("%.1f" % restante).replace(".", tr(","))
	_aviso_barra.value = restante

	var detalle: String = ""
	if _avisos.size() > 1:
		detalle = ", ".join(_avisos.keys().map(Jugadores.nombre))
	elif _poseedor_id == Red.id_local() and _estado == Tipos.EstadoRobot.SIGUIENDO:
		detalle = (tr("Evítalo: cárgalo (%s) o apágalo (%s)")
				% [Controles.texto(&"cargar"), Controles.texto(&"robot")])
	_aviso_detalle.text = detalle
	_aviso_detalle.visible = not detalle.is_empty()


func _al_resolver_llamada(llamador_id: int, resultado: Tipos.ResultadoLlamada) -> void:
	_avisos.erase(llamador_id)
	_actualizar_aviso()
	var es_mia: bool = llamador_id == Red.id_local()
	match resultado:
		Tipos.ResultadoLlamada.EXITO:
			_mostrar_mensaje(tr("El robot acude a ti") if es_mia
					else tr("El robot acude a %s") % Jugadores.nombre(llamador_id))
		Tipos.ResultadoLlamada.FALLIDA:
			_mostrar_mensaje(tr("Tu llamada ha fallado") if es_mia
					else tr("La llamada de %s ha fallado") % Jugadores.nombre(llamador_id))
		Tipos.ResultadoLlamada.CONFUSION:
			_mostrar_mensaje(tr("Llamadas cruzadas: ¡robot confundido!"))


func _al_golpear(atacante_id: int, victima_id: int) -> void:
	if victima_id == Red.id_local():
		_mostrar_mensaje(tr("¡%s te ha golpeado!") % Jugadores.nombre(atacante_id))
	elif atacante_id == Red.id_local():
		_mostrar_mensaje(tr("¡Has golpeado a %s!") % Jugadores.nombre(victima_id))


func _al_iniciar_recarga(accion: Tipos.Accion, duracion: float) -> void:
	match accion:
		Tipos.Accion.LLAMAR:
			_interruptor.iniciar(duracion)
		Tipos.Accion.GOLPEAR:
			_golpe.iniciar(duracion)
		Tipos.Accion.ESCANEAR:
			_escaneo.iniciar(duracion)


func _al_escanear(jugador_id: int, _duracion: float) -> void:
	if jugador_id == Red.id_local():
		_mostrar_mensaje(tr("Ves al robot, y todos te ven a ti"))
	else:
		_mostrar_mensaje(tr("%s ha escaneado: mira dónde está") % Jugadores.nombre(jugador_id))


func _al_iniciar_apagado(duracion: float) -> void:
	_apagado_duracion = maxf(duracion, 0.01)
	_apagado_transcurrido = 0.0
	_apagado_barra.value = 0.0
	_apagado.show()


func _al_terminar_apagado(completado: bool) -> void:
	_apagado.hide()
	if not completado:
		_mostrar_mensaje(tr("Apagado interrumpido"))


func _al_cambiar_camara(primera_persona: bool) -> void:
	_primera_persona = primera_persona
	_actualizar_ayuda()


func _actualizar_ayuda() -> void:
	var filas: Array[PackedStringArray] = []
	if _fase == Tipos.FaseRonda.INFILTRACION:
		filas.append(_fila_ayuda(&"usar", "Mantener: palanca"))
	elif _fase in FASES_ROBOT:
		_anadir_ayuda_robot(filas)
	_anadir_ayuda_pacto(filas)
	# En la ronda ya se conoce y solo quitaria sitio.
	if _fase == Tipos.FaseRonda.SALA:
		filas.append(_fila_ayuda(&"camara",
				"Cámara: 1.ª persona" if _primera_persona else "Cámara: 3.ª persona"))
	filas.append(_fila_ayuda(&"pausa", "Ratón y opciones"))
	_ayuda.mostrar(filas)


func _anadir_ayuda_pacto(filas: Array[PackedStringArray]) -> void:
	if _fase not in [Tipos.FaseRonda.INFILTRACION, Tipos.FaseRonda.PERSECUCION, Tipos.FaseRonda.EMERGENCIA]:
		return
	if MiPacto.companero() != Tipos.NADIE:
		filas.append(_fila_ayuda(&"pactar", "Romper el pacto"))
	elif MiPacto.hay_con_quien() and not _pacto.hay_propuesta_recibida():
		filas.append(_fila_ayuda(&"pactar", "Proponer pacto"))


func _anadir_ayuda_robot(filas: Array[PackedStringArray]) -> void:
	match _estado:
		Tipos.EstadoRobot.ESPERA, Tipos.EstadoRobot.APAGADO:
			filas.append(_fila_ayuda(&"robot", "Reclamar robot"))
		Tipos.EstadoRobot.SIGUIENDO, Tipos.EstadoRobot.LLAMADO:
			filas.append(_fila_ayuda(&"robot", "Apagar robot"))
	if _estado == Tipos.EstadoRobot.CARGADO:
		if _poseedor_id == Red.id_local():
			filas.append(_fila_ayuda(&"cargar", "Soltar robot"))
	elif _estado not in [Tipos.EstadoRobot.BOVEDA, Tipos.EstadoRobot.CONFUNDIDO]:
		filas.append(_fila_ayuda(&"cargar", "Cargar robot"))


func _fila_ayuda(accion: StringName, uso: String) -> PackedStringArray:
	return PackedStringArray([Controles.texto(accion), uso])


## El anfitrion ve su IP para dictarla a quien no encuentre la partida.
func _mostrar_ip() -> void:
	%PanelIp.visible = Red.es_anfitrion()
	_otras_ip.hide()
	if not Red.es_anfitrion():
		return
	var direcciones: PackedStringArray = Red.direcciones_locales()
	if direcciones.is_empty():
		_ip.text = tr("Sin red local")
		return
	_ip.text = direcciones[0]
	if direcciones.size() > 1:
		_otras_ip.text = tr("Si no funciona:") + "\n" + "\n".join(direcciones.slice(1))
		_otras_ip.show()


func _mostrar_mensaje(texto: String) -> void:
	_mensaje.text = texto
	_mensaje_restante = DURACION_MENSAJE
	_mensaje.show()
