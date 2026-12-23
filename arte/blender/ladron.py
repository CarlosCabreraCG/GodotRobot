"""Ladron, 1,8 m. Equipo cubre gorro, jersey, mangas y parche del saco."""
import math
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from comun import Pieza, exportar, mover, rectangulo, suela  # noqa: E402

CUELLO = 1.17
SACO = mover(0, 0.86, 0.31, rx=6)
# Centro del parche; su frente mira hacia atras.
PARCHE = SACO @ mover(0, -0.055, 0.20, ry=180)


def cuerpo():
    p = Pieza("Cuerpo", (0, 0.9, 0))
    a = (1, 1, 0.78)
    # Jersey de pera con dos franjas crema que siguen el mismo perfil.
    jersey = [(0.255, 0.56), (0.305, 0.60), (0.325, 0.68), (0.322, 0.76), (0.312, 0.84), (0.296, 0.92),
              (0.276, 1.00), (0.245, 1.08), (0.19, 1.15), (0.12, 1.18)]
    p.torno(["Crema" if i in (3, 5) else "Equipo" for i in range(1, len(jersey) - 2)], jersey[1:-1], mover(escala=a),
            lados=20, tapas="")
    # Pantalon y cinturon.
    p.torno("Pantalon", [(0.14, 0.42), (0.24, 0.45), (0.28, 0.52), (0.28, 0.57)], mover(escala=a), lados=16, tapas="a")
    p.torno("Oscuro", [(0.29, 0.555), (0.312, 0.565), (0.318, 0.615), (0.30, 0.625)], mover(escala=a), lados=16, tapas="")
    p.caja("Laton", (0.10, 0.075, 0.03), mover(0, 0.59, -0.248), bisel=0.012, seg=1)
    # Panuelo del cuello: tapa el giro de la cabeza.
    p.torno("Oscuro", [(0.16, 1.11), (0.205, 1.125), (0.215, 1.155), (0.19, 1.19), (0.12, 1.20)],
            mover(escala=(1, 1, 0.92)), lados=14, tapas="")
    # Saco a la espalda, atado arriba y con parche del equipo.
    s = SACO
    p.torno("Tela", [(0.10, -0.25), (0.19, -0.22), (0.235, -0.12), (0.235, 0.0), (0.195, 0.10), (0.12, 0.165),
                     (0.06, 0.195)], s @ mover(escala=(1.05, 1, 0.78)), lados=14, tapas="a")
    p.torno("Naranja", [(0.062, 0.185), (0.075, 0.195), (0.075, 0.212), (0.06, 0.22)],
            s @ mover(escala=(1.05, 1, 0.85)), lados=9, tapas="")
    p.torno("Tela", [(0.05, 0.21), (0.085, 0.255), (0.06, 0.262)], s @ mover(escala=(1.05, 1, 0.85)), lados=9)
    p.placa("Equipo", rectangulo(0.38, 0.35, 0.07, 3), 0.12, PARCHE @ mover(0, 0, 0.06), bisel=0.012)
    # Fondo oscuro: los simbolos contrastan igual con los cuatro colores.
    p.placa("Oscuro", rectangulo(0.325, 0.295, 0.05, 2), 0.012, PARCHE @ mover(0, 0, -0.004), bisel=0)
    # Correa cruzada sobre el pecho.
    correa = []
    for i in range(14):
        ang = math.tau * i / 14
        yb = 0.90 + 0.19 * math.cos(ang - math.radians(20))
        r = next(r1 + (r2 - r1) * (yb - y1) / (y2 - y1) for (r1, y1), (r2, y2) in zip(jersey, jersey[1:]) if y1 <= yb <= y2)
        correa.append(((r + 0.006) * math.cos(ang), yb, (r + 0.006) * math.sin(ang) * 0.78))
    p.tubo("Oscuro", correa, 0.024, lados=4, cerrado=True)
    return p


def simbolo(numero, contorno):
    """Relieve sobre el parche. El contorno se escribe como se ve desde detras del ladron."""
    p = Pieza("Simbolo%d" % numero, PARCHE.translation, CUERPO)
    p.placa("Crema", [(-x, y) for x, y in reversed(contorno)], 0.03, PARCHE @ mover(0, 0, -0.022), bisel=0.006)
    return p


def estrella():
    return [((0.142 if i % 2 == 0 else 0.066) * math.cos(math.radians(90 + 36 * i)),
             (0.142 if i % 2 == 0 else 0.066) * math.sin(math.radians(90 + 36 * i)) - 0.008) for i in range(10)]


def rayo():
    return [(0.045, 0.135), (-0.095, -0.025), (-0.012, -0.025), (-0.05, -0.135), (0.095, 0.035), (0.012, 0.035)]


def trebol():
    """Tres hojas redondas y un tallo ancho."""
    puntos = [(-0.042, -0.135), (0.042, -0.135), (0.018, -0.045)]
    for cx, cy, inicio in ((0.073, -0.022, -120), (0.0, 0.073, -30), (-0.073, -0.022, 60)):
        puntos += [(cx + 0.063 * math.cos(math.radians(inicio + 40 * i)),
                    cy + 0.063 * math.sin(math.radians(inicio + 40 * i))) for i in range(7)]
    return puntos + [(-0.018, -0.045)]


def corona():
    return [(-0.11, -0.11), (0.11, -0.11), (0.14, 0.085), (0.065, 0.0), (0.0, 0.13), (-0.065, 0.0), (-0.14, 0.085)]


