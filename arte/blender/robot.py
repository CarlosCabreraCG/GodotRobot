"""Robot de cuerda, 1,2 m. Las articulaciones coinciden con las que anima robot/visual_robot.gd."""
import math
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from comun import Pieza, exportar, mover, rectangulo, suela  # noqa: E402

CUELLO = 0.66


def cabeza():
    p = Pieza("Cabeza", (0, CUELLO, 0))
    # Cuello corto y caja de television con los bordes muy redondos.
    p.torno("Oscuro", [(0.115, 0.62), (0.115, 0.72)], lados=14, tapas="")
    p.seccion("Pintura", [(rectangulo(w, h, r, 5), z) for w, h, r, z in (
        (0.38, 0.25, 0.09, 0.230), (0.47, 0.335, 0.115, 0.212), (0.53, 0.39, 0.135, 0.155), (0.545, 0.40, 0.14, 0.02),
        (0.53, 0.388, 0.135, -0.13), (0.495, 0.352, 0.125, -0.205), (0.45, 0.303, 0.11, -0.229))], mover(0, 0.877, 0))
    # Pantalla oscura dentro del marco.
    p.placa("Oscuro", rectangulo(0.42, 0.265, 0.10, 4), 0.03, mover(0, 0.88, -0.222), bisel=0.008)
    for s in (-1, 1):
        # Aro de laton: los ojos se siguen viendo cuando estan apagados.
        p.torno("Laton", [(0.079, 0), (0.079, 0.012), (0.070, 0.018), (0.066, 0.012)],
                mover(s * 0.105, 0.895, -0.234, rx=-90, escala=(1, 1, 1.12)), lados=18, tapas="")
        # Mejillas.
        p.torno("Naranja", [(0.026, 0), (0.022, 0.008)],
                mover(s * 0.172, 0.805, -0.234, rx=-90, escala=(1.15, 1, 0.8)), lados=10)
        # Orejas de tornillo.
        p.torno("Laton", [(0.068, 0), (0.068, 0.022), (0.052, 0.036), (0, 0.04)],
                mover(s * 0.262, 0.88, 0.02, rz=-s * 90), lados=12)
        # Cejas levantadas por dentro: cara de ilusion.
        p.caja("Laton", (0.062, 0.017, 0.016), mover(s * 0.098, 0.9905, -0.236, rz=-s * 14), bisel=0.007, seg=1)
    # Sonrisa pequena.
    arco = [(0.042 * math.cos(math.radians(a)), 0.812 + 0.026 * math.sin(math.radians(a)), -0.238)
            for a in (200, 225, 250, 270, 290, 315, 340)]
    p.tubo("Crema", arco, 0.0075, lados=5)
    # Casquillo de la bombilla.
    p.torno("Laton", [(0.075, 1.055), (0.075, 1.078), (0.045, 1.088), (0.045, 1.112)], lados=14)
    return p


def ojo(nombre, s, padre):
    p = Pieza(nombre, (s * 0.105, 0.895, -0.24), padre)
    p.torno("Luz", [(0.068, 0), (0.060, 0.014), (0.036, 0.024), (0, 0.028)],
            mover(s * 0.105, 0.895, -0.234, rx=-90, escala=(1, 1, 1.12)), lados=16)
    # Brillo, siempre arriba a la izquierda de quien lo mira.
    p.torno("Crema", [(0.017, 0), (0.012, 0.006)], mover(s * 0.105 + 0.024, 0.926, -0.253, rx=-80), lados=8)
    return p


def bombilla(padre):
    p = Pieza("Bombilla", (0, 1.11, 0), padre)
    p.torno("Luz", [(0.028, 1.108), (0.034, 1.12), (0.050, 1.142), (0.052, 1.16), (0.040, 1.185),
                    (0.020, 1.197), (0, 1.2)], lados=14)
    return p


