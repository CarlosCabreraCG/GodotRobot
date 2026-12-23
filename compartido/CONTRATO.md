# Contrato entre sistemas (hasta F2.2)

Solo lo cambia el orquestador. Las firmas son obligatorias; el interior es libre.

## Flujo

1. Escena principal: `interfaz/menu.tscn`. Llama a `Red.crear_partida()` o `Red.unirse(ip)`.
2. Con `Red.partida_iniciada`, el menú cambia a `partida/partida.tscn`.
3. `Partida` instancia `mapas/mapa_gris.tscn`, el robot y `interfaz/hud.tscn`, conecta las señales de `Red` y llama a `Red.avisar_listo()`.
4. El anfitrión recibe `jugador_listo(id)` (también el suyo), crea al jugador, avisa a todos y envía al nuevo el evento `instantanea` con todo el estado.
5. Con `Red.partida_terminada(motivo)`, el menú vuelve y muestra el motivo. El cambio de escena lo hace `Partida`, que guarda el motivo en `Red.ultimo_motivo: String`.

## `Red` (autoload, agente red)

La base de `red/red.gd` define métodos y señales. Se conservan todas las firmas. Sin conexión se comporta como anfitrión local con id 1.

- `solicitar(accion)`: llega al anfitrión como `solicitud_recibida(id, accion)`, con el id del remitente real.
- `difundir_evento` y `enviar_evento_a`: solo el anfitrión; fiables y ordenados. `difundir_evento` también lo recibe el propio anfitrión.
- `enviar_estado_jugador`: lo envía el dueño; lo reciben los demás. No fiable; descarta lo antiguo.
- `enviar_estado_robot`: solo el anfitrión; lo reciben los clientes.
- Quien envía estados respeta `Valores.ENVIOS_POR_SEGUNDO`. La interpolación es de `Jugador` y `Robot`.
- Nadie recibe eventos ni estados de partida antes de haber llamado a `avisar_listo()`.
- `jugador_listo` y `jugador_salio` solo se emiten en el anfitrión; `Partida` difunde el alta o la baja a los clientes. El nuevo puede recibir su alta antes que la `instantanea` y debe tolerarlo.
- Argumentos tras `--`: `--anfitrion`, `--unirse=IP`, `--puerto=N`, `--puerto-busqueda=N`, `--latencia=MS` (retardo de ida simulado en todo mensaje de juego). Se procesan cuando la escena principal ya está lista.

### Partidas en la red local

```gdscript
signal partidas_encontradas(partidas: Array[Dictionary])
func buscar_partidas() -> Error
func detener_busqueda() -> void
func direcciones_locales() -> PackedStringArray
```

- Cada partida: `direccion: String`, `puerto: int`, `jugadores: int`, `maximo: int`, `compatible: bool`. La señal lleva la lista completa y se emite al cambiar; una partida que deja de responder desaparece.
- El cliente pregunta por difusión UDP desde cada interfaz IPv4 a `Valores.PUERTO_BUSQUEDA`; el anfitrión responde solo a quien pregunta. No se envían nombres del PC ni del usuario.
- La búsqueda termina sola al crear una partida o unirse. Si el anfitrión no puede abrir el puerto de búsqueda, la partida se crea igual y se puede entrar por IP.
- `direcciones_locales()`: IPv4 privadas, primero las más útiles y al final las de adaptadores virtuales.
- Al unirse se compara `Valores.VERSION_JUEGO`; si no coincide, `conexion_fallida` lo explica.

## Jugabilidad

- `jugador/jugador.tscn`: raíz `CharacterBody3D`, `class_name Jugador`, grupo `jugadores`. Expone `id_jugador: int`, `es_local: bool`, `ordenes: OrdenesJugador`, `cargando: bool`, `aturdido: bool`, `obtener_estado_red() -> Dictionary` y `aplicar_estado_red(estado: Dictionary) -> void`. Origen en los pies.
- `robot/robot.tscn`: raíz `CharacterBody3D`, `class_name Robot`, grupo `robot`. Expone `maquina: MaquinaRobot`, `estado`, `poseedor_id` y los mismos dos métodos de red. Origen en los pies.
- `partida/partida.tscn`: raíz `Node3D`, `class_name Partida`, grupo `partida`. Expone `robot: Robot` y `jugadores: Dictionary` (id → Jugador).
- Un golpe al jugador llega como evento; la instancia dueña de la víctima aplica el empuje.
- Si el poseedor o llamador se va, el robot queda en Espera.

