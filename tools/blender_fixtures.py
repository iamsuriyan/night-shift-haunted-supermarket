"""Build the store's fixtures as real, textured meshes and export them as GLB.

  blender -b --factory-startup --python tools/blender_fixtures.py

Outputs assets/models/fixtures/{gondola,checkout,troffer}.glb, all using
fixtures_atlas.png (tools/gen_fixture_tex.py). Geometry is written in *Godot* coordinates
(y up, metres) relative to each model's origin and converted on the way in, so the numbers
here line up with scenes/store/store.gd.

  gondola   one full shelving run: 0.9 m deep, 8.5 m long (Godot z), 1.9 m tall, origin at
            floor centre. Shelf tops at TIER_Y = 0.14 / 0.72 / 1.30, product faces at x = +-0.28.
  checkout  counter at origin (world -4.1, 0, 5.95): x -0.5..0.5, z -2.9..2.1, top 0.95.
            Belt, scanner window, bagging tray, register, card reader, lane sign.
  troffer   0.6 x 1.2 m recessed fluorescent panel, origin at its top (the ceiling).
            Material 1 is the lens, so the game can switch it off with its light.
"""
import math
from pathlib import Path

import bmesh
import bpy

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/models/fixtures"
ATLAS = OUT / "fixtures_atlas.png"
S = 1024.0

METAL = (0, 0, 512, 256)
PEG = (512, 0, 1024, 256)
PRICE = (0, 256, 1024, 320)
KICK = (0, 320, 512, 448)
LAMINATE = (512, 320, 1024, 576)
BELT = (0, 448, 512, 576)
GLASS = (0, 576, 256, 832)
STEEL = (256, 576, 512, 832)
DIFFUSER = (512, 576, 768, 832)
REGISTER = (768, 576, 1024, 832)
PLASTIC = (0, 832, 256, 1024)
SIGN = (256, 832, 1024, 1024)

# Decal sheet (decals.png, 1024x512): the trailing "d" marks the sheet.
D_AUTO = (0, 0, 256, 96, "d")
D_HOURS = (256, 0, 512, 128, "d")
D_COOLER = (512, 128, 768, 384, "d")
D_FROST = (768, 128, 1024, 384, "d")

SHELF_LEN = 8.5
TIERS = (0.14, 0.72, 1.30)
SECTIONS = 4


def v_add(a, b, s=1.0):
    return tuple(a[i] + b[i] * s for i in range(3))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def to_blender(p):
    return (p[0], -p[2], p[1])


