"""Utiles comunes para modelar piezas y exportarlas a .glb.

Todas las medidas se escriben en ejes de Godot: x derecha, y arriba, -z frente.
La conversion a los ejes de Blender se hace al crear cada nodo.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

MODELOS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "modelos")

# nombre: (color sRGB, metal, rugosidad, emision)
MATERIALES = {
    "Pintura": ("FFFFFF", 0.0, 0.45, 0.0),
    "Luz": ("1AE5FF", 0.0, 0.3, 1.0),
    "Equipo": ("E6382E", 0.0, 0.7, 0.0),
    "Laton": ("D9A441", 0.25, 0.4, 0.0),
    "Oscuro": ("10242A", 0.0, 0.5, 0.0),
    "Petroleo": ("16323A", 0.0, 0.6, 0.0),
    "Metal": ("5F7F86", 0.2, 0.5, 0.0),
    "Chapa": ("3E7C7B", 0.0, 0.6, 0.0),
    "ChapaClara": ("4F8F8B", 0.0, 0.6, 0.0),
    "Crema": ("F2E3C2", 0.0, 0.65, 0.0),
    "Suelo": ("D3C29C", 0.0, 0.8, 0.0),
    "Naranja": ("F2762E", 0.0, 0.5, 0.0),
    "Piel": ("EDB98C", 0.0, 0.7, 0.0),
    "Pantalon": ("33606A", 0.0, 0.8, 0.0),
    "Tela": ("A8794A", 0.0, 0.9, 0.0),
    "LuzCalida": ("FFE2A0", 0.0, 0.4, 1.0),
}

# Godot (x, y, z) -> Blender (x, -z, y)
A_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def _lineal(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(nombre):
    if nombre in bpy.data.materials:
        return bpy.data.materials[nombre]
    codigo, metal, rugosidad, emision = MATERIALES[nombre]
    color = [_lineal(int(codigo[i:i + 2], 16) / 255.0) for i in (0, 2, 4)] + [1.0]
    m = bpy.data.materials.new(nombre)
    m.use_nodes = True
    m.use_backface_culling = True
    nodo = m.node_tree.nodes["Principled BSDF"]
    nodo.inputs["Base Color"].default_value = color
    nodo.inputs["Metallic"].default_value = metal
    nodo.inputs["Roughness"].default_value = rugosidad
    if emision:
        nodo.inputs["Emission Color"].default_value = color
        nodo.inputs["Emission Strength"].default_value = emision
    return m


def mover(x=0.0, y=0.0, z=0.0, rx=0.0, ry=0.0, rz=0.0, escala=(1, 1, 1)):
    """Matriz: escala, luego gira (grados, orden de Godot YXZ) y traslada."""
    r = (Matrix.Rotation(math.radians(ry), 4, "Y") @ Matrix.Rotation(math.radians(rx), 4, "X")
         @ Matrix.Rotation(math.radians(rz), 4, "Z"))
    return Matrix.Translation((x, y, z)) @ r @ Matrix.Diagonal((*escala, 1))


class Pieza:
    """Una malla rigida formada por varios volumenes con su material."""

    def __init__(self, nombre, origen=(0, 0, 0), padre=None):
        self.nombre, self.origen, self.padre = nombre, Vector(origen), padre
        self.bm = bmesh.new()
        self.materiales = []

    def _indice(self, mat):
        if mat not in self.materiales:
            self.materiales.append(mat)
        return self.materiales.index(mat)

    def _anadir(self, bm, mat, m, ocultas=None, por_cara=False):
        indice = 0 if por_cara else self._indice(mat)
        if m is not None:
            bm.transform(m)
        # Las tapas ocultas ayudan a orientar las caras y despues sobran.
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bm.calc_volume(signed=True) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        for cara in bm.faces:
            cara.smooth = True
            if not por_cara:
                cara.material_index = indice
        if ocultas:
            bmesh.ops.delete(bm, geom=ocultas, context="FACES_ONLY")
        temporal = bpy.data.meshes.new("t")
        bm.to_mesh(temporal)
        bm.free()
        self.bm.from_mesh(temporal)
        bpy.data.meshes.remove(temporal)

    def caja(self, mat, tam, m=None, bisel=0.02, seg=2, estrecha=(1.0, 1.0)):
        """Caja biselada centrada. `estrecha` escala la cara superior en x y z."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co = Vector((v.co.x * tam[0], v.co.y * tam[1], v.co.z * tam[2]))
            if v.co.y > 0:
                v.co.x *= estrecha[0]
                v.co.z *= estrecha[1]
        if bisel > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bisel, segments=seg,
                            profile=0.5, affect="EDGES", clamp_overlap=True)
        self._anadir(bm, mat, m)

    def torno(self, mat, perfil, m=None, lados=16, tapas="b"):
        """Revoluciona [(radio, y)...] alrededor de y. `mat` puede ser una lista, uno por tramo.
        `tapas`: "a" conserva la del primer punto y "b" la del ultimo."""
        lista = mat if isinstance(mat, list) else [mat] * (len(perfil) - 1)
        bm = bmesh.new()
        aros = []
        for r, y in perfil:
            if r <= 1e-6:
                aros.append([bm.verts.new((0, y, 0))])
            else:
                aros.append([bm.verts.new((r * math.cos(math.tau * i / lados), y,
                                           r * math.sin(math.tau * i / lados)))
                             for i in range(lados)])
        for a, b, material_tramo in zip(aros, aros[1:], lista):
            indice = self._indice(material_tramo)
            for i in range(lados):
                j = (i + 1) % lados
                if len(a) == 1:
                    cara = bm.faces.new((a[0], b[i], b[j]))
                elif len(b) == 1:
                    cara = bm.faces.new((a[i], a[j], b[0]))
                else:
                    cara = bm.faces.new((a[i], a[j], b[j], b[i]))
                cara.material_index = indice
        ocultas = []
        for aro, nombre, extremo in ((aros[0], "a", lista[0]), (aros[-1], "b", lista[-1])):
            if len(aro) > 1:
                cara = bm.faces.new(aro)
                cara.material_index = self._indice(extremo)
                if nombre not in tapas:
                    ocultas.append(cara)
        self._anadir(bm, mat, m, ocultas, True)

    def bola(self, mat, radio, m=None, lados=12, aros=8, desde=-90.0, hasta=90.0):
        """Esfera, o casquete entre dos latitudes."""
        perfil = []
        for i in range(aros + 1):
            a = math.radians(desde + (hasta - desde) * i / aros)
            perfil.append((max(radio * math.cos(a), 0.0), radio * math.sin(a)))
        self.torno(mat, perfil, m, lados)

    def tubo(self, mat, puntos, radio, m=None, lados=8, cerrado=False, tapas=False):
        """Tubo a lo largo de varios puntos. `radio` puede ser una lista."""
        bm = bmesh.new()
        puntos = [Vector(p) for p in puntos]
        n = len(puntos)
        radios = radio if isinstance(radio, (list, tuple)) else [radio] * n
        aros, normal = [], None
        for i, p in enumerate(puntos):
            if cerrado:
                t = puntos[(i + 1) % n] - puntos[i - 1]
            else:
                t = puntos[min(i + 1, n - 1)] - puntos[max(i - 1, 0)]
            t.normalize()
            if normal is None:
                base = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
                normal = base - t * base.dot(t)
            else:
                normal = normal - t * normal.dot(t)
            normal.normalize()
            otro = t.cross(normal)
            aros.append([bm.verts.new(p + (normal * math.cos(math.tau * k / lados)
                                           + otro * math.sin(math.tau * k / lados)) * radios[i])
                         for k in range(lados)])
        pares = list(zip(aros, aros[1:])) + ([(aros[-1], aros[0])] if cerrado else [])
        for a, b in pares:
            for k in range(lados):
                j = (k + 1) % lados
                bm.faces.new((a[k], a[j], b[j], b[k]))
        ocultas = []
        if not cerrado:
            ocultas = [bm.faces.new(aros[0]), bm.faces.new(aros[-1])]
        self._anadir(bm, mat, m, [] if tapas else ocultas)

    def placa(self, mat, contorno, fondo, m=None, bisel=0.01, seg=1, trasera_visible=False):
        """Extruye un contorno (x, y) en z; bisela solo la cara del frente (-z)."""
        bm = bmesh.new()
        atras = [bm.verts.new((x, y, fondo / 2)) for x, y in contorno]
        frente = [bm.verts.new((x, y, -fondo / 2)) for x, y in contorno]
        n = len(contorno)
        trasera = bm.faces.new(atras)
        cara = bm.faces.new(frente)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((atras[i], atras[j], frente[j], frente[i]))
        if bisel > 0:
            bmesh.ops.bevel(bm, geom=list(cara.edges), offset=bisel, segments=seg,
                            profile=0.5, affect="EDGES", clamp_overlap=True)
        self._anadir(bm, mat, m, [] if trasera_visible else [trasera])

    def seccion(self, mat, contornos, m=None):
        """Une contornos [(puntos, z)...] con el mismo numero de puntos y cierra los extremos."""
        bm = bmesh.new()
        aros = [[bm.verts.new((x, y, z)) for x, y in puntos] for puntos, z in contornos]
        n = len(aros[0])
        for a, b in zip(aros, aros[1:]):
            for i in range(n):
                j = (i + 1) % n
                bm.faces.new((a[i], a[j], b[j], b[i]))
        bm.faces.new(aros[0])
        bm.faces.new(aros[-1])
        self._anadir(bm, mat, m)

    def objeto(self, objetos):
        self.bm.transform(Matrix.Translation(-self.origen))
        self.bm.transform(A_BLENDER)
        for arista in self.bm.edges:
            if len(arista.link_faces) == 2:
                arista.smooth = arista.calc_face_angle(0.0) < math.radians(50)
        malla = bpy.data.meshes.new(self.nombre)
        self.bm.to_mesh(malla)
        self.bm.free()
        for nombre in self.materiales:
            malla.materials.append(material(nombre))
        obj = bpy.data.objects.new(self.nombre, malla)
        bpy.context.collection.objects.link(obj)
        mod = obj.modifiers.new("Normales", "WEIGHTED_NORMAL")
        mod.keep_sharp = True
        lugar = self.origen
        if self.padre:
            obj.parent = objetos[self.padre.nombre]
            lugar = self.origen - self.padre.origen
        obj.location = A_BLENDER @ lugar
        objetos[self.nombre] = obj
        malla.calc_loop_triangles()
        print("  %s: %d" % (self.nombre, len(malla.loop_triangles)))
        return len(malla.loop_triangles)


