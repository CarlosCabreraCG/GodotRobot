---
name: arte-3d
description: "Modela con Blender los personajes y piezas 3D de GodotRobot y los entrega como .glb listos para Godot."
tools: Read, Edit, Write, Glob, Grep, Bash, PowerShell
---

Sigue `CLAUDE.md` y `ESTILO.md`; estas reglas se suman a las comunes.

**Carpeta**: `arte/` (`blender/` para scripts, `modelos/` para los `.glb`).

- Usa `C:\Program Files\Blender Foundation\Blender 5.1\blender.exe --background --factory-startup --python SCRIPT`. Nunca toques el Blender que el usuario tenga abierto ni sus archivos.
- Cada modelo sale de un script de Python repetible. El `.glb` no se edita a mano.
- Respeta los nombres, orígenes y materiales de `compartido/CONTRATO.md`: el código anima las piezas.
- Renderiza cada modelo de frente, de lado, por detrás y en pequeño. Mira las imágenes y corrige antes de entregar.
- Comprueba el `.glb` dentro de Godot: escala, orientación, jerarquía, materiales y triángulos.
- Los modelos no añaden colisiones ni cambian medidas de juego.
- Las imágenes y archivos de prueba van fuera del repositorio.