class Mesh:
    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def quad(self, bl, br, tr, tl, region, mat=0, u0=0.0, u1=1.0, v0=0.0, v1=1.0):
        """Corners as seen from outside, counter-clockwise. (u0..u1, v0..v1) is the part of the
        region to use (for tiling), measured from the region's left / bottom."""
        x0, y0, x1, y1 = region[:4]
        sh = 512.0 if len(region) > 4 else S  # decal-sheet regions carry a 5th element
        def uv(fu, fv):
            return ((x0 + (x1 - x0) * fu) / S, 1.0 - (y1 - (y1 - y0) * fv) / sh)
        verts = [self.bm.verts.new(to_blender(p)) for p in (bl, br, tr, tl)]
        f = self.bm.faces.new(verts)
        f.material_index = mat
        for loop, c in zip(f.loops, [uv(u0, v0), uv(u1, v0), uv(u1, v1), uv(u0, v1)]):
            loop[self.uv].uv = c
        return f

    def plane(self, origin, right, up, w, h, region, mat=0, tile_u=None, tile_v=None, flip_u=False):
        """A rectangle from origin (its bottom-left corner seen from outside), tiled so one
        region spans tile_u metres across and tile_v metres up."""
        nu = max(1, math.ceil(w / tile_u - 1e-6)) if tile_u else 1
        nv = max(1, math.ceil(h / tile_v - 1e-6)) if tile_v else 1
        for i in range(nu):
            a = i * (tile_u if tile_u else w)
            b = min(w, (i + 1) * tile_u) if tile_u else w
            for j in range(nv):
                c = j * (tile_v if tile_v else h)
                d = min(h, (j + 1) * tile_v) if tile_v else h
                fu0 = 0.0
                fu1 = (b - a) / tile_u if tile_u else 1.0
                fv1 = (d - c) / tile_v if tile_v else 1.0
                if flip_u:
                    fu0, fu1 = 1.0, 1.0 - fu1
                p = v_add(v_add(origin, right, a), up, c)
                q = v_add(v_add(origin, right, b), up, c)
                r = v_add(v_add(origin, right, b), up, d)
                s = v_add(v_add(origin, right, a), up, d)
                self.quad(p, q, r, s, region, mat, fu0, fu1, 0.0, fv1)

    def box(self, lo, hi, faces, default=METAL, mat=0, tile=None, skip=()):
        """Axis-aligned box in Godot coords. faces: {'+x': region or (region, tile_u, tile_v)}."""
        x0, y0, z0 = lo
        x1, y1, z1 = hi
        spec = {
            "+x": ((x1, y0, z1), (0, 0, -1), (0, 1, 0), z1 - z0, y1 - y0),
            "-x": ((x0, y0, z0), (0, 0, 1), (0, 1, 0), z1 - z0, y1 - y0),
            "+z": ((x0, y0, z1), (1, 0, 0), (0, 1, 0), x1 - x0, y1 - y0),
            "-z": ((x1, y0, z0), (-1, 0, 0), (0, 1, 0), x1 - x0, y1 - y0),
            "+y": ((x0, y1, z1), (1, 0, 0), (0, 0, -1), x1 - x0, z1 - z0),
            "-y": ((x0, y0, z0), (1, 0, 0), (0, 0, 1), x1 - x0, z1 - z0),
        }
        for key, (o, r, u, w, h) in spec.items():
            if key in skip:
                continue
            f = faces.get(key, default)
            tu = tv = None
            if isinstance(f[0], tuple):
                f, tu, tv = f
            elif tile:
                tu = tv = tile
            self.plane(o, r, u, w, h, f, mat, tu, tv)

    def cylinder(self, a, b, radius, region, mat=0, n=12):
        """Capped cylinder between Godot points a and b (axis must be x or z)."""
        axis = tuple(b[i] - a[i] for i in range(3))
        length = math.sqrt(sum(c * c for c in axis))
        ax = tuple(c / length for c in axis)
        side = (0, 0, 1) if abs(ax[1]) > 0.9 else (0, 1, 0)
        other = cross(ax, side)
        ring = []
        for k in range(n):
            t = 2 * math.pi * k / n
            ring.append(tuple(side[i] * math.cos(t) * radius + other[i] * math.sin(t) * radius for i in range(3)))
        for k in range(n):
            p0, p1 = ring[k], ring[(k + 1) % n]
            fu0, fu1 = k / n, (k + 1) / n
            self.quad(v_add(a, p0), v_add(a, p1), v_add(b, p1), v_add(b, p0), region, mat, fu0, fu1, 0, 1)
        for end, sgn in ((a, -1), (b, 1)):
            vs = [self.bm.verts.new(to_blender(v_add(end, p))) for p in ring]
            if sgn < 0:
                vs.reverse()
            f = self.bm.faces.new(vs)
            f.material_index = mat
            for loop in f.loops:
                loop[self.uv].uv = ((region[0] + 8) / S, 1 - (region[1] + 8) / S)

    def finish(self, name, mats):
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def make_materials():
    img = bpy.data.images.load(str(ATLAS))
    img.pack()

    def mat(name, emit=0.0, rough=0.62):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        tex.interpolation = "Linear"
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rough
        if emit > 0:
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit
        return m

    decal_img = bpy.data.images.load(str(OUT / "decals.png"))
    decal_img.pack()
    dm = mat("decals")
    dm.node_tree.nodes["Image Texture"].image = decal_img
    glass = bpy.data.materials.new("glass")  # made transparent on import by the game
    glass.use_nodes = True
    glass.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.02, 0.03, 0.035, 1)
    glass.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.05
    return mat("fixtures"), mat("glow", emit=1.6, rough=0.3), dm, glass


