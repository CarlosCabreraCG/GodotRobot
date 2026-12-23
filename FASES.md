# Fases de desarrollo

Una fase no empieza hasta cumplir los criterios de la anterior. El orquestador actualiza el estado.

| Fase | Estado |
|---|---|
| F0 Base | Cumplida |
| F1 Prototipo gris online | Pendiente de validación del usuario |
| F2 Partida completa | Pendiente |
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

## F2. Partida completa
- **Jugabilidad**: parkour completo, escaneo, bóveda, salidas, pactos, puntos, rondas y emergencia.
- **Red**: 4 jugadores, sala de espera y desconexiones.
- **Niveles**: 8 salidas, puerta, cinta y vapor en el mapa gris.
- **Interfaz**: menús, sala, marcador, pactos y salidas.
- **Pruebas**: puntuación, reparto de salidas y partida de 4 instancias.

**Se cumple si** 4 instancias terminan 3 rondas seguidas sin errores y el usuario valida una partida real.

## F3. Bots y fábrica
- **Niveles**: fábrica completa en gris, navegable por el robot.
- **Bots**: perseguir, huir, llamar, golpear y cargar, con dificultad ajustable; pactos sencillos.
- **Pruebas**: medición de trayectos y partidas de solo bots para encontrar atascos.

**Se cumple si** los 8 trayectos están entre 2:45 y 3:15, medidos por una persona, y tienen dificultad comparable según la tabla de `niveles`; el robot no se atasca en las rutas marcadas, y una partida con 3 bots termina.

## F4. Arte, sonido y personalidad
- **Interfaz, arte y audio**: modelos, animaciones, efectos, sonido y reacciones del robot.
- **Niveles**: vestir la fábrica sin alterar rutas ni colisiones validadas.
- **Pruebas**: rendimiento y repetición de trayectos.

**Se cumple si** cada estado del robot se reconoce sin leer texto y el juego mantiene 60 FPS en el equipo del usuario.

## F5. Steam y pruebas externas
- **Red**: conexión mediante Steam, invitaciones y voz por proximidad.
- **Interfaz**: opciones, controles y español/inglés.
- **Pruebas**: compilación exportada y registro de fallos.

**Se cumple si** personas ajenas al proyecto completan partidas por internet y hay una demo lista. Publicar o pagar tasas lo decide el usuario.
