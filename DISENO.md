# Robot Heist: Betrayal Protocol — Documento de diseño

Fuente de verdad de las reglas. `ADICIONAL.md` detalla parkour, obstáculos y mapa; si se contradicen, manda este documento.
Los números marcados con **(A)** son iniciales y se ajustan jugando.

## 1. Concepto

- **Género**: juego de fiesta 3D online, 2-4 jugadores (con bots de relleno). PC (Steam).
- **Cámara**: tercera persona por defecto, alternable a primera persona en cualquier momento, como en Minecraft o Roblox. La elección no da ventajas de reglas.
- **Premisa**: hay **un solo robot**. Un jugador se lo lleva y los demás deben robárselo. Gana quien escapa con él por una de sus salidas.
- **Gancho**: "Entre todos roban un robot. Solo uno se lo queda. Y el robot obedece a quien lo llama."
- **Inspiración**: Manhunt de Dream: persecución larga, uso del entorno y cazadores que se estorban.

## 2. Una ronda

1. **Infiltración**: cada jugador entra por un punto distinto y llega a la bóveda.
2. **Robo cooperativo**: abrir la bóveda exige a dos jugadores a la vez, uno en cada palanca, durante 1,5 s (A). Al abrirse, el robot es de quien lo reclame primero.
3. **Persecución**: el poseedor va hacia una de sus dos salidas; los demás intentan quitárselo.
4. **Escape**: el poseedor inicia la apertura de su salida y resiste la cuenta atrás.
5. **Puntos** y siguiente ronda.

### Duración

| Concepto | Valor |
|---|---|
| Trayecto bóveda-salida, sin enemigos | **3 min** de referencia (A), medido en todas las salidas |
| Ronda con enemigos | unos 6 min (A) |
| Emergencia: todas las salidas activas sirven a cualquiera | minuto 8 (A) |
| Final forzado: sin escape, el poseedor gana 1 punto | minuto 10 (A) |
| Partida | 3 rondas (A) |

La emergencia y el final forzado evitan rondas interminables.

## 3. El robot

### Estados

| Estado | Comportamiento | Sale de él cuando |
|---|---|---|
| **Bóveda** | Encerrado, inmune a todo | Se abre la bóveda → Espera |
| **Espera** | Quieto y encendido, sin dueño | Lo reclaman, llaman o apagan |
| **Siguiendo** | Sigue a su poseedor haciendo parkour | Lo llaman, lo apagan, se atasca o queda a más de 25 m (A) → Espera |
| **Llamado** | Corre hacia quien lo llamó | Llega → Siguiendo; pasan 20 s (A) → Espera; otra llamada → Confundido |
| **Apagado** | Inmóvil en el suelo | Alguien lo enciende o lo carga |
| **Cargado** | En brazos de un jugador | Lo sueltan o golpean al cargador → Apagado |
| **Confundido** | Corre sin rumbo, no obedece a nadie | Pasan 4 s (A) → Espera |

- Un golpe al robot, o electricidad, mientras está Siguiendo o Llamado lo deja Confundido.
- **Poseedor** es quien lo carga o a quien sigue. En los demás estados nadie lo posee.
- Solo el robot tiene caída lenta y escalada automática.

### Cargar

- Velocidad del cargador: 65 % (A). Salto reducido y trepar a mitad de velocidad.
- Prohibido al cargar: deslizarse, salto de pared, salto con carrerilla, golpear y usar el interruptor.
- Apagar tarda 0,5 s y exige estar a 2 m (A). Cargar un robot encendido incluye apagarlo.

### El triángulo

- **Seguir** es rápido, pero vulnerable al interruptor.
- **Cargar** es inmune al interruptor, pero lento y vulnerable al golpe.
- **Dejarlo apagado** es inmune al interruptor, pero cualquiera puede recogerlo.

### Personalidad

Gritos al ser robado, miedo ante golpes, berrinches al ser maltratado y cariño por quien lo trata bien. Es la estrella del juego. Al principio es solo expresiva: no cambia las reglas.

## 4. Herramientas

