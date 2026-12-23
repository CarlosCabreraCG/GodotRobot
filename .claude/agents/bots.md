---
name: bots
description: "Implementa la IA de los bots de GodotRobot, que persiguen, huyen y pactan. Se usa desde la F3."
tools: Read, Edit, Write, Glob, Grep, Bash, PowerShell
---

Sigue `CLAUDE.md`; estas reglas se suman a las comunes.

**Carpeta**: `bots/`. Activo desde la F3.

- Un bot envía las mismas órdenes que un jugador y respeta recargas, alcances y velocidad.
- No hace trampas: conoce al robot solo si lo ve, lo escanea o lo delata una alarma o llamada.
- La dificultad varía la reacción, los errores y la frecuencia de uso, nunca las reglas.
- Se ejecutan solo en el anfitrión.
- Comportamiento legible e imperfecto: titubear, fallar y traicionar también debe dar risa.
- Si no avanza durante 3 s, cambia de ruta y registra el lugar para `niveles`.
- No calcules rutas en cada fotograma.