### `MaquinaRobot` (`robot/maquina_robot.gd`)

`extends RefCounted`, sin nodos ni red. Los métodos devuelven `false` y no cambian nada si la transición no es válida.

```gdscript
signal estado_cambiado(anterior: Tipos.EstadoRobot, nuevo: Tipos.EstadoRobot)
signal llamada_resuelta(llamador_id: int, resultado: Tipos.ResultadoLlamada)
var estado: Tipos.EstadoRobot        # inicial: BOVEDA
var poseedor_id: int                 # NADIE salvo en SIGUIENDO y CARGADO
var llamador_id: int                 # NADIE salvo en LLAMADO
func abrir_boveda() -> bool          # BOVEDA -> ESPERA
func reclamar(id: int) -> bool       # ESPERA o APAGADO -> SIGUIENDO
func apagar() -> bool                # ESPERA, SIGUIENDO o LLAMADO -> APAGADO
func cargar(id: int) -> bool         # ESPERA, SIGUIENDO, LLAMADO o APAGADO -> CARGADO
func soltar(id: int) -> bool         # CARGADO por id -> APAGADO
func iniciar_llamada(id: int) -> bool
func golpear_robot() -> bool         # SIGUIENDO o LLAMADO -> CONFUNDIDO
func golpear_jugador(id: int) -> bool # CARGADO por id -> APAGADO
func llegar_a_llamador() -> bool     # LLAMADO -> SIGUIENDO al llamador
func perder_seguimiento() -> bool    # SIGUIENDO -> ESPERA
func retirar_jugador(id: int) -> void # se fue: libera robot (ESPERA) y anula su aviso
func avanzar(delta: float) -> void   # avisos, llamada maxima y confusion
```

Llamadas:
- `iniciar_llamada` abre un aviso y no cambia el estado. Devuelve `false` en BOVEDA, si llama el poseedor o si ese jugador ya tiene un aviso o es el llamador actual.
- Al vencer el aviso: ESPERA o SIGUIENDO → LLAMADO con `EXITO`. APAGADO, CARGADO, CONFUNDIDO, o si el llamador ya es el poseedor → `FALLIDA`.
- En cuanto hay dos avisos a la vez y el robot está en ESPERA o SIGUIENDO → CONFUNDIDO; ambos se resuelven con `CONFUSION`.
- Una llamada de otro jugador con el robot ya LLAMADO → CONFUNDIDO de inmediato; ambas llamadas acaban en `CONFUSION`.
- Los tiempos y recargas vienen de `Valores`. La distancia, la recarga y los 0,5 s de apagar los valida `Partida`.

Aclaraciones:
- `ordenes.giro = 0` mira a -Z, como `Node3D.rotation.y`; positivo gira a la izquierda.
- En F1 `Partida` abre la bóveda al empezar: el robot arranca en ESPERA.
- `Eventos.robot_cambio` se emite una vez por cambio en cada instancia, sin repetir.
- Una llamada puede recibir `EXITO` y después `CONFUSION`, si otra la interrumpe.
- `retirar_jugador` descarta el aviso de ese jugador sin emitir `llamada_resuelta`.
- `devolver_a_espera()` lleva a ESPERA desde cualquier estado salvo BOVEDA; solo la usa `Partida` al reaparecer el robot o al irse un jugador.

### `Recargas` (`partida/recargas.gd`)

`class_name Recargas extends RefCounted`: `disponible(id: int, accion: Tipos.Accion) -> bool`, `gastar(id: int, accion: Tipos.Accion) -> void`, `restante(id: int, accion: Tipos.Accion) -> float`, `avanzar(delta: float) -> void`. Solo LLAMAR y GOLPEAR tienen recarga; se gasta al iniciar una acción aceptada.

### Controles (acciones ya definidas en `project.godot`)

La tabla contiene las teclas iniciales. El jugador puede cambiarlas, así que ningún texto las escribe a mano.

