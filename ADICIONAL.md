## Conclusión anticipada

La diversión de tu juego debe provenir de **"la tensión entre la velocidad de persecución y la posesión del robot"**. Los obstáculos y el parkour no son decoración, sino que deben servir a tres cosas: **ralentizar al perseguidor, acelerar al que huye, y crear espacio para la traición**. Los jugadores deben sentir constantemente: "Puedo escapar, pero tengo que arriesgarme"; "Puedo alcanzarlo, pero tengo que traicionar a alguien".

---

## 1. Sistema de parkour: el robot es tu "herramienta de movimiento"

El robot en modo "seguir" no es solo un rehén, es una **extensión de tu capacidad de movimiento**. Esto es lo que más te diferencias de los juegos de persecución ordinarios.

### 1.1 Acciones básicas del jugador

| Acción | Descripción | Nota de diseño |
|---|---|---|
| **Correr** | Velocidad normal | Línea base |
| **Saltar** | Salto de altura media | Puede saltar plataformas de 1-2 bloques de altura |
| **Salto con carrerilla** | Saltar después de correr para obtener mayor distancia | Requiere acumular velocidad, se pierde al girar |
| **Deslizarse** | Pasar por espacios bajos o esquinas | No puede usarse mientras se carga al robot |
| **Trepar** | Trepar paredes con salientes | El robot puede hacerlo automáticamente, el jugador necesita puntos de agarre |
| **Salto de pared** | Saltar entre dos paredes cercanas para subir | Requiere ritmo, se pierde al fallar |

### 1.2 Movimiento del robot en modo "seguir"

El robot tiene **capacidades de parkour superiores a las del jugador**, lo que significa que cuando sigue, a menudo te alcanza o incluso te espera.

- **Escalada automática de paredes**: el robot puede trepar cualquier pared con salientes, sin necesidad de puntos de agarre.
- **Salto con caída lenta**: después de saltar, el robot tiene una breve flotación (aproximadamente 0.5-1 segundo), lo que le permite aterrizar con precisión en plataformas estrechas.
- **Salto automático de obstáculos**: cuando el robot sigue, si encuentra obstáculos bajos, salta automáticamente; si encuentra espacios altos, se agacha automáticamente.
- **Punto de atascamiento**: si el robot encuentra un obstáculo que no puede superar (como un espacio demasiado estrecho o una pared demasiado lisa), se detiene y entra en estado de "espera". El jugador debe **regresar a buscarlo** o **usar el interruptor para llamarlo** (si tiene recarga).

**Implicación de diseño**: cuando el robot sigue, el jugador no puede "simplemente correr hacia adelante". Debes considerar si el robot puede seguir tu ruta. Si eliges una ruta que el robot no puede pasar, el robot se atascará, y en ese momento el enemigo puede usar el interruptor para llamarlo.

### 1.3 Interacción entre cargar al robot y el parkour

Cuando cargas al robot:

- **Velocidad reducida al 60-70%**.
- **No puedes usar deslizamiento, salto de pared, salto con carrerilla**.
- **Puedes saltar**, pero la altura y distancia del salto se reducen.
- **Puedes trepar**, pero la velocidad de trepar se reduce a la mitad.
- **No puedes usar el interruptor**.

Esto significa: **cargar al robot te hace lento y torpe, pero el robot está completamente bajo tu control**. Cuando lo dejas seguir, eres rápido y ágil, pero el robot puede ser llamado por otros.

---

## 2. Diseño de obstáculos: cada obstáculo es una "decisión"

Los obstáculos no deben ser solo "cosas que te bloquean", sino **herramientas que te obligan a elegir entre velocidad y control**.

### 2.1 Obstáculos de entorno (neutrales, aplican a todos)

| Tipo | Efecto en jugadores | Efecto en el robot | Uso táctico |
|---|---|---|---|
| **Cinta transportadora** | Empuja en dirección de la cinta | El robot también es empujado | Puede usarse para acelerar la huida, pero también puede empujar al robot hacia el enemigo |
| **Zona de vapor** | Reduce la visibilidad | El robot se vuelve más lento en el vapor | El que huye puede entrar al vapor para perder al perseguidor, pero el robot también se pierde |
| **Plataforma móvil** | Se mueve hacia adelante y hacia atrás | El robot puede subirse | El que huye puede usar la plataforma para crear distancia, el perseguidor puede quedar bloqueado |
| **Puerta de apertura y cierre** | Requiere activación manual | El robot no puede abrir puertas | El que huye puede cerrar la puerta para bloquear al perseguidor, pero el robot también queda bloqueado |
| **Zona de electricidad** | Aturde brevemente | El robot entra en confusión | Arma de doble filo: puede aturdir al perseguidor, pero también hacer que el robot se pierda |
| **Tubería/conducto** | Solo los jugadores pueden entrar | El robot no puede entrar | El que huye puede esconderse en la tubería para evitar la persecución, pero el robot no puede seguirlo |

