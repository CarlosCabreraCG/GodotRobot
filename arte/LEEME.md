# Modelos 3D

Todo es propio, hecho por script; no hay recursos externos. Para rehacer los `.glb`:

    blender --background --factory-startup --python arte/blender/robot.py     (o ladron.py, fabrica.py)

En metros, frente hacia -Z, sin colisiones. Cada script falla si pasa de 4000 triángulos (personajes) u 800 (piezas).

## Personajes

| Modelo | Alto | Color que cambia el código |
|---|---|---|
| `robot.glb` | 1,2 | `Pintura` (cuerpo) y `Luz` (ojos y bombilla) |
| `ladron.glb` | 1,8 | `Equipo` (gorro, jersey, mangas y parche del saco) |

- Las mallas tienen varios materiales. No uses `material_override`: borra la cara y las franjas. Recorre las superficies y usa `set_surface_override_material` donde `resource_name` coincida.
- `Cuerpo` de `ladron.glb` tiene cuatro hijos en el mismo sitio del saco: `Simbolo1` estrella, `Simbolo2` rayo, `Simbolo3` trébol y `Simbolo4` corona. **Vienen todos visibles**: deja solo el del jugador. El límite de triángulos cuenta uno.
- `Cuerda` gira sobre su eje Z.

## Fábrica

Ancho x alto x fondo. "Origen" es el punto que se coloca en el mapa.

| Pieza | Medidas | Origen |
|---|---|---|
| `panel_pared` | 2 x 3 x 0,1 | Base, sobre la cara del muro |
| `panel_pared_bajo` | 2 x 2 x 0,1 | Igual |
| `bloque_suelo` | 2 x 0,4 x 2 | Centro de la cara que se pisa |
| `barandilla` | 2 x 1 x 0,2 | Base |
| `tuberia_recta` | 2 de largo, 0,4 de diámetro (bridas 0,52) | Un extremo; avanza hacia +X |
| `tuberia_codo` | 0,5 x 0,5 entre extremos | Entra hacia +X y sale en (0,5, 0,5, 0) hacia +Y |
| `engranaje` | 1,6 de diámetro, 0,3 de fondo | Centro; gira sobre su eje Z |
| `caja_juguetes` | 1,2 x 0,9 x 0,9 | Base |
| `bidon` | 0,7 de diámetro, 0,95 de alto | Base |
| `cartel_senal` | 1,4 x 0,8 x 0,1 | Centro de la cara trasera; la flecha apunta a +X |
| `foco` | 0,55 x 0,4 x 0,8 | Pared. No incluye luz: su bombilla está en (0, -0,12, -0,55) |

- Alturas del mapa: 3 = panel; 5 = panel + bajo; 6 = 2 paneles; 8 = 2 paneles + bajo.
- En largos impares, estira los paneles y losas en su ancho entre 0,8 y 1,25 (5 m = 3 paneles a 0,83).
- Una barandilla, caja o bidón parece sólida: ponla solo donde ya haya una colisión equivalente.
