"""Build every product as a low-poly, UV-mapped mesh and export to assets/models/products/<id>.glb.

Run:  ~/.local/opt/blender-4.5.17-linux-x64/blender -b --factory-startup --python tools/blender_products.py

Coordinates (Blender): Z up, origin at the centre of the base. Shelves face the aisle along
Godot ±X = Blender ±X, so the main artwork goes on the ±X sides.
Textures come from tools/gen_labels.py: rows 0..383 are artwork, rows 384..511 are 8 swatches.
"""
import math
import os

import bmesh
import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
TEX = os.path.join(ROOT, "assets", "models", "products", "tex")
OUT = os.path.join(ROOT, "assets", "models", "products")
BODY, BAND, METAL, CAP, WHITE, DARK, CARD, GLASS = range(8)
SEGS = 20


def px(x, y):
    return (x / 512.0, 1.0 - y / 512.0)


def sw(k):
    return ((k + 0.5) / 8.0, 0.125)


class Builder:
    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def face(self, pts, uvs, outward=None):
        """pts: list of 3-tuples. If `outward` (a point inside the solid) is given, flip so the
        normal points away from it."""
        if outward is not None:
            c = [sum(p[i] for p in pts) / len(pts) for i in range(3)]
            a = [pts[1][i] - pts[0][i] for i in range(3)]
            b = [pts[2][i] - pts[0][i] for i in range(3)]
            n = (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
            d = [c[i] - outward[i] for i in range(3)]
            if sum(n[i] * d[i] for i in range(3)) < 0:
                pts = list(reversed(pts))
                uvs = list(reversed(uvs))
        verts = [self.bm.verts.new(p) for p in pts]
        f = self.bm.faces.new(verts)
        for loop, uv in zip(f.loops, uvs):
            loop[self.uv].uv = uv
        return f

    def lathe(self, profile, regions, label=None, copies=None, segs=SEGS):
        """profile: [(r, z)], bottom to top. regions[i] is for the band between point i and i+1:
        ('sw', k) or 'label'. label = (za, zb, x0, x1): z-range mapped to label rows 383..0 and
        the label columns used per copy. Caps are added automatically where r > 0 at the ends."""
        za, zb, lx0, lx1 = label if label else (0, 1, 0, 512)
        if label and copies is None:
            circ = 2 * math.pi * max(r for r, _ in profile)
            copy_aspect = (lx1 - lx0) / 384.0
            copies = max(1, round(circ / (copy_aspect * (zb - za))))
        for i in range(len(profile) - 1):
            (r0, z0), (r1, z1) = profile[i], profile[i + 1]
            reg = regions[i]
            for j in range(segs):
                a0, a1 = 2 * math.pi * j / segs, 2 * math.pi * (j + 1) / segs
                p = [(r0 * math.cos(a0), r0 * math.sin(a0), z0), (r0 * math.cos(a1), r0 * math.sin(a1), z0),
                     (r1 * math.cos(a1), r1 * math.sin(a1), z1), (r1 * math.cos(a0), r1 * math.sin(a0), z1)]
                if reg == "label":
                    def uvat(frac, z):
                        t = frac * copies
                        t -= math.floor(t) if t < copies else copies - 1
                        x = lx0 + (lx1 - lx0) * t
                        y = 383.0 * (zb - z) / (zb - za)
                        return px(x, min(max(y, 0.5), 383.0))
                    f0, f1 = j / segs, (j + 1) / segs
                    # avoid wrap inside one quad: compute both ends from the same copy
                    t0 = f0 * copies
                    k = math.floor(t0 + 1e-6)
                    u0 = lx0 + (lx1 - lx0) * (t0 - k)
                    u1 = lx0 + (lx1 - lx0) * (f1 * copies - k)
                    y0 = 383.0 * (zb - z0) / (zb - za)
                    y1 = 383.0 * (zb - z1) / (zb - za)
                    uvs = [px(u0, y0), px(u1, y0), px(u1, y1), px(u0, y1)]
                else:
                    uvs = [sw(reg[1])] * 4
                if r0 < 1e-6:
                    pts, uv = [p[0], p[2], p[3]], [uvs[0], uvs[2], uvs[3]]
                elif r1 < 1e-6:
                    pts, uv = [p[0], p[1], p[2]], uvs[:3]
                else:
                    pts, uv = p, uvs
                self.face(pts, uv, outward=(0, 0, (z0 + z1) / 2))

    def disc(self, r, z, k, up=True):
        pts = [(r * math.cos(2 * math.pi * j / SEGS), r * math.sin(2 * math.pi * j / SEGS), z) for j in range(SEGS)]
        self.face(pts, [sw(k)] * SEGS, outward=(0, 0, z - (1 if up else -1)))

    def box(self, size, center, faces):
        """faces: dict over '+x','-x','+y','-y','+z','-z' -> ('sw', k) or ('rect', x0, y0, x1, y1, rot)
        rect maps the face's (right, up) to the pixel rect. rot=True on top faces uses right=+Y."""
        sx, sy, sz = (s / 2 for s in size)
        cx, cy, cz = center
        defs = {
            "+x": ((cx + sx, cy, cz), (0, 1, 0), (0, 0, 1), sy, sz),
            "-x": ((cx - sx, cy, cz), (0, -1, 0), (0, 0, 1), sy, sz),
            "+y": ((cx, cy + sy, cz), (-1, 0, 0), (0, 0, 1), sx, sz),
            "-y": ((cx, cy - sy, cz), (1, 0, 0), (0, 0, 1), sx, sz),
            "+z": ((cx, cy, cz + sz), (0, 1, 0), (-1, 0, 0), sy, sx),
            "-z": ((cx, cy, cz - sz), (1, 0, 0), (0, 1, 0), sx, sy),
        }
        for key, (c, r, u, hr, hu) in defs.items():
            spec = faces.get(key, ("sw", BODY))
            pts = []
            for a, b in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
                pts.append(tuple(c[i] + r[i] * hr * a + u[i] * hu * b for i in range(3)))
            if spec[0] == "rect":
                x0, y0, x1, y1 = spec[1:5]
                uvs = [px(x0, y1), px(x1, y1), px(x1, y0), px(x0, y0)]
            else:
                uvs = [sw(spec[1])] * 4
            self.face(pts, uvs, outward=center)

    def finish(self, name):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-6)
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for p in me.polygons:
            p.use_smooth = True
        return me