### 2.2 Obstáculos de parkour (requieren operación)

| Tipo | Descripción | Nota de diseño |
|---|---|---|
| **Muro escalable** | Pared con salientes, los jugadores trepan lentamente | El robot lo hace automáticamente y más rápido |
| **Plataforma estrecha** | Plataforma de un solo bloque de ancho | El robot con caída lenta puede aterrizar con precisión, el jugador necesita precisión |
| **Salto de pared** | Dos paredes paralelas, saltar alternativamente para subir | El jugador necesita ritmo, el robot lo hace automáticamente |
| **Foso** | Espacio amplio, requiere salto con carrerilla o plataforma móvil | Cargar al robot no puede cruzar |
| **Zona de caída lenta** | Gravedad reducida en el área | El robot se mueve más lentamente, el jugador puede usarlo para controlar el aterrizaje |

### 2.3 Trampas activables por jugadores (inspiradas en Manhunt)

| Trampa | Efecto | Costo/restricción |
|---|---|---|
| **Cortina de vapor** | Activa vapor durante 5 segundos, reduce visibilidad | Solo se puede activar una vez, requiere recarga |
| **Cinta reversa** | Invierte la dirección de la cinta transportadora | Solo se puede activar en el lado de la cinta |
| **Cierre de puerta** | Cierra una puerta durante 10 segundos | El que huye también puede quedar bloqueado |
| **Plataforma trampa** | La plataforma se eleva/desciende, cambia la ruta | Requiere activación manual, fácil de exponerse |
| **Señuelo de robot** | Deja al robot en modo "seguir" en un lugar, atrae al perseguidor | El robot puede ser llamado por el interruptor |

**Principio de diseño**: todas las trampas deben ser **de doble filo**. El que huye puede usarlas para bloquear al perseguidor, pero también pueden bloquearse a sí mismos o al robot. Esto crea la tensión de "usar o no usar".

---

## 3. Mecánicas que facilitan la huida

### 3.1 Movilidad del que huye

- **Salto de pared**: en espacio estrecho, saltar entre paredes para ganar altura rápidamente.
- **Deslizamiento**: pasar rápidamente por espacios bajos, no puede usarse mientras se carga al robot.
- **Caída lenta**: después de saltar desde un lugar alto, mantener presionado para caer lentamente, facilita el aterrizaje preciso en plataformas estrechas.
- **Carrera con carrerilla**: después de correr durante 1 segundo, el siguiente salto tiene mayor distancia.

### 3.2 Herramientas del que huye (además del interruptor)

| Herramienta | Efecto | Recarga |
|---|---|---|
| **Apagar robot** | El robot se detiene, no puede ser llamado | Inmediato, pero requiere estar cerca |
| **Soltar robot** | Deja al robot en el suelo (estado apagado) | Inmediato |
| **Señuelo** | Deja al robot en modo "seguir" en un lugar, el jugador se va | El robot puede ser llamado por el interruptor |
| **Cerrar puerta** | Bloquea temporalmente la ruta del perseguidor | Requiere estar cerca de la puerta |

### 3.3 Ritmo de huida

El ritmo de huida debe ser: **correr → crear distancia → encontrar obstáculo → decidir si cargar o dejar seguir → escapar o ser alcanzado**.

- Si dejas seguir al robot: eres rápido, pero el robot puede ser llamado.
- Si cargas al robot: eres lento, pero el robot está bajo control.
- Si apagas al robot: el robot se detiene, pero el perseguidor puede recogerlo.

**La decisión clave**: ¿en qué momento cambiar de "dejar seguir" a "cargar"? Esto depende de la distancia al perseguidor y de si la ruta por delante es adecuada para que el robot la siga.

---

## 4. Mecánicas que facilitan la persecución

### 4.1 Movilidad del perseguidor

El perseguidor tiene las mismas capacidades de parkour que el que huye, pero **no tiene al robot**. Esto significa:

- El perseguidor es **más rápido** (sin la carga del robot).
- El perseguidor puede **usar el interruptor** para llamar al robot.
- El perseguidor puede **usar el escaneo** para localizar al robot.

### 4.2 Herramientas del perseguidor

| Herramienta | Efecto | Recarga |
|---|---|---|
| **Interruptor** | Llama al robot hacia ti | 2-3 minutos |
| **Escaneo** | Resalta la posición del robot a través de paredes | Revela tu posición o requiere quietud |
| **Congelar robot** | El robot se detiene durante X segundos | Requiere estar cerca del robot |
| **Golpear** | Golpea al que huye, hace que suelte al robot | Requiere estar cerca |