def rectangulo(ancho, alto, radio, seg=4):
    """Contorno de un rectangulo redondeado centrado."""
    puntos = []
    for cx, cy, inicio in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(seg + 1):
            a = math.radians(inicio + 90 * i / seg)
            puntos.append((cx * (ancho / 2 - radio) + radio * math.cos(a),
                           cy * (alto / 2 - radio) + radio * math.sin(a)))
    return puntos


def suela(pieza, mat, ancho, largo, alto, x, z, radio=0.08):
    """Suela de planta redondeada apoyada en el suelo."""
    pieza.placa(mat, rectangulo(ancho, largo, radio, 3), alto, mover(x, alto / 2, z, rx=90), bisel=0.008,
                trasera_visible=True)


def exportar(archivo, piezas, limite, alternativas=()):
    """Crea los nodos (los padres primero) y escribe modelos/<archivo>.glb.
    De las `alternativas` solo se ve una a la vez: cuenta la mayor."""
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    objetos, total = {}, 0
    for pieza in piezas:
        total += pieza.objeto(objetos)
    if alternativas:
        total += max([pieza.objeto(objetos) for pieza in alternativas])
    os.makedirs(MODELOS, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(MODELOS, archivo + ".glb"),
                              export_format="GLB", export_apply=True, export_yup=True,
                              export_texcoords=False, export_animations=False)
    print("MODELO %s: %d triangulos" % (archivo, total))
    if total > limite:
        print("ERROR: %s supera %d triangulos" % (archivo, limite))
        sys.exit(1)
