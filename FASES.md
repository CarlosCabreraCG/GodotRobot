# Fases de desarrollo

Una fase no empieza hasta cumplir los criterios de la anterior. El orquestador actualiza el estado.

| Fase | Estado |
|---|---|
| F0 Base | Cumplida |
| F1 Prototipo gris online | Cumplida |
| F1.1 Red local y controles | Pendiente de probar en dos PC |
| F1.2 Estilo 3D | Pendiente del visto bueno del usuario en el juego |
| F1.3 Estilo de la interfaz | Pendiente del visto bueno del usuario |
| F2.1 La ronda | Pendiente de validación del usuario |
| F2.2 Movimiento, pactos y obstáculos | En pausa: programada, 3 pruebas de movimiento en rojo, sin probar con 4 instancias |
| F3 Bots y fábrica | Pendiente |
| F4 Arte, sonido y personalidad | Pendiente |
| F5 Steam y pruebas externas | Pendiente |

## F0. Base
**Orquestador**: carpetas, acciones de entrada, capas de física, `compartido/` (valores ajustables, estados y señales).
**Pruebas**: ejecutor de pruebas por línea de comandos.

**Se cumple si** el proyecto abre sin errores y una prueba de ejemplo pasa, y otra que falla a propósito devuelve error.

## F1. Prototipo gris online
Dos jugadores en un mapa pequeño de cajas, sin bóveda ni salidas.
- **Jugabilidad**: movimiento, ambas cámaras, golpe, interruptor, cargar y estados del robot.
- **Red**: crear partida y unirse por IP; sincronizar jugadores y robot.
- **Niveles**: mapa gris con muros, plataformas y un foso.
- **Interfaz**: recarga, aviso de llamada y estado del robot.
- **Pruebas**: transiciones del robot; dos instancias conectadas en local.

**Se cumple si**
- Dos instancias ven el mismo estado y poseedor del robot, también con 100 ms de latencia simulada.
- Las reglas de `DISENO.md` §3 y §4 implementadas tienen pruebas que pasan.
- **El usuario juega con otra persona y confirma que divierte.** Si no, se ajusta aquí. Ningún agente puede darlo por cumplido.

## F1.1 Red local y controles
Dos PC de la misma red, uno como anfitrión.
- **Red**: buscar partidas en la red local, mostrar la IP propia y detectar versiones distintas.
- **Interfaz**: lista de partidas encontradas y menú para cambiar las teclas.
- **Orquestador**: paquete para jugar en otro PC sin instalar Godot.

**Se cumple si** las pruebas pasan, las teclas cambiadas se conservan al reiniciar y **el usuario completa una partida con su hermano, cada uno en su PC.**

## F1.2 Estilo 3D
Adelanta parte de la F4 a petición del usuario. Guía: `ESTILO.md`.
1. **Arte 3D**: robot, ladrón y piezas de fábrica, hechos con Blender.
2. **Usuario**: da el visto bueno a las imágenes.
3. **Jugabilidad**: integra los personajes. **Niveles**: viste el mapa sin alterar colisiones ni rutas.

**Se cumple si** cada estado del robot y cada jugador se distinguen de lejos, las pruebas siguen pasando y al usuario le gusta el resultado.

## F1.3 Estilo de la interfaz
Empieza al aceptar la interfaz de la F1.1.
- **Interfaz**: menú, controles y HUD según `ESTILO.md`.

**Se cumple si** se lee bien en 1280x720 y 1920x1080 y al usuario le gusta el resultado.

## F2. Partida completa
Se hace en dos partes; tras cada una hay un zip para jugar.

### F2.1 La ronda
- **Jugabilidad**: sala con juego libre, bóveda, salidas, puntos, rondas, emergencia y final.
- **Red**: 4 jugadores, admisión solo en la sala y desconexiones.
- **Niveles**: bóveda con dos palancas y 8 salidas en el mapa actual.
- **Interfaz**: sala, tiempo, salidas, resultados y clasificación.
- **Pruebas**: reglas de la ronda, puntuación, reparto de salidas y partida de 4 instancias.

### F2.2 Movimiento, pactos y obstáculos
- **Jugabilidad**: carrerilla, deslizarse, trepar, salto de pared, escaneo y pactos.
- **Niveles**: puerta, cinta y vapor.
- **Interfaz**: pactos, escaneo y teclas nuevas.
- **Pruebas**: pactos, parkour cargando y obstáculos con 4 instancias.

**Se cumple si** 4 instancias terminan 3 rondas seguidas sin errores y el usuario valida una partida real.

## F3. Bots y fábrica
- **Niveles**: fábrica completa en gris, navegable por el robot.
- **Bots**: perseguir, huir, llamar, golpear y cargar, con dificultad ajustable; pactos sencillos.
- **Pruebas**: medición de trayectos y partidas de solo bots para encontrar atascos.

**Se cumple si** los 8 trayectos están entre 2:45 y 3:15, medidos por una persona, y tienen dificultad comparable según la tabla de `niveles`; el robot no se atasca en las rutas marcadas, y una partida con 3 bots termina.

## F4. Arte, sonido y personalidad
- **Arte 3D**: modelos restantes y animaciones.
- **Interfaz y audio**: efectos, sonido y reacciones del robot.
- **Niveles**: vestir la fábrica sin alterar rutas ni colisiones validadas.
- **Pruebas**: rendimiento y repetición de trayectos.

**Se cumple si** cada estado del robot se reconoce sin leer texto y el juego mantiene 60 FPS en el equipo del usuario.

## F5. Steam y pruebas externas
- **Red**: conexión mediante Steam, invitaciones y voz por proximidad.
- **Interfaz**: opciones y español/inglés.
- **Pruebas**: compilación exportada y registro de fallos.

**Se cumple si** personas ajenas al proyecto completan partidas por internet y hay una demo lista. Publicar o pagar tasas lo decide el usuario.
