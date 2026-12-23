"""Piezas de fabrica para vestir el mapa. Medidas y uso en arte/LEEME.md."""
import math
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from comun import Pieza, exportar, mover, rectangulo  # noqa: E402

LIMITE = 800


def remache(p, x, y, z, m=None, radio=0.04, mat="Laton"):
    """Remache que mira a -z."""
    base = m if m is not None else mover()
    p.torno(mat, [(radio, 0), (radio * 0.75, radio * 0.45), (0, radio * 0.6)], base @ mover(x, y, z, rx=-90), lados=6)


def panel(nombre, alto):
    """Chapa de 2 m de ancho; el origen esta en la base, sobre la cara del muro."""
    p = Pieza(nombre)
    p.placa("Chapa", rectangulo(2.0, alto, 0.01, 1), 0.03, mover(0, alto / 2, -0.015), bisel=0)
    # Zocalo, cornisa y montantes laterales a medias: dos paneles juntos forman uno entero.
    p.caja("Petroleo", (2.0, 0.30, 0.09), mover(0, 0.15, -0.035), bisel=0.02, seg=1)
    p.caja("Petroleo", (2.0, 0.14, 0.09), mover(0, alto - 0.07, -0.035), bisel=0.02, seg=1)
    # Chapa abombada con la esquina redonda.
    libre = alto - 0.44
    filas = 2 if alto > 2.5 else 1
    paso = libre / filas
    for i in range(filas):
        y = 0.30 + paso * (i + 0.5)
        p.placa("ChapaClara", rectangulo(1.84, paso - 0.12, 0.10, 3), 0.05, mover(0, y, -0.05), bisel=0.022)
        for sx in (-1, 1):
            for sy in (-1, 1):
                remache(p, sx * 0.80, y + sy * (paso / 2 - 0.18), -0.075)
    if filas == 2:
        # Rejilla de ventilacion abajo.
        for k in range(4):
            p.caja("Petroleo", (0.8, 0.055, 0.03), mover(0, 0.30 + paso * 0.5 - 0.21 + k * 0.14, -0.078), bisel=0.01, seg=1)
    return p


def bloque_suelo():
    """Losa de 2 x 2 x 0,4 m. El origen esta en el centro de la cara que se pisa."""
    p = Pieza("bloque_suelo")
    p.caja("Petroleo", (2.0, 0.34, 2.0), mover(0, -0.23, 0), bisel=0.02, seg=1)
    p.caja("Suelo", (1.99, 0.12, 1.99), mover(0, -0.06, 0), bisel=0.025, seg=2)
    for giro in range(4):
        m = mover(ry=90 * giro)
        # Banda de laton y remaches en el canto, y tornillos hundidos arriba.
        p.caja("Laton", (1.96, 0.05, 0.03), m @ mover(0, -0.145, -0.995), bisel=0)
        for x in (-0.75, -0.25, 0.25, 0.75):
            remache(p, x, -0.27, -1.0, m, 0.035)
        p.torno("Laton", [(0.05, -0.004), (0.045, 0.003)], m @ mover(-0.86, 0, -0.86), lados=8)
    return p


def barandilla():
    """Tramo de 2 m; origen en la base. Dos tramos comparten el aspecto del poste."""
    p = Pieza("barandilla")
    for s in (-1, 1):
        p.torno("Petroleo", [(0.045, 0), (0.045, 0.92)], mover(s * 0.90, 0, 0), lados=10, tapas="")
        p.torno("Laton", [(0.10, 0), (0.10, 0.035), (0.06, 0.05)], mover(s * 0.90, 0, 0), lados=10)
        p.bola("Petroleo", 0.075, mover(s * 0.90, 0.95, 0), lados=10, aros=6)
    p.tubo("Laton", [(-1.0, 0.92, 0), (1.0, 0.92, 0)], 0.05, lados=10, tapas=True)
    p.tubo("Metal", [(-0.9, 0.52, 0), (0.9, 0.52, 0)], 0.032, lados=8)
    p.caja("Petroleo", (1.8, 0.14, 0.03), mover(0, 0.12, 0), bisel=0.01, seg=1)
    return p