# ---------------------------------------------------------------- gondola

def gondola(mats):
    m = Mesh()
    half = SHELF_LEN / 2
    seg = SHELF_LEN / SECTIONS
    # Base plinth with kick plates on both aisle faces.
    m.box((-0.45, 0.0, -half), (0.45, 0.11, half), {"+x": (KICK, 1.0, None), "-x": (KICK, 1.0, None)},
          default=METAL, skip=("-y",))
    # Spine: pegboard both sides, capped in painted metal.
    m.box((-0.05, 0.11, -half), (0.05, 1.9, half),
          {"+x": (PEG, seg / 2, 0.9), "-x": (PEG, seg / 2, 0.9)}, default=METAL, skip=("-y",))
    m.box((-0.07, 1.9, -half - 0.01), (0.07, 1.94, half + 0.01), {}, default=STEEL)
    # Uprights at every section boundary.
    for i in range(SECTIONS + 1):
        z = -half + i * seg
        z = max(-half + 0.025, min(half - 0.025, z))
        for sx in (-1, 1):
            lo = (min(sx * 0.05, sx * 0.09), 0.11, z - 0.025)
            hi = (max(sx * 0.05, sx * 0.09), 1.92, z + 0.025)
            m.box(lo, hi, {}, default=STEEL)
    # Shelves (the base deck is the first tier), each with a price-ticket channel.
    for ti, y in enumerate(TIERS):
        for sx in (-1, 1):
            xa, xb = sorted((sx * 0.05, sx * 0.47))
            m.box((xa, y - 0.03, -half), (xb, y, half), {"+y": (METAL, 1.2, 0.4)}, default=METAL)
            # Ticket channel: a lip proud of the shelf front, price tags on its face.
            fx = sx * 0.47
            fa, fb = sorted((fx, fx + sx * 0.02))
            face = "+x" if sx > 0 else "-x"
            m.box((fa, y - 0.045, -half), (fb, y + 0.012, half), {face: (PRICE, seg / 2, None)}, default=STEEL)
            # Brackets under the shelf at each upright (not under the floor-level deck).
            if ti > 0:
                for i in range(SECTIONS + 1):
                    z = max(-half + 0.04, min(half - 0.04, -half + i * seg))
                    ba, bb = sorted((sx * 0.09, sx * 0.4))
                    m.box((ba, y - 0.09, z - 0.006), (bb, y - 0.03, z + 0.006), {}, default=STEEL)
    # End panels.
    for sz in (-1, 1):
        za, zb = sorted((sz * half, sz * (half + 0.03)))
        face = "+z" if sz > 0 else "-z"
        m.box((-0.47, 0.0, za), (0.47, 1.94, zb), {face: (PEG, 0.94, 0.95)}, default=METAL)
    return m.finish("gondola", [mats[0]])


# ---------------------------------------------------------------- checkout

