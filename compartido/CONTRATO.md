# Contrato entre sistemas (F1 a F1.3)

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