`interfaz/controles.gd`, `class_name Controles`: única fuente de nombres de acciones y teclas. Expone `static func aplicar_guardados() -> void` (lee `user://controles.cfg`), `static func texto(accion: StringName) -> String` (tecla actual, legible) y emite el cambio mediante `Eventos.controles_cambiados`. La interfaz llama a `aplicar_guardados()` al arrancar el menú y el HUD.

| Acción | Tecla | Uso |
|---|---|---|
| `adelante`, `atras`, `izquierda`, `derecha` | WASD | Moverse |
| `saltar` | Espacio | Saltar |
| `cargar` | E | Cargar, o soltar si ya carga |
| `robot` | Q | En Espera o Apagado: reclamar. En Siguiendo o Llamado: apagar |
| `llamar` | F | Interruptor |
| `golpear` | Clic izquierdo | Golpear |
| `camara` | V | Primera o tercera persona |
| `pausa` | Esc | Liberar o capturar el ratón |

Cargar un robot encendido también tarda los 0,5 s de apagarlo; si está Apagado es inmediato. Un golpe recibido o alejarse cancela ese tiempo.

## Ronda (F2.1)

- `partida/ronda.gd`, `class_name Ronda extends RefCounted`: reglas sin nodos ni red, solo en el anfitrión, como `MaquinaRobot`. `Partida` le da el tiempo y los hechos, y difunde los cambios como eventos.
- Fases: `SALA` → `PREPARACION` (3 s, jugadores quietos en su aparición) → `INFILTRACION` (bóveda cerrada) → `PERSECUCION` → `EMERGENCIA` (minuto 8, contado desde el fin de `PREPARACION`) → `RESULTADO` (8 s) → otra `PREPARACION`, o `FINAL` tras la última ronda.
- `SALA` es el juego libre de la F1: bóveda abierta, robot en ESPERA, sin salidas ni puntos. `Red.permitir_entradas(true)` solo en `SALA`.
- `Partida` expone, solo para el anfitrión: `empezar_partida() -> bool` (desde `SALA`, con `Valores.JUGADORES_MINIMOS`) y `volver_a_sala() -> void` (desde `FINAL`). El HUD los usa mediante el grupo `partida`; es la única dependencia permitida.
- Reparto: al empezar cada ronda, 2 salidas al azar por jugador, sin repetir. La aparición también cambia. En `EMERGENCIA`, todas las activas valen para cualquiera.
- Escape: quien lo posee está dentro de una salida que le vale, y carga al robot o este le sigue a menos de 4 m; una vez iniciada, se tolera hasta `Valores.DISTANCIA_CANCELAR_ESCAPE`. Si deja de cumplirse o recibe un golpe, `escape_cancelado` y la cuenta vuelve a empezar.
- Si a los 10 min hay una cuenta de escape en marcha, se deja terminar o cancelarse antes de forzar el final.
- Si alguien se va, se conservan los puntos de los demás y sus salidas dejan de estar activas. Con un solo jugador, vuelta a `SALA`.
- `instantanea` incluye fase, tiempo, salidas y puntos.
- Fuera de `SALA`, `PERSECUCION` y `EMERGENCIA`, `Partida` rechaza las acciones sobre el robot. El golpe vale también en `INFILTRACION` y hace soltar la palanca.
- Nombres de jugador en pantalla según su índice: Estrella, Rayo, Trébol y Corona, con su color.
- Tecla nueva: acción `usar` (R), mantener pulsada ante una palanca. Vale también si ya se mantenía al llegar o al quedar libre. Intro está reservada para que el anfitrión empiece o vuelva a la sala.
- Si la bóveda sigue cerrada en el minuto 8, continúa `INFILTRACION`; al abrirse pasa directamente a `EMERGENCIA`. Si nadie la abre, la ronda acaba sin puntos en el minuto 10.
- En `RESULTADO` y `FINAL` los jugadores se mueven, sin golpes ni acciones sobre el robot.

## Movimiento, pactos y mecanismos (F2.2)

Teclas nuevas: `deslizar` (Ctrl, mantener; Mayús repetida abre un aviso de Windows), `escanear` (C), `pactar` (G). `usar` (R) también acciona mecanismos: `Partida` solicita `PALANCA_USAR` junto a una palanca de la bóveda y `ACCIONAR` junto a un mecanismo.