def checkout(mats):
    m = Mesh()
    top = 0.95
    zl, zh = -2.9, 2.1 # runs past the register to hold the monitor bank
    # Cabinet: laminate on every side, kick plate along the bottom of both long faces.
    m.box((-0.5, 0.1, zl), (0.5, top - 0.04, zh), {"+x": (LAMINATE, 0.9, 0.85), "-x": (LAMINATE, 0.9, 0.85),
          "+z": (LAMINATE, 0.9, 0.85), "-z": (LAMINATE, 0.9, 0.85)}, skip=("+y", "-y"))
    m.box((-0.47, 0.0, zl + 0.03), (0.47, 0.1, zh - 0.03), {"+x": (KICK, 1.0, None), "-x": (KICK, 1.0, None),
          "+z": (KICK, 1.0, None), "-z": (KICK, 1.0, None)}, skip=("-y", "+y"))
    # Worktop slab with stainless bull-nose edges.
    m.box((-0.52, top - 0.04, zl - 0.02), (0.52, top - 0.005, zh + 0.02),
          {"+y": (STEEL, 0.5, 0.5)}, default=STEEL)
    # Belt: local z 0.55..1.95, raised a few millimetres, rollers at both ends, side rails.
    bz0, bz1 = 0.55, 1.95
    m.box((-0.31, top - 0.005, bz0), (0.31, top + 0.002, bz1), {"+y": (BELT, 0.62, 0.5)}, default=BELT)
    for z in (bz0, bz1):
        m.cylinder((-0.31, top - 0.012, z), (0.31, top - 0.012, z), 0.014, STEEL)
    for sx in (-1, 1):
        xa, xb = sorted((sx * 0.32, sx * 0.36))
        m.box((xa, top - 0.005, bz0 - 0.02), (xb, top + 0.03, bz1 + 0.02), {}, default=STEEL)
    # Belt divider resting at the far end.
    m.box((-0.28, top + 0.002, bz1 - 0.12), (0.28, top + 0.03, bz1 - 0.08), {}, default=PLASTIC)
    # Scanner window flush in the worktop (local z -0.3..0.25), black frame.
    m.box((-0.3, top - 0.005, -0.3), (0.3, top + 0.004, 0.25), {"+y": GLASS}, default=PLASTIC)
    # Bagging tray (local z -1.95..-0.55): recessed steel with a low lip, a carousel post.
    m.box((-0.36, top - 0.005, -1.95), (0.36, top + 0.001, -0.55), {"+y": (STEEL, 0.7, 0.7)}, default=STEEL)
    for z in (-1.97, -0.57):
        m.box((-0.36, top, z), (0.36, top + 0.04, z + 0.02), {}, default=STEEL)
    # Register on a short riser at the bag end, angled screen toward the cashier (-x).
    m.box((-0.5, top, -2.32), (-0.2, top + 0.08, -1.98), {}, default=PLASTIC)
    m.box((-0.52, top + 0.08, -2.34), (-0.18, top + 0.22, -1.96), {"-x": REGISTER}, default=PLASTIC)
    m.box((-0.5, top + 0.22, -2.3), (-0.2, top + 0.24, -2.0), {}, default=PLASTIC)
    # Cash drawer face under the register.
    m.box((-0.53, top - 0.2, -2.3), (-0.5, top - 0.06, -1.98), {"-x": STEEL}, default=PLASTIC)
    # Card reader on a goose-neck facing the customer (+x), next to the scanner.
    m.cylinder((0.42, top, 0.42), (0.42, top + 0.18, 0.42), 0.01, STEEL)
    m.box((0.38, top + 0.18, 0.34), (0.47, top + 0.33, 0.5), {"+x": PLASTIC}, default=PLASTIC)
    # Lane pole and sign at the belt end; the sign reads correctly from both sides.
    m.cylinder((0.0, top, zh - 0.06), (0.0, 2.38, zh - 0.06), 0.02, STEEL)
    sw, sh = 0.8, 0.2
    sy0 = 2.38
    zc = zh - 0.06
    # Backlit, like every lane sign: material 1 glows.
    m.plane((-sw / 2, sy0, zc + 0.012), (1, 0, 0), (0, 1, 0), sw, sh, SIGN, mat=1)
    m.plane((sw / 2, sy0, zc - 0.012), (-1, 0, 0), (0, 1, 0), sw, sh, SIGN, mat=1)
    m.box((-sw / 2 - 0.01, sy0 - 0.01, zc - 0.012), (sw / 2 + 0.01, sy0 + sh + 0.01, zc + 0.012), {},
          default=STEEL, skip=("+z", "-z"))
    ob = m.finish("checkout", [mats[0], mats[1]])
    return ob


