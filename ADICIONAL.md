# Parkour, obstáculos y mapa

Complementa a `DISENO.md`, que manda en caso de conflicto.

**Principio**: la diversión nace de la tensión entre la velocidad y la posesión del robot. Todo obstáculo debe frenar al perseguidor, acelerar al que huye o crear una ocasión de traicionar.

## 1. Parkour

| Acción | Jugador | Cargando | Robot siguiendo |
|---|---|---|---|
| Correr | 100 % | 65 % | Igual que el jugador |
| Saltar | Sí | Reducido | Automático, con caída lenta |
| Salto con carrerilla | Tras 1 s corriendo; se pierde al girar bruscamente | No | Automático |
| Deslizarse | Sí | No | Se agacha automáticamente |
| Trepar | En paredes con agarres | Mitad de velocidad | Automático y más rápido |
| Salto de pared | Sí, exige ritmo | No | Automático |
| Caída lenta | No | No | Sí, 0,5-1 s |

Si el robot no puede continuar, pasa a Espera. Hay que volver a buscarlo, y cualquiera puede llamarlo o reclamarlo.

## 2. Obstáculos

### Primera versión

| Elemento | Jugador | Robot | Decisión que crea |
|---|---|---|---|
| **Puerta** | La abre o cierra; cerrada bloquea 10 s | No puede abrirla | Cortar el paso o quedar separado del robot |
| **Cinta** | Lo empuja; su dirección se invierte con una palanca | Lo empuja | Ganar velocidad o entregar el robot |
| **Vapor** | Reduce la visión; se activa 5 s con una válvula | Lo ralentiza | Esconderse o perder al robot |

Además, la geometría de parkour: muros trepables, plataformas estrechas, pozos de salto de pared y fosos. Un foso ancho no se cruza cargando.

### Más adelante

| Elemento | Efecto |
|---|---|
| Plataforma móvil o elevable | Crea o corta rutas |
| Electricidad | Aturde al jugador y confunde al robot |
| Conducto | Solo para jugadores |
| Zona de baja gravedad | Cambia los saltos; el robot va más lento |

**Señuelo**: dejar al robot suelto para atraer a un rival no necesita un sistema propio; surge de las reglas.

**Doble filo**: toda trampa puede perjudicar también a quien la usa.

## 3. Ritmo

- **Huir**: correr, ganar distancia, encontrar un obstáculo, decidir si cargar o dejar seguir, escapar o perderlo.
- **Perseguir**: localizar, acercarse, llamar o golpear, forzar una decisión.

## 4. Mapa: la fábrica

| Zona | Carácter |
|---|---|
| **Bóveda** (centro) | Inicio cooperativo, varias salidas |
| **Línea de montaje** | Cintas y brazos; ruta principal |
| **Almacén** | Estantes altos, pasillos estrechos y verticalidad |
| **Oficinas** | Puertas y salas pequeñas |
| **Zona de pruebas** | Espacio abierto con parkour |
| **Mantenimiento** | Atajos; el robot solo pasa por algunos |
| **Salidas** | 8 puntos en la periferia |

### Reglas

- Entre la bóveda y cada salida hay 2-3 rutas que se cruzan con otras.
- Cada ruta tiene un punto de decisión, uno de trampa y uno de encuentro.
- Al menos una ruta por salida es transitable de principio a fin cargando al robot, y otra con el robot siguiendo.
- Siempre debe haber atajos para perseguidores.
- El recorrido es casi laberíntico: subidas, bajadas, desvíos y parkour, pero con puntos de referencia para orientarse.
- **Misma dificultad para todas las salidas**: tiempo, número de saltos difíciles, desnivel, puntos de trampa y atajos comparables. `niveles` entrega una tabla con esos datos por salida.

### Verificar los 3 minutos

- Se mide desde que se reclama al robot hasta que se abre la salida, sin rivales, con el robot siguiendo y por la ruta más rápida conocida.
- Objetivo por salida: **2:45-3:15** (A). La medición automática sirve de aviso; la válida es la de una persona jugando.
- Orientación: a 5 m/s de media efectiva son **unos 900 m de recorrido**, no de ancho del mapa. Se consigue con plantas, rodeos y verticalidad.
- El mapa gris de la fase 1 es pequeño y no tiene que cumplir este tiempo. Se exige desde la fase 3.

## 5. Ejemplo

1. A y B abren la bóveda; A reclama al robot y corre por la línea de montaje.
2. B usa el interruptor y suena el aviso.
3. A apaga al robot antes de 1,5 s. La llamada falla y B gasta su recarga.
4. A lo carga y queda al 65 %. C se acerca.
5. A pacta con D, que cierra una puerta ante C.
6. A llega a su salida con D. Empieza la cuenta de 3 s.
7. D rompe el pacto y golpea a A. El robot cae apagado.
8. D lo carga y huye hacia su propia salida, con todos detrás.
