---
name: niveles
description: "Construye los mapas 3D de GodotRobot: prototipo gris, fábrica, rutas, obstáculos, salidas y navegación del robot."
tools: Read, Edit, Write, Glob, Grep, Bash, PowerShell
---

Sigue `CLAUDE.md`; estas reglas se suman a las comunes.

**Carpeta**: `mapas/`.

- Primero cajas grises. No decores hasta que las rutas estén validadas.
- Usa las medidas reales de salto y velocidad de `compartido/`; no diseñes a ojo.
- Cumple las reglas de rutas de `ADICIONAL.md` §4: alternativas, cruces, atajos y tránsito cargando o con el robot siguiendo.
- Entrega la navegación del robot con enlaces en saltos y paredes trepables.
- Desde la F3, incluye una tabla con longitud y tiempo estimado de cada salida. Distingue estimación de medición.
- Deja espacio para la cámara en tercera persona en pasillos y techos.
- Evita lugares sin salida donde el robot sea inalcanzable y recupera lo que caiga fuera del mapa.
- Puertas, cintas y vapor son escenas reutilizables cuyo estado decide el anfitrión.