### Parkour
- Lo calcula la instancia dueña en `Jugador`, como el resto del movimiento. `ordenes.deslizar` es nueva y `estado_red` añade `postura: Tipos.Postura`.
- Carrerilla: tras 1 s corriendo sin giros bruscos, el siguiente salto multiplica su velocidad horizontal.
- Deslizarse: corriendo en el suelo; la cápsula baja a `ALTURA_DESLIZANDO` y no se levanta bajo un techo.
- Trepar: en superficies de la capa 4, avanzando hacia ellas. Arriba se sube al borde.
- Salto de pared: en el aire, tocando un muro no trepable, dentro de `MARGEN_SALTO_PARED`. No repite en el mismo muro sin tocar suelo u otro muro.
- Aturdirse corta cualquiera de ellos.

### Escaneo
- El anfitrión lo valida en `SALA`, `PERSECUCION` y `EMERGENCIA`, y difunde `escaneo_iniciado`. El robot (para quien escanea) y el escáner (para los demás) se resaltan a través de las paredes.

### Pactos
- `partida/pactos.gd`, `class_name Pactos extends RefCounted`: reglas puras, solo en el anfitrión. Los eventos van con `enviar_evento_a` a los dos miembros y a nadie más.
- `PACTAR`: con pacto, lo rompe; con una propuesta de alguien cercano, la acepta; si no, propone al más cercano sin pacto. No vale en `SALA`, `PREPARACION`, `RESULTADO` ni `FINAL`, ni con menos de 3 jugadores.
- Si quedan menos de 3 jugadores, el pacto acaba con `BAJA`.
- Los miembros no se golpean: el golpe pasa al siguiente objetivo posible.
- Escape: la cuenta necesita 3 s mientras el cómplice esté dentro de la misma salida, y 5 s si no. Lo ya transcurrido se conserva; al cambiar se repite `escape_iniciado` con lo que queda. Puntos: 3 y 2 si el cómplice está dentro al terminar; si no, 4 y 0.

### Mecanismos
- `mapas/mecanismo.gd`, `class_name Mecanismo extends Node3D`, grupo `mecanismo`: `numero: int` único, `tipo: StringName` (`puerta`, `cinta`, `vapor`), `func puntos() -> Array[Vector3]` (a ras de suelo, desde donde se acciona), `func fijar(activo: bool, restante: float) -> void`, `func empuje_en(posicion: Vector3) -> Vector3` y `func vapor_en(posicion: Vector3) -> bool`.
- `partida/mecanismos.gd` decide en el anfitrión quién acciona, duración y recarga, y difunde el estado. `instantanea` lo incluye. Cada ronda empiezan en reposo.
- `activo` significa: puerta cerrada, cinta invertida o vapor saliendo. La puerta y el vapor vuelven solos al reposo.
- Puerta: cerrada bloquea a jugadores y robot, y corta la navegación por ahí. No aplasta: si hay alguien en el hueco, `func despejado() -> bool` es falso y no se cierra.
- El sonido de los mecanismos es 3D y sale de `Mecanismo.fijar`, con los archivos de `audio/`.
- Cinta: empuja a jugadores (lo aplica su dueño) y al robot encendido o apagado, no al que va en brazos.
- Vapor: tapa la vista dentro y a través de la nube, y frena al robot.

## Red en la F2.1

- `func permitir_entradas(permitir: bool) -> void`, solo anfitrión. Si no se permite, quien intenta entrar recibe por `conexion_fallida` el motivo "La partida ya ha empezado".
- Al cerrarse la entrada, quien aún estaba cargando sale con ese mismo motivo; `jugador_listo` no se emite con la entrada cerrada.
- Un jugador listo que pasa 6 s sin responder se da por perdido: nadie bloquea el juego tanto tiempo.
- `func responde(id: int) -> bool`, solo anfitrión: `false` si lleva 1,6 s sin dar señales. Entonces suelta la palanca y su cuenta de escape se detiene, sin cancelarse, hasta que vuelva o se vaya.
- Cada partida de `partidas_encontradas` lleva además `en_curso: bool`.

## Modelos (agente arte-3d)