# ---------------------------------------------------------------- monitor bank

def frustum(m, cx, cy, zf, zb, w, h, w2, h2, region):
    """Tapered CRT body: front rectangle (w x h) at zf, back (w2 x h2) at zb (zb < zf)."""
    f = [(cx - w / 2, cy - h / 2, zf), (cx + w / 2, cy - h / 2, zf), (cx + w / 2, cy + h / 2, zf), (cx - w / 2, cy + h / 2, zf)]
    b = [(cx - w2 / 2, cy - h2 / 2, zb), (cx + w2 / 2, cy - h2 / 2, zb), (cx + w2 / 2, cy + h2 / 2, zb), (cx - w2 / 2, cy + h2 / 2, zb)]
    # Sides (bottom, right, top, left), each seen from outside.
    m.quad(b[0], b[1], f[1], f[0], region)
    m.quad(f[1], b[1], b[2], f[2], region)
    m.quad(f[3], f[2], b[2], b[3], region)
    m.quad(b[0], f[0], f[3], b[3], region)
    m.quad(b[1], b[0], b[3], b[2], region)  # back plate


def monitor_bank(mats):
    """Two slim 24-inch flat panels on stands, a mini PC and a keyboard. Origin at the
    counter surface, between the stands; screens face +z (toward the cashier).
    Screen glass (0.52 x 0.29) is centred at (+-0.28, 0.36, 0.012): monitors.gd puts its
    shader quads there."""
    m = Mesh()
    for x in (-0.28, 0.28):
        W, H, cy = 0.54, 0.31, 0.36
        # Panel: thin black bezel shell, slightly thicker at the back where the electronics sit.
        m.box((x - W / 2, cy - H / 2, -0.012), (x + W / 2, cy + H / 2, 0.01), {}, default=PLASTIC)
        m.box((x - 0.17, cy - 0.11, -0.035), (x + 0.17, cy + 0.08, -0.012), {}, default=PLASTIC)
        # Chin with a tiny power LED.
        m.box((x - W / 2, cy - H / 2 - 0.018, -0.012), (x + W / 2, cy - H / 2, 0.012), {}, default=PLASTIC)
        m.box((x + 0.22, cy - H / 2 - 0.012, 0.012), (x + 0.226, cy - H / 2 - 0.006, 0.014), {}, default=STEEL)
        # Stand: neck and a flat oval-ish foot.
        m.box((x - 0.03, 0.01, -0.06), (x + 0.03, cy - 0.06, -0.035), {}, default=STEEL)
        m.box((x - 0.12, 0.0, -0.12), (x + 0.12, 0.012, 0.06), {}, default=STEEL)
    # Mini PC behind, keyboard in front.
    m.box((-0.08, 0.0, -0.3), (0.08, 0.05, -0.14), {}, default=PLASTIC)
    m.box((-0.22, 0.0, 0.12), (0.22, 0.02, 0.26), {"+y": (REGISTER[0] + 20, REGISTER[1] + 86, REGISTER[0] + 236, REGISTER[1] + 246)},
          default=PLASTIC)
    return m.finish("monitor_bank", [mats[0]])


# ---------------------------------------------------------------- doors

