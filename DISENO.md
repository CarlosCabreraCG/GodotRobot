# Robot Heist: Betrayal Protocol — Documento de Diseño (GDD)

## 1. Concepto central

**Género**: Juego multijugador de fiesta cooperativo-competitivo (Friendslop), perspectiva 2D (lateral, isométrica o cenital), 2-4 jugadores (con bots de relleno).

**Premisa**: Tú y tus amigos entran a una fábrica de robots para robar el nuevo prototipo. Cada jugador debe **robar el robot de otro** y **escapar por su propia salida**. El robot no es un objeto de misión pasivo: es un **rehén que cambia de bando**, sigue a quien lo llama, puede ser apagado y cargado, y entra en pánico cuando es manipulado. La traición entre jugadores es la mecánica central, no un accidente.

**Inspiración declarada**: La lógica de los "Manhunt" de Dream en Minecraft — aprovechar las reglas del entorno para ganar velocidad, poner trampas a los perseguidores, y hacer que los cazadores se estorben entre sí. El caso específico del "rehén" que unos deben capturar y otro proteger es el núcleo de la tensión.

**Gancho de 1.5 segundos**: "Tú y tus amigos roban un robot. Pero cada uno tiene que robarse el robot del otro. Y el robot sigue al que usa el interruptor."

---

## 2. Bucle de juego central

1. **Fase de infiltración**: Los jugadores entran a la fábrica desde puntos distintos. El robot prototipo está en el centro (o en una zona aleatoria). Todos quieren ser el primero en "reclamarlo".
2. **Fase de posesión**: Un jugador toma el robot. Puede:
   - **Llevarlo en brazos**: más lento, pero el robot no puede ser llamado por otros.
   - **Dejarlo en modo "seguir"**: el robot lo sigue por parkour (escala paredes, salto con caída lenta), el jugador es más rápido, pero cualquiera puede usar un interruptor para llamarlo.
3. **Fase de traición**: Los demás jugadores usan sus interruptores (con recarga de varios minutos) para atraer al robot hacia ellos, o para hacer que el robot se suelte del cargador y corra hacia el llamador. El robot puede entrar en **estado de confusión** si es golpeado o encuentra un obstáculo mientras es llamado.
4. **Fase de escape**: Cada jugador debe llegar a **una de sus dos salidas asignadas**. Las salidas se seleccionan aleatoriamente de un total de 16 (8 activas para 4 jugadores, 2 por jugador). Esto evita trayectos injustos si estás lejos de tu salida original.
5. **Condición de victoria**: El primer jugador que llegue a una de sus salidas **con el robot en su posesión** (en brazos o siguiéndolo) gana. Si el robot está apagado y siendo cargado por otro, ese otro es el poseedor.

---

## 3. Mecánicas detalladas

### 3.1 El robot

**Estados del robot**:

| Estado | Comportamiento | Velocidad | Quién lo controla |
|---|---|---|---|
| **Seguir** | Sigue al jugador que lo reclamó; hace parkour (escala paredes, salto con caída lenta) | Rápida (sigue al jugador) | El poseedor actual |
| **Apagado** | Inmóvil, puede ser cargado en brazos | 0 (pero el cargador se ralentiza) | Quien lo cargue |
| **Llamado** | Corre hacia el jugador que usó el interruptor | Muy rápida | El llamador |
| **Confusión** | Se queda quieto o corre en dirección opuesta; no obedece a nadie | Irregular | Nadie (caos) |
| **Pánico** | Si es golpeado o encuentra obstáculo mientras es llamado, entra en confusión durante X segundos | Irregular | Nadie |

**Parkour del robot (modo seguir)**:
- Escala paredes verticales.
- Salto con caída lenta (flotación breve) para precisión en plataformas.
- Puede quedar atascado en obstáculos; el jugador debe esperar o ayudarlo (interacción de "rescate").
- Si el jugador se aleja demasiado, el robot se detiene y entra en "espera" (puede ser reclamado por otro).

**Cargar al robot**:
- El jugador se mueve al **60-70% de su velocidad normal**.
- No puede usar el interruptor mientras carga.
- Puede soltarlo en cualquier momento (el robot queda apagado en el suelo).
- Si es golpeado mientras carga, suelta al robot.

### 3.2 Interruptores

- **Cada jugador tiene un interruptor** con **tiempo de recarga de varios minutos** (ej. 2-3 minutos).
- **Efecto**: llama al robot hacia el jugador que lo usa. Si el robot está en modo "seguir" con otro jugador, se suelta y corre hacia el llamador. Si está apagado y siendo cargado, se activa y corre hacia el llamador (el cargador lo pierde).
- **Costo**: el interruptor es de **un solo uso por recarga**; usarlo en el momento equivocado te deja sin herramienta para el momento crítico.
- **Contra-jugada**: el poseedor puede **apagar al robot** antes de que el interruptor lo alcance (si está lo suficientemente cerca), forzando al llamador a cargarlo (lento) o a esperar otra recarga.

### 3.3 Escaneo

- **Efecto**: resalta la posición del robot a través de las paredes durante X segundos.
- **Costo**: el escaneo **revela tu propia posición** en el minimapa (mancha visible para todos) o **requiere que estés quieto** durante el escaneo.
- **Uso**: información asimétrica con precio; no es gratuito.