def material(pid, rough, metal=0.0):
    m = bpy.data.materials.new(pid)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    img = bpy.data.images.load(os.path.join(TEX, pid + ".png"))
    tex = m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    return m


# ------------------------------------------------------------------------------ shapes

def can(b):
    prof = [(0.0, 0.0), (0.03, 0.0), (0.035, 0.005), (0.035, 0.105), (0.0325, 0.11), (0.029, 0.11), (0.029, 0.106), (0.0, 0.106)]
    regs = [("sw", METAL), ("sw", METAL), "label", ("sw", METAL), ("sw", METAL), ("sw", METAL), ("sw", METAL)]
    b.lathe(prof, regs, label=(0.005, 0.105, 0, 256))


def bottle(b):
    prof = [(0.0, 0.0), (0.032, 0.0), (0.035, 0.006), (0.035, 0.04), (0.035, 0.14), (0.035, 0.17), (0.03, 0.198),
            (0.017, 0.214), (0.013, 0.226), (0.013, 0.236), (0.015, 0.237), (0.015, 0.26), (0.0, 0.26)]
    regs = [("sw", GLASS)] * 3 + ["label"] + [("sw", GLASS)] * 5 + [("sw", CAP)] * 3
    b.lathe(prof, regs, label=(0.04, 0.14, 0, 256))


def canister(b):
    prof = [(0.0, 0.0), (0.04, 0.0), (0.04, 0.14), (0.037, 0.14), (0.037, 0.143), (0.0, 0.143)]
    regs = [("sw", DARK), "label", ("sw", METAL), ("sw", METAL), ("sw", METAL)]
    b.lathe(prof, regs, label=(0.0, 0.14, 0, 256))


def jar(b):
    prof = [(0.0, 0.0), (0.042, 0.0), (0.045, 0.006), (0.045, 0.012), (0.045, 0.086), (0.045, 0.092), (0.038, 0.1),
            (0.041, 0.1), (0.041, 0.12), (0.0, 0.12)]
    regs = [("sw", GLASS), ("sw", GLASS), ("sw", GLASS), "label", ("sw", GLASS), ("sw", GLASS), ("sw", CAP), ("sw", CAP), ("sw", CAP)]
    b.lathe(prof, regs, label=(0.012, 0.086, 0, 256))


def carton(b):
    w, h = 0.09, 0.17
    walls = {"+x": ("rect", 0, 0, 128, 224), "+y": ("rect", 128, 0, 256, 224),
             "-x": ("rect", 256, 0, 384, 224), "-y": ("rect", 384, 0, 512, 224), "+z": ("sw", BODY), "-z": ("sw", DARK)}
    b.box((w, w, h), (0, 0, h / 2), walls)
    ridge = 0.205
    inside = (0, 0, 0.18)
    for s in (1, -1):  # sloped roofs facing ±X
        b.face([(s * w / 2, -w / 2, h), (s * w / 2, w / 2, h), (0, w / 2, ridge), (0, -w / 2, ridge)], [sw(BAND)] * 4, outward=inside)
        b.face([(-w / 2, s * w / 2, h), (w / 2, s * w / 2, h), (0, s * w / 2, ridge)], [sw(BODY)] * 3, outward=inside)
    b.box((0.006, w, 0.016), (0, 0, ridge + 0.006), {})


def cereal_box(b):
    b.box((0.07, 0.19, 0.28), (0, 0, 0.14), {"+x": ("rect", 0, 0, 264, 384), "-x": ("rect", 0, 0, 264, 384),
                                             "+y": ("sw", BAND), "-y": ("sw", BAND), "+z": ("sw", BODY), "-z": ("sw", BODY)})