def brida(p, m):
    """Aro en el extremo de un tubo que avanza hacia +y."""
    p.torno("Laton", [(0.20, 0), (0.262, 0), (0.262, 0.07), (0.20, 0.08)], m, lados=16, tapas="a")
    for i in range(6):
        a = math.tau * i / 6
        p.torno("Petroleo", [(0.022, 0), (0.022, 0.018)], m @ mover(0.232 * math.cos(a), 0.072, 0.232 * math.sin(a)), lados=6)


def tuberia_recta():
    """Tubo de 0,4 m de diametro y 2 m de largo, del origen a +x."""
    p = Pieza("tuberia_recta")
    p.tubo("Chapa", [(0.02, 0, 0), (1.98, 0, 0)], 0.20, lados=16)
    brida(p, mover(0, 0, 0, rz=-90))
    brida(p, mover(2.0, 0, 0, rz=90))
    p.torno("Naranja", [(0.20, 0.93), (0.212, 0.935), (0.212, 1.065), (0.20, 1.07)], mover(rz=-90), lados=16, tapas="")
    return p


def tuberia_codo():
    """Entra por el origen hacia +x y sale en (0.5, 0.5, 0) hacia +y."""
    p = Pieza("tuberia_codo")
    r = 0.42
    puntos = [(0.02, 0, 0)] + [(0.08 + r * math.sin(a), r - r * math.cos(a), 0)
                               for a in (math.radians(g) for g in (0, 15, 30, 45, 60, 75, 90))] + [(0.5, 0.48, 0)]
    p.tubo("Chapa", puntos, 0.20, lados=16)
    brida(p, mover(0, 0, 0, rz=-90))
    brida(p, mover(0.5, 0.5, 0, rz=180))
    return p


def engranaje():
    """1,6 m de diametro. Origen en el centro; gira sobre su eje z."""
    p = Pieza("engranaje")
    dientes, contorno = 10, []
    for i in range(dientes):
        for giro, radio in ((-0.30, 0.62), (-0.17, 0.80), (0.17, 0.80), (0.30, 0.62)):
            a = math.tau * (i + giro) / dientes
            contorno.append((radio * math.cos(a), radio * math.sin(a)))
    p.placa("Laton", contorno, 0.18, bisel=0.025, trasera_visible=True)
    p.torno("Petroleo", [(0.47, 0), (0.45, 0.02)], mover(0, 0, -0.085, rx=-90), lados=20)
    for i in range(5):
        p.caja("Laton", (0.13, 0.40, 0.05), mover(rz=72 * i) @ mover(0, 0.27, -0.10), bisel=0.015, seg=1)
    p.torno("Naranja", [(0.17, 0), (0.17, 0.07), (0.14, 0.10)], mover(0, 0, -0.085, rx=-90), lados=14)
    p.torno("Petroleo", [(0.06, 0), (0.06, 0.03)], mover(0, 0, -0.18, rx=-90), lados=6)
    return p


def caja_juguetes():
    """Caja de 1,2 x 0,9 x 0,9 m con una estrella delante."""
    p = Pieza("caja_juguetes")
    p.caja("ChapaClara", (1.10, 0.62, 0.80), mover(0, 0.35, 0), bisel=0.03, seg=1)
    p.caja("Petroleo", (1.16, 0.09, 0.88), mover(0, 0.045, 0), bisel=0.02, seg=1)
    # Tapa abombada.
    perfil = [(-0.45, 0.0), (-0.45, 0.10), (-0.38, 0.18), (-0.22, 0.235), (0.0, 0.25), (0.22, 0.235), (0.38, 0.18),
              (0.45, 0.10), (0.45, 0.0)]
    p.placa("Naranja", perfil[::-1], 1.2, mover(0, 0.65, 0, ry=90), bisel=0.02, trasera_visible=True)
    for x in (-0.40, 0.40):
        p.placa("Laton", [(a * 1.03, b * 1.05 - 0.002) for a, b in perfil[::-1]], 0.09, mover(x, 0.65, 0, ry=90), bisel=0,
                trasera_visible=True)
        p.caja("Laton", (0.09, 0.62, 0.84), mover(x, 0.34, 0), bisel=0.008, seg=1)
    p.caja("Laton", (0.17, 0.16, 0.05), mover(0, 0.66, -0.455), bisel=0.015, seg=1)
    p.torno("Oscuro", [(0.026, 0), (0.026, 0.01)], mover(0, 0.665, -0.478, rx=-90), lados=8)
    estrella = [((0.17 if i % 2 == 0 else 0.078) * math.cos(math.radians(90 + 36 * i)),
                 (0.17 if i % 2 == 0 else 0.078) * math.sin(math.radians(90 + 36 * i))) for i in range(10)]
    p.placa("Crema", estrella, 0.05, mover(0, 0.33, -0.41), bisel=0.01)
    return p


