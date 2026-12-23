# Estilo visual

**Idea**: un golpe de película dentro de una fábrica de juguetes de hojalata. Los objetos parecen juguetes grandes; el robot es el más valioso y el más vivo.

## Formas
- Volúmenes gruesos y sencillos, con bordes biselados que atrapen la luz. Nada fino ni realista.
- La silueta manda: robot y ladrón se reconocen a 30 m y en negro.
- **Robot** (1,2 m): cabeza grande, ojos redondos luminosos, bombilla y llave de cuerda en la espalda. Tierno y algo torpe.
- **Ladrón** (1,8 m): antifaz, gorro y saco o mochila, manos grandes. Pícaro, no amenazador. Es una sola figura, sin rasgos de una persona concreta.
- **Fábrica**: chapa con remaches, engranajes, tuberías, cajas de juguetes, cintas y carteles.

## Color
| Uso | Color |
|---|---|
| Fondo y sombras | azul petróleo `#16323A` |
| Paredes y máquinas | verde azulado `#3E7C7B` |
| Suelo y papel | crema `#F2E3C2` |
| Acento, llamadas a la acción | naranja señal `#F2762E` |
| Metal valioso, detalles | latón `#D9A441` |
| Texto oscuro | `#10242A` |

- El escenario va apagado; lo más saturado son los jugadores, el robot y los avisos.
- Jugadores: rojo, azul, verde y amarillo, siempre con otra señal además del color.
- Los colores de estado del robot son los que ya usa el código y significan lo mismo en el modelo y en el HUD.
- Franjas diagonales solo donde hay peligro o alarma.

## Técnica
- Modo Compatibility: colores planos y luz, sin depender de efectos avanzados.
- Hasta 4000 triángulos por personaje y 800 por pieza; pocos materiales y compartidos.
- Todo se hace en el proyecto. No se descargan modelos, texturas ni fuentes sin permiso del usuario.

## Interfaz
- Carteles y placas de fábrica: paneles sólidos crema o petróleo, borde grueso, esquinas algo redondeadas y remaches discretos.
- Títulos grandes y compactos; textos cortos y sin adornos. Contraste mínimo de 4,5:1.
- Un solo botón destacado en naranja por pantalla. Foco, ratón encima y pulsado se distinguen.
- Animaciones de 0,1 a 0,25 s que respondan a algo que ocurre. Nada se mueve sin motivo durante la partida.
- En el HUD, el centro queda libre. Las teclas se dibujan como teclas.