def smallbox(b):
    # 10 x 14 x 5 cm; top shows the whole label, the aisle-facing sides show the brand strip.
    strip = ("rect", 0, 0, 512, 200)
    b.box((0.1, 0.14, 0.05), (0, 0, 0.025), {"+z": ("rect", 0, 0, 512, 384), "+x": strip, "-x": strip,
                                             "+y": ("sw", BAND), "-y": ("sw", BAND), "-z": ("sw", BODY)})


def eggbox(b):
    b.box((0.11, 0.3, 0.06), (0, 0, 0.03), {"+z": ("rect", 0, 0, 512, 190), "+x": ("rect", 0, 190, 512, 310),
                                            "-x": ("rect", 0, 190, 512, 310), "+y": ("sw", BODY), "-y": ("sw", BODY), "-z": ("sw", BODY)})


def tray(b):
    # Foam tray, three wet lumps of liver, a butcher's sticker.
    b.box((0.16, 0.22, 0.018), (0, 0, 0.009), {k: ("sw", GLASS) for k in ["+x", "-x", "+y", "-y", "+z", "-z"]})
    for (cx, cy, rx, ry, rz) in [(-0.02, -0.04, 0.05, 0.06, 0.022), (0.025, 0.035, 0.045, 0.055, 0.02), (-0.015, 0.06, 0.035, 0.03, 0.016)]:
        rings, segs = 5, 12
        for i in range(rings):
            for j in range(segs):
                def pt(ii, jj):
                    th = (math.pi / 2) * ii / rings
                    ph = 2 * math.pi * jj / segs
                    return (cx + rx * math.cos(th) * math.cos(ph), cy + ry * math.cos(th) * math.sin(ph), 0.018 + rz * math.sin(th))
                ps = [pt(i, j), pt(i, j + 1), pt(i + 1, j + 1), pt(i + 1, j)]
                uvs = [px(256 + (p[0] + 0.08) / 0.16 * 255, (p[1] + 0.11) / 0.22 * 383) for p in ps]
                if i == rings - 1:
                    ps, uvs = ps[:3], uvs[:3]
                b.face(ps, uvs, outward=(cx, cy, 0.0))
    b.face([(0.015, -0.075, 0.041), (0.015, -0.005, 0.044), (0.065, -0.005, 0.044), (0.065, -0.075, 0.041)],
           [px(0, 190), px(256, 190), px(256, 0), px(0, 0)], outward=(0.04, -0.04, 0.0))


def loaf(b):
    # Cross-section in XZ: straight sides up to 7 cm, then a domed top. Extruded along Y.
    w, h, side, L = 0.12, 0.11, 0.07, 0.26
    sec = [(-w / 2, 0.0), (w / 2, 0.0), (w / 2, side)]
    for k in range(1, 8):
        a = math.pi * k / 8
        sec.append((w / 2 * math.cos(a), side + (h - side) * math.sin(a)))
    sec += [(-w / 2, side)]
    n = len(sec)
    inside = (0, 0, 0.05)
    for i in range(n):
        (x0, z0), (x1, z1) = sec[i], sec[(i + 1) % n]
        pts = [(x0, -L / 2, z0), (x1, -L / 2, z1), (x1, L / 2, z1), (x0, L / 2, z0)]
        if i == 1:  # +X side panel (seen from +X, right = +Y)
            uvs = [px(0, 215), px(0, 0), px(512, 0), px(512, 215)]
        elif i == n - 1:  # -X side panel (seen from -X, right = -Y)
            uvs = [px(512, 0), px(512, 215), px(0, 215), px(0, 0)]
        else:
            uvs = [sw(BODY)] * 4
        b.face(pts, uvs, outward=inside)
    for y in (-L / 2, L / 2):
        b.face([(x, y, z) for x, z in sec], [sw(BAND)] * n, outward=(0, 0, 0.05))
    b.box((0.03, 0.03, 0.012), (0, L / 2 + 0.012, 0.06), {k: ("sw", CAP) for k in ["+x", "-x", "+y", "-y", "+z", "-z"]})


PRODUCTS = {
    "milk": (carton, 0.75, 0.0), "bread": (loaf, 0.5, 0.0), "peaches": (can, 0.4, 0.35),
    "red_soda": (can, 0.3, 0.45), "tomato_juice": (bottle, 0.2, 0.0), "cherry_cola": (bottle, 0.18, 0.0),
    "water": (bottle, 0.15, 0.0), "cereal": (cereal_box, 0.75, 0.0), "candles": (smallbox, 0.8, 0.0),
    "salt": (canister, 0.65, 0.0), "matches": (smallbox, 0.85, 0.0), "liver": (tray, 0.25, 0.0),
    "bone_broth": (jar, 0.2, 0.0), "eggs": (eggbox, 0.9, 0.0),
}


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for pid, (fn, rough, metal) in PRODUCTS.items():
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o)
        b = Builder()
        fn(b)
        me = b.finish(pid)
        me.materials.append(material(pid, rough, metal))
        ob = bpy.data.objects.new(pid, me)
        bpy.context.scene.collection.objects.link(ob)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        me.set_sharp_from_angle(angle=math.radians(40))
        out = os.path.join(OUT, pid + ".glb")
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True,
                                  export_yup=True, export_image_format="AUTO")
        print("exported", pid, len(me.polygons), "faces")


main()