def bidon():
    """0,7 m de diametro y 0,95 m de alto."""
    p = Pieza("bidon")
    perfil = [(0.31, 0.0), (0.34, 0.015), (0.34, 0.05), (0.32, 0.07), (0.32, 0.29), (0.35, 0.31), (0.35, 0.35),
              (0.32, 0.37), (0.32, 0.58), (0.35, 0.60), (0.35, 0.64), (0.32, 0.66), (0.32, 0.88), (0.34, 0.90),
              (0.34, 0.935), (0.31, 0.95), (0.295, 0.92)]
    p.torno(["Petroleo"] * 3 + ["Chapa"] * 4 + ["Crema"] * 4 + ["Chapa"] * 1 + ["Petroleo"] * 4, perfil, lados=18)
    p.torno("Laton", [(0.06, 0.92), (0.06, 0.95), (0.045, 0.955)], mover(0.15, 0, 0), lados=10)
    # Gota pintada en la franja clara.
    gota = [(0.0, 0.085), (-0.03, 0.03), (-0.048, -0.01), (-0.045, -0.045), (-0.02, -0.068), (0.02, -0.068),
            (0.045, -0.045), (0.048, -0.01), (0.03, 0.03)]
    p.placa("Naranja", gota, 0.02, mover(0, 0.475, -0.322), bisel=0)
    return p


def cartel_senal():
    """Placa de 1,4 x 0,8 m con flecha a su derecha. Origen en el centro de la cara trasera."""
    p = Pieza("cartel_senal")
    p.placa("Petroleo", rectangulo(1.4, 0.8, 0.14, 4), 0.06, mover(0, 0, -0.03), bisel=0.015, trasera_visible=True)
    p.placa("Crema", rectangulo(1.26, 0.66, 0.09, 4), 0.03, mover(0, 0, -0.068), bisel=0.008)
    flecha = [(0.44, 0.0), (0.10, 0.25), (0.10, 0.10), (-0.42, 0.10), (-0.42, -0.10), (0.10, -0.10), (0.10, -0.25)]
    p.placa("Naranja", flecha, 0.035, mover(0, 0, -0.095), bisel=0.01)
    for x in (-0.55, 0.55):
        for y in (-0.25, 0.25):
            remache(p, x, y, -0.083, radio=0.03)
    return p


def foco():
    """Aplique de pared. Origen en la pared; la bombilla queda en (0, -0.12, -0.55)."""
    p = Pieza("foco")
    p.torno("Laton", [(0.13, 0), (0.13, 0.03), (0.10, 0.05)], mover(rx=-90), lados=14)
    arco = [(0, 0.0, -0.03), (0, 0.02, -0.15), (0, 0.11, -0.28), (0, 0.17, -0.42), (0, 0.14, -0.53), (0, 0.07, -0.55)]
    p.tubo("Petroleo", arco, 0.032, lados=8)
    # Pantalla: cara exterior naranja y, con el mismo contorno, la interior crema.
    fuera = [(0.05, 0.09), (0.085, 0.07), (0.10, 0.0), (0.20, -0.08), (0.27, -0.17), (0.275, -0.20), (0.25, -0.20)]
    dentro = [(0.18, -0.08), (0.08, -0.01)]
    p.torno(["Laton", "Laton", "Naranja", "Naranja", "Naranja", "Naranja", "Crema", "Crema"], fuera + dentro,
            mover(0, 0, -0.55), lados=18, tapas="ab")
    p.bola("LuzCalida", 0.095, mover(0, -0.115, -0.55), lados=12, aros=7)
    return p


piezas = [panel("panel_pared", 3.0), panel("panel_pared_bajo", 2.0), bloque_suelo(), barandilla(), tuberia_recta(),
          tuberia_codo(), engranaje(), caja_juguetes(), bidon(), cartel_senal(), foco()]
for pieza in piezas:
    exportar(pieza.nombre, [pieza], LIMITE)