### Velocidad
Todos los jugadores corren igual: 7 m/s (A). Chocan entre sí: el cuerpo sirve para cortar el paso. El perseguidor no tiene bonificación: alcanza gracias al interruptor, a los atajos, al escaneo y a la lentitud de cargar. Si las pruebas muestran que quien huye casi nunca es alcanzado, se revisa.

### Interruptor
- Recarga: 30 s (A). Alcance: todo el mapa.
- **Aviso** sonoro y visual de 1,5 s (A) para todos; después el robot pasa a Llamado.
- Si al terminar el aviso el robot está Apagado o Cargado, la llamada falla y la recarga se gasta igual.
- Si dos jugadores llaman a la vez (avisos solapados, o una llamada nueva con el robot ya Llamado), el robot queda Confundido.
- No puede llamarlo su poseedor actual, ni nadie mientras esté en la bóveda.

### Golpe
Corto alcance, recarga de 1,5 s (A). Empuja y aturde 0,6 s (A); obliga a soltar al robot.

### Escaneo
Resalta al robot a través de las paredes durante 4 s (A) y revela tu posición a todos durante el mismo tiempo. Recarga de 25 s (A).

## 5. Pactos

- Disponibles con 3 o 4 jugadores. Uno lo propone a menos de 3 m (A) y el otro lo acepta antes de 8 s (A), también cerca. Cada uno tiene un pacto como máximo.
- Dura hasta que se rompe, acaba la ronda o quedan menos de 3 jugadores.
- El pacto solo es visible para sus dos miembros, que no se golpean mientras dure.
- Si ambos están en la salida del poseedor, la cuenta atrás es de 3 s (A) en vez de 5.
- Cualquiera puede romperlo al instante. Esos dos jugadores no pueden volver a pactar en 60 s (A).

| Resultado | Puntos (A) |
|---|---|
| Escapar solo | 4 |
| Escapar con pacto: poseedor | 3 |
| Escapar con pacto: cómplice presente en la salida | 2 |
| Final forzado: poseedor | 1 |

El cómplice gana más si traiciona a tiempo, y el poseedor gana más si se libra de él y resiste los 5 s.

## 6. Salidas

- Primera versión: 8 puntos fijos. Se activan 2 por jugador y se reparten al azar en cada ronda. Ampliación futura: 16.
- Todos ven las salidas activas y a quién pertenecen.
- La cuenta empieza sola al cumplirse las condiciones. Solo vale para el poseedor, en una salida suya y con el robot cargado o siguiéndolo a menos de 4 m (A). Con la cuenta en marcha se toleran 5,5 m (A).
- **Cuenta atrás de 5 s** con alarma para todos. Se reinicia si pierde al robot, abandona la zona o recibe un golpe, aunque el robot le siga.

## 7. Modos

- **Sala**: mientras se espera, juego libre en el mapa, sin puntos. El anfitrión empieza la partida; después no entra nadie nuevo.
- Si un jugador se va, la partida sigue con los demás. Si queda uno solo, se vuelve a la sala.
- Gana quien suma más puntos; puede haber empate.
- **Online, 2-4 jugadores**: el anfitrión puede rellenar con bots.
- **Un jugador**: con bots, y las mismas reglas.
- Voz por proximidad en una fase posterior; antes, mensajes rápidos.

## 8. Tono

3D estilizado de pocos polígonos, legible y con animaciones exageradas. Cómico y caótico: fracasar debe dar risa. Cada estado del robot se distingue por color, postura y sonido.

## 9. Riesgos

| Riesgo | Respuesta |
|---|---|
| El 3D cuesta más que el 2D | Prototipo gris hasta validar la diversión; arte sencillo y modular |
| Un trayecto de 3 min puede exigir un mapa grande y vacío | Rutas verticales y sinuosas que se cruzan; medirlo antes de decorar |
| El robot se atasca en 3D | Rutas navegables marcadas, enlaces de salto y paso a Espera |
| Desincronización online | El anfitrión decide el robot, las salidas y los puntos |
| Interruptor dominante o irrelevante | Medir usos y éxito por ronda y ajustar |
| Los pactos se ignoran | Medir cuántos se hacen y se rompen; ajustar puntos |