def cabeza():
    p = Pieza("Cabeza", (0, CUELLO, 0))
    y = 1.40
    forma = mover(0, y, 0, escala=(1.0, 0.93, 0.95))
    p.bola("Piel", 0.27, forma, lados=18, aros=7, desde=-90, hasta=30)
    # Antifaz: una banda que rodea la cabeza, con dos puntas atras.
    p.torno("Oscuro", [(0.262, -0.045), (0.283, -0.03), (0.286, 0.045), (0.266, 0.075)],
            mover(0, y + 0.012, 0, escala=(1, 1, 0.95)), lados=18, tapas="")
    p.bola("Oscuro", 0.034, mover(0, y + 0.02, 0.275), lados=6, aros=4)
    for s in (-1, 1):
        p.caja("Oscuro", (0.045, 0.15, 0.018), mover(s * 0.035, y - 0.045, 0.285, rz=s * 20, rx=-8), bisel=0)
        # Ojos: blanco grande, pupila hacia dentro y ceja picara.
        b = mover(s * 0.098, y + 0.022, -0.247, ry=-s * 21)
        p.torno("Crema", [(0.062, 0), (0.054, 0.016), (0, 0.026)], b @ mover(rx=-90, escala=(1, 1, 1.05)), lados=14)
        p.torno("Oscuro", [(0.027, 0), (0.020, 0.010), (0, 0.012)],
                b @ mover(-s * 0.010, -0.004, -0.019, rx=-90), lados=10)
        # Parpados del antifaz: uno a medio cerrar y el otro con la ceja levantada.
        p.caja("Oscuro", (0.14, 0.05, 0.03), b @ mover(0, 0.050 if s < 0 else 0.066, -0.014, rz=4 if s < 0 else -9), bisel=0.012, seg=1)
        # Orejas.
        p.bola("Piel", 0.055, mover(s * 0.268, y - 0.06, 0.0, escala=(0.6, 1, 0.8)), lados=8, aros=5)
    # Nariz de boton y sonrisa ladeada.
    p.bola("Piel", 0.062, mover(0, y - 0.052, -0.283, escala=(1.1, 0.9, 0.9)), lados=11, aros=6)
    boca = []
    for i in range(7):
        t = i / 6
        x = -0.075 + 0.17 * t
        yb = y - 0.150 + 0.05 * (t - 0.35) ** 2 * 3.2
        z = -0.95 * math.sqrt(max(0.27 ** 2 - x ** 2 - ((yb - y) / 0.93) ** 2, 0)) - 0.002
        boca.append((x, yb, z))
    p.tubo("Oscuro", boca, [0.007, 0.011, 0.012, 0.012, 0.012, 0.011, 0.007], lados=4)
    # Gorro de lana: vuelta gruesa pegada a la cabeza y copa caida hacia atras.
    p.torno("Equipo", [(0.265, 1.468), (0.292, 1.478), (0.297, 1.52), (0.290, 1.560), (0.24, 1.574)],
            mover(escala=(1, 1, 0.97)), lados=18, tapas="")
    copa = [(0.268, 1.56, 0.0), (0.268, 1.61, 0.004), (0.246, 1.665, 0.016), (0.195, 1.715, 0.036), (0.12, 1.748, 0.06),
            (0.05, 1.76, 0.075)]
    p.tubo("Equipo", [(0, b, c) for a, b, c in copa], [a for a, b, c in copa], lados=18, tapas=True)
    p.bola("Crema", 0.055, mover(0, 1.745, 0.085), lados=8, aros=5)
    return p


def brazo(nombre, s):
    x, y = s * 0.335, 1.02
    p = Pieza(nombre, (x, y, 0))
    p.bola("Equipo", 0.092, mover(x, y, 0), lados=11, aros=3, desde=-10)
    p.tubo("Equipo", [(x, y, 0), (x + s * 0.028, y - 0.16, 0.012), (x + s * 0.045, y - 0.34, 0.0)],
           [0.090, 0.080, 0.076], lados=11)
    m = mover(x + s * 0.048, y - 0.36, 0, rz=s * 5)
    p.torno("Crema", [(0.075, -0.018), (0.088, -0.01), (0.088, 0.03), (0.070, 0.04)], m, lados=12, tapas="a")
    # Guante grande de cuatro bultos: palma, dedos juntos y pulgar.
    p.caja("Oscuro", (0.115, 0.15, 0.185), m @ mover(0, -0.09, 0), bisel=0.05, seg=2)
    p.caja("Oscuro", (0.10, 0.11, 0.17), m @ mover(-s * 0.014, -0.175, 0, rz=-s * 14), bisel=0.034, seg=1)
    p.caja("Oscuro", (0.066, 0.12, 0.066), m @ mover(-s * 0.055, -0.09, -0.075, rx=-22, rz=-s * 18), bisel=0.021, seg=1)
    return p


def pierna(nombre, s):
    x, y = s * 0.135, 0.52
    p = Pieza(nombre, (x, y, 0))
    p.torno("Pantalon", [(0.09, 0.14), (0.108, 0.16), (0.105, 0.36), (0.115, 0.50), (0.08, 0.57)],
            mover(x, 0, 0), lados=12, tapas="")
    p.caja("Oscuro", (0.205, 0.16, 0.34), mover(x + s * 0.01, 0.102, -0.05), bisel=0.068, seg=2, estrecha=(0.84, 0.72))
    suela(p, "Crema", 0.21, 0.345, 0.055, x + s * 0.01, -0.05, 0.095)
    return p


CUERPO = cuerpo()
exportar("ladron", [CUERPO, cabeza(), brazo("BrazoIzquierdo", -1), brazo("BrazoDerecho", 1),
                    pierna("PiernaIzquierda", -1), pierna("PiernaDerecha", 1)], 4000,
         [simbolo(1, estrella()), simbolo(2, rayo()), simbolo(3, trebol()), simbolo(4, corona())])