- `arte/modelos/*.glb`, generados por scripts de `arte/blender/`. En metros, origen en los pies, frente hacia -Z en Godot.
- Piezas rígidas como nodos separados, con el origen en su articulación, para moverlas por código:
  - `robot.glb`: `Torso`, `Cabeza` (hijos `OjoIzquierdo`, `OjoDerecho`, `Bombilla`), `BrazoIzquierdo`, `BrazoDerecho`, `PiernaIzquierda`, `PiernaDerecha`, `Cuerda`.
  - `ladron.glb`: `Cuerpo`, `Cabeza`, `BrazoIzquierdo`, `BrazoDerecho`, `PiernaIzquierda`, `PiernaDerecha`.
- `Cuerpo` de `ladron.glb` tiene cuatro hijos, `Simbolo1` a `Simbolo4`, sobre el saco: estrella (rojo), rayo (azul), trébol (verde) y corona (amarillo). El código muestra solo el del jugador.
- Rotación cero en reposo, brazos colgando. Izquierda y derecha son las del personaje.
- Materiales que el código cambia: `Pintura` (estado del robot), `Luz` (ojos y bombilla) y `Equipo` (color del jugador).
- Los modelos no llevan colisiones: mandan las cápsulas y las cajas ya validadas.

## Mapa (agente niveles)

`mapas/mapa_gris.tscn`: raíz `Node3D`, `class_name Mapa`.

- Cuatro `Marker3D` o más en el grupo `aparicion_jugador` y uno en `aparicion_robot`. Están a ras de suelo.
- Un `NavigationRegion3D` con la malla ya generada y guardada, para un agente de radio 0,4 y altura 1,2.
- `NavigationLink3D` para saltos (grupo `enlace_salto`) y trepadas (grupo `enlace_trepar`), con extremos sobre la malla. El robot los recorre por su cuenta.
- Suelo y muros en la capa 1; superficies trepables, además, en la 4.
- Un `Area3D` en el grupo `fuera_del_mapa` cubre las caídas. `Partida` devuelve lo caído a una aparición; el robot vuelve en Espera.
- Luz y entorno incluidos.

### Bóveda y salidas (F2.1)

- `mapas/boveda.tscn`, `class_name Boveda extends Node3D`, grupo `boveda`, alrededor de `aparicion_robot`. `func fijar_abierta(abierta: bool) -> void`, `func palancas() -> Array[Node3D]` (dos, en el orden de `palancas_cambio`), `func fijar_palanca(cual: int, en_uso: bool) -> void`.
  - Cerrada, nada entra ni sale. Abierta, no deja ningún obstáculo: la navegación y las colisiones son las de antes. Empieza abierta.
  - Palancas a la vista una de otra y a más de 8 m, para que nadie use las dos.
- `mapas/salida.tscn`, `class_name Salida extends Node3D`, grupo `salida`, ocho en la periferia con `numero` de 1 a 8. `func contiene(posicion: Vector3) -> bool`, `func fijar(activa: bool, indice_dueno: int, para_todos: bool) -> void` (el índice decide color y símbolo), `func fijar_escape(en_marcha: bool, duracion: float) -> void`.
  - La zona es un suelo marcado de al menos 3 x 3 m. Inactiva, se ve cerrada y apagada.
- Son solo aspecto y geometría: las reglas las decide `Partida`. El estado se aplica en todas las instancias.

## Interfaz

`interfaz/hud.tscn`: raíz `CanvasLayer`. Escucha `Eventos`; el id local es `Red.id_local()`. No depende de `Partida`. Incluye ya los sonidos.

- `Partida` emite `robot_cambio` también al aplicar `instantanea`.
- `apagado_iniciado` y `apagado_terminado` se emiten solo en la instancia del jugador que apaga.
- Con el ratón libre, el HUD muestra "Salir de la partida", que llama a `Red.salir()`.
- `Partida` y `Jugador` leen los clics en `_unhandled_input`, para no adelantarse a los botones.
- Pendiente para la F2: el anfitrión asigna a cada jugador un número del 1 al 4.

## Pruebas

    ../Godot_v4.7.1-stable_win64_console.exe --headless --path . --script res://pruebas/ejecutar.gd

Las pruebas de red lanzan dos procesos con los argumentos de `Red`.