### 4.3 Ritmo de persecución

El ritmo de persecución debe ser: **localizar → acercarse → usar interruptor/escaneo → obligar al que huye a elegir → atrapar o fallar**.

- Si el que huye deja seguir al robot: usa el interruptor para llamarlo, el que huye pierde el control.
- Si el que huye carga al robot: acércate, golpea para hacer que lo suelte.
- Si el que huye apaga al robot: acércate, recoge el robot.

**La decisión clave**: ¿cuándo usar el interruptor? Si lo usas demasiado pronto, el que huye puede apagar al robot; si lo usas demasiado tarde, el que huye ya escapó.

---

## 5. Diseño del mapa: la fábrica como "laberinto de decisiones"

### 5.1 Zonas

| Zona | Característica | Uso táctico |
|---|---|---|
| **Línea de montaje** | Cintas transportadoras, brazos mecánicos, plataformas móviles | Ruta principal, pero las cintas pueden empujar al robot |
| **Almacén** | Estantes altos, pasillos estrechos, cajas apiladas | Rutas de parkour, pero fácil de bloquear |
| **Oficina** | Puertas, pasillos, salas pequeñas | Rutas de huida, pero fácil de ser alcanzado |
| **Zona de pruebas** | Espacio abierto, obstáculos de parkour | Campo de batalla para persecución y huida |
| **Túnel de mantenimiento** | Tuberías, conductos, espacio estrecho | Solo para jugadores, el robot no puede entrar |
| **Zona de salida** | 16 salidas distribuidas | Cada jugador tiene 2 salidas |

### 5.2 Principios de diseño de rutas

- **Cada ruta tiene un "punto de decisión"**: un obstáculo que requiere que el jugador elija "cargar o dejar seguir".
- **Cada ruta tiene un "punto de trampa"**: un lugar donde se puede activar una trampa.
- **Cada ruta tiene un "punto de encuentro"**: un lugar donde es probable que se encuentren el que huye y el perseguidor.
- **Las rutas no son únicas**: al menos 2-3 rutas diferentes conducen a cada salida.

### 5.3 Distribución de salidas

- **16 salidas**, distribuidas en diferentes zonas del mapa.
- **8 activas** (para 4 jugadores), **2 por jugador**.
- **Las salidas activas se seleccionan aleatoriamente**, pero cada jugador tiene al menos una salida relativamente cercana a su punto de inicio.
- **La activación de la salida requiere posesión del robot**: si llegas sin el robot, no puedes escapar.

---

## 6. Interacción de mecánicas: un ejemplo de partida

**Escenario**: 4 jugadores, A tiene el robot (modo seguir), B, C, D están persiguiendo.

1. **A corre por la línea de montaje**, el robot sigue automáticamente, saltando obstáculos.
2. **B usa el interruptor**, el robot se suelta y corre hacia B.
3. **A rápidamente se da la vuelta y apaga al robot**, el robot se detiene.
4. **A carga al robot**, la velocidad se reduce al 60%.
5. **C se acerca**, A no puede correr rápido, C está a punto de alcanzarlo.
6. **A usa el salto de pared** (puede usarse mientras carga, pero más lento), sube a un estante alto.
7. **C no puede trepar rápidamente**, A crea distancia.
8. **A llega a una de sus salidas**, con el robot, escapa.

**Punto clave**: cada paso es una **decisión arriesgada**. A apaga el robot para evitar el interruptor de B, pero se vuelve lento; A usa el salto de pared para crear distancia, pero el robot también se vuelve más lento al cargarlo.

---

## 7. Resumen: principios de diseño de obstáculos y parkour

1. **El robot es una herramienta de movimiento, no una carga**: en modo seguir, el robot te ayuda a moverte; en modo cargar, el robot te arrastra.
2. **Cada obstáculo es una decisión**: cargar o dejar seguir, apagar o no apagar, usar trampa o no usarla.
3. **Las trampas son de doble filo**: bloquear al perseguidor también puede bloquearse a sí mismo.
4. **El parkour debe ser "fácil de aprender, difícil de dominar"**: las acciones básicas son simples, pero usarlas bajo presión requiere habilidad.
5. **El mapa es un laberinto de decisiones**: cada ruta tiene puntos de decisión, puntos de trampa, puntos de encuentro.
6. **La activación de la salida requiere el robot**: esto obliga a los jugadores a no abandonar el robot, y también hace que el robot sea el centro de la persecución.

Si necesitas que continúe expandiendo alguna sección (como el diseño específico del mapa, la lógica de IA de los bots, la implementación técnica de las trampas), dímelo.