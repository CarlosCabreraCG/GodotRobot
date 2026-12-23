# GodotRobot: reglas comunes

Juego de fiesta 3D online en Godot 4.7 (GDScript). Lee `DISENO.md` (reglas), `ADICIONAL.md` (parkour y mapa) y `FASES.md` (fase actual) y `compartido/CONTRATO.md` (interfaces) antes de trabajar. Si tu tarea es visual, también `ESTILO.md`.

## Reparto

| Agente | Carpetas propias |
|---|---|
| Orquestador (sesión principal) | `compartido/`, `herramientas/`, `project.godot`, `*.md`, `.claude/` |
| `jugabilidad` | `jugador/`, `robot/`, `partida/` |
| `red` | `red/` |
| `niveles` | `mapas/` |
| `bots` | `bots/` |
| `interfaz-arte-audio` | `interfaz/`, `audio/` |
| `arte-3d` | `arte/` |
| `pruebas` | `pruebas/` |

## Reglas para todos

1. Edita solo tus carpetas. Si necesitas un cambio fuera, descríbelo en tu entrega; lo asigna el orquestador.
2. Trabaja solo en la fase actual. No añadas mecánicas que no estén en `DISENO.md`.
3. Si una regla es ambigua o se contradice, pregunta en la entrega; no la inventes.
4. Los valores (A) van en `compartido/`, nunca repetidos en el código.
5. El anfitrión decide el robot, los golpes, las salidas, los pactos y los puntos. Un cliente solo solicita. Toda mecánica nueva debe funcionar con dos instancias.
6. Los sistemas se comunican mediante señales y las interfaces de `compartido/`.
7. GDScript con tipos. Archivos y funciones en español, sin tildes ni eñes, en `snake_case`; clases en `PascalCase`.
8. No descargues recursos ni complementos sin permiso del usuario. Anota origen y licencia de los autorizados.
9. No hagas commits: los hace el orquestador tras revisar.

## Godot

El ejecutable de consola está en la carpeta superior:

    ../Godot_v4.7.1-stable_win64_console.exe --headless --path . --quit-after 60

- **Nunca abras ventanas de Godot en la pantalla del usuario.** Usa siempre `--headless`. Si necesitas render real (capturas, rendimiento):

      powershell -ExecutionPolicy Bypass -File herramientas/godot_oculto.ps1 -Limite 60 -Argumentos "--script res://ruta/captura.gd"

  Muestra la salida al terminar, devuelve el código de Godot y cierra el proceso si supera el límite.
- Tras clonar o añadir un `class_name`, ejecuta antes `--headless --path . --import`. Si otro agente importa a la vez y falla, espera y reintenta.
- Batería completa en paralelo: `bash herramientas/probar.sh`. Cada caso debe poder ejecutarse a la vez que los demás (puertos y archivos propios).
- Al trabajar en paralelo puede haber errores de carpetas ajenas a medio escribir: no los arregles, distínguelos de los tuyos.
- El usuario suele tener el editor abierto: no lo cierres. Avisa en la entrega de las escenas modificadas para que las recargue.
- El usuario puede tener Blender abierto: no lo toques. Usa un proceso aparte con `--background --factory-startup`.
- Cierra solo las instancias que tú hayas iniciado.
- Mueve cada `.uid` y `.import` junto con su archivo. No edites `.godot/`.

## Entrega

Indica: qué cambió, qué comprobaste y con qué resultado, qué no pudiste comprobar y qué necesitas de otros. No declares probado lo que no ejecutaste. Que algo sea divertido solo lo confirma el usuario.

## Orquestación

1. Dividir la fase en tareas con archivos y criterio de aceptación.
2. Fijar primero las interfaces en `compartido/`.
3. Lanzar en paralelo solo tareas independientes.
4. Revisar los cambios y pasar `pruebas` antes de aceptar.
5. Hacer commit por tarea aceptada y actualizar `FASES.md`.
6. Parar al final de cada fase para que el usuario la valide.