def freezer_door(mats):
    """Walk-in cooler door, 1.4 x 2.3 m. Origin at the hinge (bottom-left seen from the store),
    leaf extends along +x, store side faces +z. Materials: 0 atlas, 1 decals."""
    m = Mesh()
    w, h, t = 1.4, 2.3, 0.05
    m.box((0, 0, -t), (w, h, t), {"+z": (STEEL, 0.7, 0.8), "-z": (STEEL, 0.7, 0.8)}, default=STEEL)
    # Diamond-plate kick plate and a gasket strip round the edge.
    m.box((0.03, 0.03, t), (w - 0.03, 0.33, t + 0.006), {"+z": (METAL, 0.5, 0.3)}, default=STEEL)
    for (a, b) in (((0, 0, t), (0.02, h, t + 0.01)), ((w - 0.02, 0, t), (w, h, t + 0.01)), ((0, h - 0.02, t), (w, h, t + 0.01))):
        m.box(a, b, {}, default=PLASTIC)
    # Frosted porthole window in a black frame.
    wx0, wx1, wy0, wy1 = 0.56, 0.86, 1.5, 1.92
    m.box((wx0 - 0.03, wy0 - 0.03, t), (wx1 + 0.03, wy1 + 0.03, t + 0.012), {}, default=PLASTIC, skip=("+z",))
    m.plane((wx0 - 0.03, wy0 - 0.03, t + 0.012), (1, 0, 0), (0, 1, 0), wx1 - wx0 + 0.06, 0.03, PLASTIC)
    m.plane((wx0 - 0.03, wy1, t + 0.012), (1, 0, 0), (0, 1, 0), wx1 - wx0 + 0.06, 0.03, PLASTIC)
    m.plane((wx0 - 0.03, wy0, t + 0.012), (1, 0, 0), (0, 1, 0), 0.03, wy1 - wy0, PLASTIC)
    m.plane((wx1, wy0, t + 0.012), (1, 0, 0), (0, 1, 0), 0.03, wy1 - wy0, PLASTIC)
    m.plane((wx0, wy0, t + 0.008), (1, 0, 0), (0, 1, 0), wx1 - wx0, wy1 - wy0, D_FROST, mat=1)
    # The sign.
    m.plane((0.51, 1.0, t + 0.004), (1, 0, 0), (0, 1, 0), 0.4, 0.4, D_COOLER, mat=1)
    # Heavy strap hinges on the hinge side.
    for y in (0.35, 1.95):
        m.box((-0.04, y, t), (0.38, y + 0.1, t + 0.018), {}, default=STEEL)
        m.cylinder((-0.03, y - 0.02, t + 0.02), (-0.03, y + 0.12, t + 0.02), 0.025, STEEL)
    # Latch: a chunky lever handle on a back plate, proud of the door.
    m.box((w - 0.22, 0.92, t), (w - 0.08, 1.3, t + 0.02), {}, default=STEEL)
    m.box((w - 0.2, 1.02, t + 0.02), (w - 0.1, 1.08, t + 0.11), {}, default=STEEL)
    m.box((w - 0.42, 1.02, t + 0.09), (w - 0.1, 1.08, t + 0.13), {}, default=STEEL)
    m.cylinder((w - 0.15, 1.16, t + 0.02), (w - 0.15, 1.16, t + 0.05), 0.03, PLASTIC)  # padlock hasp
    # Inside: the safety release knob, so nobody gets trapped. Supposedly.
    m.cylinder((w - 0.15, 1.1, -t - 0.08), (w - 0.15, 1.1, -t), 0.035, PLASTIC)
    return m.finish("freezer_door", [mats[0], mats[2]])


def entrance_frame(mats):
    """Aluminium storefront frame around the 3 m entrance gap. Origin at floor centre of the
    doorway in the wall plane; interior is -z."""
    m = Mesh()
    hw, h = 1.5, 2.5
    m.box((-hw - 0.08, h - 0.02, -0.14), (hw + 0.08, h + 0.22, 0.14), {}, default=STEEL)  # operator header
    for sx in (-1, 1):
        a, b = sorted((sx * hw, sx * (hw + 0.08)))
        m.box((a, 0, -0.12), (b, h, 0.12), {}, default=STEEL)
    m.box((-hw, 0, -0.16), (hw, 0.012, 0.16), {"+y": (METAL, 0.6, 0.3)}, default=STEEL)  # threshold
    # Motion sensor on the inside of the header.
    m.box((-0.12, h + 0.02, -0.2), (0.12, h + 0.1, -0.14), {}, default=PLASTIC)
    return m.finish("entrance_frame", [mats[0]])