### 3.4 Salidas

- **Total**: 16 salidas en el mapa, separadas entre sí.
- **Selección**: al inicio de la partida, se seleccionan **8 salidas al azar** para 4 jugadores (2 por jugador). Para 2 jugadores, se seleccionan 4 (2 por jugador). Para 3, 6 (2 por jugador).
- **Asignación**: cada jugador recibe **2 salidas** (no necesariamente cercanas entre sí). Esto permite que, si estás lejos capturando el robot de otro, tengas una salida más cercana y no recorras injustamente todo el mapa.
- **Activación**: una salida solo se activa para ti si **posees el robot** (en brazos o siguiéndote). Si llegas sin el robot, no puedes escapar.
- **Victoria**: el primero en llegar a una de sus salidas con el robot gana.

### 3.5 Trampas y entorno (inspiración Manhunt)

- **Puertas y mecanismos**: los jugadores pueden cerrar puertas, activar plataformas, bloquear caminos.
- **Trampas de entorno**: alfombras que ralentizan, zonas de vapor que reducen visibilidad, cintas transportadoras que empujan.
- **Trampas de jugador**: el poseedor puede dejar al robot en modo "seguir" como señuelo, o usarlo para atraer a un perseguidor a una zona peligrosa.
- **El robot como herramienta**: en modo "seguir", el robot puede escalar paredes para alcanzar zonas que el jugador no puede; el jugador puede usarlo para distraer o para abrir caminos.

---

## 4. Modos de juego

### 4.1 Multijugador (2-4 jugadores)

- **Objetivo**: ser el primero en escapar con el robot por una de tus salidas.
- **Bots de relleno**: si faltan jugadores, se llenan con bots que usan las mismas mecánicas (interruptor, escaneo, cargar, apagar) con IA simple.
- **Comunicación**: chat de voz con volumen dependiente de la distancia (como R.E.P.O.) o chat de texto rápido. La comunicación es parte de la experiencia.

### 4.2 Un jugador (con bots)

- **Objetivo**: mismo, pero los bots son los "cazadores" que intentan robarte el robot.
- **Dificultad**: los bots tienen recarga de interruptor más lenta o escaneo menos frecuente para que sea justo.

---

## 5. Diseño de niveles

- **Fábrica de robots**: múltiples zonas conectadas (línea de montaje, almacén, oficina, zona de pruebas, túnel de mantenimiento).
- **Parkour**: plataformas, paredes escalables, conductos, cintas transportadoras.
- **Salidas**: 16 puntos distribuidos por todo el mapa, con rutas de escape variadas (conductos, puertas traseras, montacargas).
- **Zonas de riesgo**: vapor, electricidad, maquinaria en movimiento — pueden ralentizar o aturdir a jugadores y robots.
- **Aleatoriedad**: la posición inicial del robot y las salidas activas cambian por partida.

---

## 6. Estética y tono

- **Estilo**: 2D estilizado, legible, con animaciones exageradas para el caos (el robot tropezando, el jugador cargando con esfuerzo, el interruptor con efecto visual llamativo).
- **Tono**: cómico, caótico, "friendslop" — el fracaso es divertido, no frustrante.
- **Feedback**: sonidos claros para el interruptor (llamada), el escaneo (ping), el robot en confusión (pitidos erráticos), la carga (pasos pesados).

---

## 7. Prioridades de desarrollo (MVP)

1. **Robot con estados**: seguir, apagado, llamado, confusión. Parkour básico (escalar, salto con caída lenta).
2. **Interruptor con recarga**: la mecánica de traición debe ser lo primero en sentirse bien.
3. **Cargar al robot**: ralentización, soltar, ser golpeado.
4. **Salidas aleatorias**: 8 de 16, 2 por jugador, activación con robot.
5. **Escaneo con costo**: mancha en minimapa o quietud.
6. **Nivel único**: fábrica con zonas y parkour.
7. **Bots simples**: para probar en solitario.
8. **Trampas de entorno**: puertas, cintas, vapor.

---

## 8. Riesgos y mitigaciones

| Riesgo | Mitigación |
|---|---|
| El interruptor es demasiado poderoso | Recarga de varios minutos; el poseedor puede apagar al robot antes de que llegue; el robot en confusión no obedece |
| Los jugadores siempre cargan al robot | Cargar es lento; el robot en modo seguir es más rápido y permite parkour; el interruptor puede hacer que el robot se suelte |
| Las salidas fijas se memorizan | Salidas aleatorias (8 de 16); activación solo con robot |
| El escaneo es gratuito y rompe el juego | Revela tu posición o requiere quietud |
| Caos sin estrategia | Trampas de entorno, parkour, y el robot como herramienta para crear ventaja |
| Un jugador domina | Recarga de interruptor, estados de confusión, y la posibilidad de que dos jugadores se alíen temporalmente contra el líder |

---

## 9. Resumen en una frase

**Un juego de fiesta 2D donde tú y tus amigos se roban un robot entre sí, el robot sigue al que usa el interruptor, y el primero en escapar por una de sus dos salidas con el robot gana — con parkour, trampas y traición como combustible.**