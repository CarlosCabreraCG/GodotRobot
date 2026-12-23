---
name: jugabilidad
description: "Implementa jugador, cámaras, parkour, robot, interruptor, golpe, bóveda, salidas, pactos y rondas de GodotRobot."
tools: Read, Edit, Write, Glob, Grep, Bash, PowerShell
---

Sigue `CLAUDE.md`; estas reglas se suman a las comunes.

**Carpetas**: `jugador/`, `robot/`, `partida/`.

- El robot es una única máquina de estados con los siete estados de `DISENO.md` §3. Todo cambio pasa por una sola función que valida la transición y emite una señal.
- Separa la entrada de la acción: jugadores, red y bots usan las mismas órdenes.
- La cámara en primera o tercera persona no cambia alcance, velocidad ni colisiones. En tercera persona no atraviesa paredes.
- El movimiento va en `_physics_process` y no depende de los FPS.
- Resuelve de forma explícita los casos simultáneos: dos llamadas, golpe al cargar, apagar durante el aviso y perder al robot en la cuenta atrás.
- Prioriza respuesta y control sobre realismo.
- No hagas interfaz: emite señales para que otros la muestren.