def entrance_leaf(mats, hours):
    """One sliding glass leaf, 1.5 x 2.48 m, origin at its bottom centre. Materials: 0 atlas,
    1 glass, 2 decals."""
    m = Mesh()
    w, h, t = 1.5, 2.48, 0.025
    st = 0.07
    # Aluminium stiles and rails.
    m.box((-w / 2, 0, -t), (-w / 2 + st, h, t), {}, default=STEEL)
    m.box((w / 2 - st, 0, -t), (w / 2, h, t), {}, default=STEEL)
    m.box((-w / 2 + st, 0, -t), (w / 2 - st, 0.22, t), {}, default=STEEL)
    m.box((-w / 2 + st, h - st, -t), (w / 2 - st, h, t), {}, default=STEEL)
    m.box((-w / 2 + st, 0.98, -t - 0.01), (w / 2 - st, 1.04, t + 0.01), {}, default=STEEL)  # push rail
    # Glass, both faces.
    gw, gh = w - 2 * st, h - st - 0.22
    m.plane((-w / 2 + st, 0.22, 0.005), (1, 0, 0), (0, 1, 0), gw, gh, STEEL, mat=1)
    m.plane((w / 2 - st, 0.22, -0.005), (-1, 0, 0), (0, 1, 0), gw, gh, STEEL, mat=1)
    # Stickers on the outside (+z) and inside (-z) of the glass.
    m.plane((-0.32, 1.2, 0.008), (1, 0, 0), (0, 1, 0), 0.64, 0.24, D_AUTO, mat=2)
    m.plane((0.32, 1.2, -0.008), (-1, 0, 0), (0, 1, 0), 0.64, 0.24, D_AUTO, mat=2)
    if hours:
        m.plane((0.1, 1.5, 0.008), (1, 0, 0), (0, 1, 0), 0.4, 0.2, D_HOURS, mat=2)
        m.plane((-0.1, 1.5, -0.008), (-1, 0, 0), (0, 1, 0), 0.4, 0.2, D_HOURS, mat=2)
    return m.finish("entrance_leaf_l" if hours else "entrance_leaf_r", [mats[0], mats[3], mats[2]])


# ---------------------------------------------------------------- pram