def torso():
    p = Pieza("Torso", (0, 0.47, 0))
    p.caja("Pintura", (0.47, 0.37, 0.36), mover(0, 0.462, 0), bisel=0.11, seg=3, estrecha=(0.88, 0.88))
    # Faldon oscuro: tapa el giro de las piernas.
    p.caja("Petroleo", (0.34, 0.10, 0.26), mover(0, 0.275, 0), bisel=0.03, seg=1)
    # Aro de laton bajo el cuello.
    p.torno("Laton", [(0.16, 0.625), (0.16, 0.655), (0.14, 0.668), (0.10, 0.668)], lados=16, tapas="")
    # Placa del pecho con manometro y dos remaches.
    p.placa("Crema", rectangulo(0.25, 0.17, 0.045, 2), 0.03, mover(0, 0.455, -0.177, rx=3), bisel=0.008)
    p.torno("Laton", [(0.056, 0), (0.056, 0.014), (0.043, 0.018)], mover(-0.045, 0.457, -0.191, rx=-87), lados=16, tapas="")
    p.torno("Oscuro", [(0.043, 0), (0.043, 0.0195)], mover(-0.045, 0.457, -0.191, rx=-87), lados=16)
    p.caja("Naranja", (0.012, 0.045, 0.006), mover(-0.037, 0.466, -0.2125, rz=-35), bisel=0)
    for y in (0.492, 0.425):
        p.torno("Naranja" if y > 0.45 else "Laton", [(0.022, 0), (0.022, 0.008), (0.014, 0.014)],
                mover(0.07, y, -0.191, rx=-87), lados=10)
    # Remaches de la espalda y asiento de la cuerda.
    for s in (-1, 1):
        for y in (0.36, 0.57):
            p.torno("Laton", [(0.018, 0), (0.012, 0.009)], mover(s * 0.13, y, 0.172, rx=92 if y < 0.4 else 78), lados=6)
    p.torno("Laton", [(0.07, 0), (0.07, 0.014), (0.05, 0.022)], mover(0, 0.50, 0.155, rx=90), lados=14)
    return p


def brazo(nombre, s):
    """Hombro en el origen; cae abierto hacia fuera para no rozar la cabeza al levantarse."""
    x, y = s * 0.262, 0.55
    p = Pieza(nombre, (x, y, 0))
    p.bola("Laton", 0.062, mover(x, y, 0), lados=11, aros=6)
    p.tubo("Oscuro", [(x + s * 0.01, y - 0.01, 0), (x + s * 0.045, y - 0.09, 0), (x + s * 0.06, y - 0.17, 0)],
           0.040, lados=10)
    m = mover(x + s * 0.064, y - 0.19, 0, rz=s * 6)
    # Puno y manopla con pulgar: redonda y torpe.
    p.torno("Laton", [(0.05, -0.012), (0.056, 0.0), (0.056, 0.018), (0.040, 0.026)], m, lados=12, tapas="a")
    p.caja("Pintura", (0.094, 0.125, 0.13), m @ mover(0, -0.066, 0), bisel=0.042, seg=2)
    p.caja("Pintura", (0.05, 0.08, 0.05), m @ mover(-s * 0.03, -0.052, -0.076, rx=-28), bisel=0.016, seg=1)
    return p


def pierna(nombre, s):
    x, y = s * 0.105, 0.27
    p = Pieza(nombre, (x, y, 0))
    p.torno("Oscuro", [(0.045, 0.10), (0.048, 0.27), (0.03, 0.30)], mover(x, 0, 0), lados=12, tapas="")
    p.torno("Laton", [(0.062, 0.115), (0.062, 0.137), (0.045, 0.145)], mover(x, 0, 0), lados=12, tapas="")
    # Bota grande, algo adelantada.
    p.caja("Pintura", (0.17, 0.125, 0.25), mover(x + s * 0.012, 0.082, -0.03), bisel=0.055, seg=2, estrecha=(0.86, 0.8))
    suela(p, "Petroleo", 0.172, 0.252, 0.05, x + s * 0.012, -0.03, 0.07)
    return p


def cuerda():
    """Llave de mariposa. Gira sobre su eje z."""
    p = Pieza("Cuerda", (0, 0.50, 0.17))
    p.torno("Laton", [(0.022, 0), (0.022, 0.075)], mover(0, 0.50, 0.165, rx=90), lados=10, tapas="")
    for s in (-1, 1):
        aro = [(s * 0.094 + 0.080 * math.cos(math.tau * i / 12), 0.50 + 0.074 * math.sin(math.tau * i / 12), 0.262)
               for i in range(12)]
        p.tubo("Laton", aro, 0.022, lados=5, cerrado=True)
    p.bola("Laton", 0.034, mover(0, 0.50, 0.262), lados=8, aros=5)
    return p


c = cabeza()
exportar("robot", [torso(), c, ojo("OjoIzquierdo", -1, c), ojo("OjoDerecho", 1, c), bombilla(c),
                   brazo("BrazoIzquierdo", -1), brazo("BrazoDerecho", 1),
                   pierna("PiernaIzquierda", -1), pierna("PiernaDerecha", 1), cuerda()], 4000)