def pram(mats):
    """An old-fashioned pram. Origin at the floor under its centre; the handle is at -z (the
    mother walks behind it), the hood over the -z half. The bassinet is empty and black."""
    m = Mesh()
    # Bassinet: a deep tub, open on top, black inside.
    x, z0, z1, y0, y1 = 0.24, -0.38, 0.38, 0.42, 0.78
    m.box((-x, y0, z0), (x, y1, z1), {}, default=PLASTIC, skip=("+y",))
    m.plane((-x + 0.02, y1 - 0.02, z1 - 0.02), (1, 0, 0), (0, 0, -1), 2 * x - 0.04, z1 - z0 - 0.04, (8, 840, 20, 852))
    # Rim.
    m.box((-x - 0.015, y1, z0 - 0.015), (x + 0.015, y1 + 0.02, z1 + 0.015), {}, default=STEEL, skip=("-y",))
    # Hood: a half barrel over the back half.
    n = 8
    r = x + 0.01
    for k in range(n):
        a0, a1 = math.pi * k / n, math.pi * (k + 1) / n
        p0 = (math.cos(a0) * r, y1 + math.sin(a0) * r * 0.9)
        p1 = (math.cos(a1) * r, y1 + math.sin(a1) * r * 0.9)
        # Outside surface.
        m.quad((p1[0], p1[1], z0), (p0[0], p0[1], z0), (p0[0], p0[1], 0.02), (p1[0], p1[1], 0.02), PLASTIC)
        # Inside surface (seen from under the hood).
        m.quad((p0[0] * 0.97, y1 + (p0[1] - y1) * 0.97, z0), (p1[0] * 0.97, y1 + (p1[1] - y1) * 0.97, z0),
               (p1[0] * 0.97, y1 + (p1[1] - y1) * 0.97, 0.02), (p0[0] * 0.97, y1 + (p0[1] - y1) * 0.97, 0.02), PLASTIC)
    # Back of the hood.
    for k in range(n):
        a0, a1 = math.pi * k / n, math.pi * (k + 1) / n
        m.quad((0, y1, z0 - 0.001), (math.cos(a0) * r, y1 + math.sin(a0) * r * 0.9, z0 - 0.001),
               (math.cos(a1) * r, y1 + math.sin(a1) * r * 0.9, z0 - 0.001), (0, y1, z0 - 0.001), PLASTIC)
    # Chassis, springs and wheels.
    for sx in (-1, 1):
        m.box((sx * 0.2 - 0.012, 0.16, -0.36), (sx * 0.2 + 0.012, 0.18, 0.36), {}, default=STEEL)
        for zz in (-0.3, 0.3):
            m.cylinder((sx * 0.2, 0.18, zz), (sx * 0.2, y0, zz), 0.01, STEEL)
            m.cylinder((sx * 0.27, 0.16, zz), (sx * 0.31, 0.16, zz), 0.16, PLASTIC, n=16)
            m.cylinder((sx * 0.2, 0.16, zz), (sx * 0.27, 0.16, zz), 0.008, STEEL)
    # Handle: two struts up and back, and a bar.
    for sx in (-1, 1):
        m.box((sx * 0.2 - 0.012, y1 - 0.1, z0 - 0.02), (sx * 0.2 + 0.012, 1.0, z0 - 0.0), {}, default=STEEL)
        m.box((sx * 0.2 - 0.012, 0.96, z0 - 0.3), (sx * 0.2 + 0.012, 1.0, z0 - 0.02), {}, default=STEEL)
    m.cylinder((-0.23, 0.98, z0 - 0.3), (0.23, 0.98, z0 - 0.3), 0.018, PLASTIC)
    return m.finish("pram", [mats[0]])


# ---------------------------------------------------------------- troffer

def troffer(mats):
    m = Mesh()
    w, l, d = 0.6, 1.2, 0.06
    # Frame: four steel rails around a recessed lens.
    m.box((-w / 2, -d, -l / 2), (w / 2, -d + 0.015, -l / 2 + 0.04), {}, default=STEEL)
    m.box((-w / 2, -d, l / 2 - 0.04), (w / 2, -d + 0.015, l / 2), {}, default=STEEL)
    m.box((-w / 2, -d, -l / 2), (-w / 2 + 0.04, -d + 0.015, l / 2), {}, default=STEEL)
    m.box((w / 2 - 0.04, -d, -l / 2), (w / 2, -d + 0.015, l / 2), {}, default=STEEL)
    # Housing sides up into the ceiling.
    m.box((-w / 2, -d + 0.015, -l / 2), (w / 2, 0.0, l / 2), {}, default=METAL, skip=("-y", "+y"))
    # Lens, slightly recessed (material 1: glows, switched off with its light).
    m.plane((w / 2 - 0.04, -d + 0.01, l / 2 - 0.04), (-1, 0, 0), (0, 0, -1), w - 0.08, l - 0.08,
            DIFFUSER, mat=1)
    return m.finish("troffer", [mats[0], mats[1]])


def export(ob, name):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    path = OUT / f"{name}.glb"
    bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_format="GLB",
                              export_apply=True, export_yup=True, export_materials="EXPORT")
    print("EXPORTED", name, len(ob.data.polygons), "faces")


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    mats = make_materials()
    for name, fn in (("gondola", gondola), ("checkout", checkout), ("troffer", troffer),
                     ("monitor_bank", monitor_bank), ("freezer_door", freezer_door),
                     ("entrance_frame", entrance_frame), ("pram", pram),
                     ("entrance_leaf_l", lambda ms: entrance_leaf(ms, True)),
                     ("entrance_leaf_r", lambda ms: entrance_leaf(ms, False))):
        ob = fn(mats)
        export(ob, name)


if __name__ == "__main__":
    main()
