"""Build everything outside the store and export GLBs to assets/models/exterior/.

  blender -b --factory-startup --python tools/blender_exterior.py

Uses exterior_atlas.png (tools/gen_exterior_tex.py) and the Mesh builder from
blender_fixtures.py. Geometry is in Godot coordinates (y up, metres), origin on the ground.

  bus         11 m night bus, front at +x, door side at -z (door opening x 3.9..5.0).
              Materials: ext, glow, cabin (dim emissive windows), glass.
  bus_door    the folding door leaf, origin at its rear-bottom edge, sits at z = -1.26.
  shelter     bus shelter, open toward +z (the road), lightbox ad on its -x end.
  stop_sign   pole with a round BUS STOP plate.
  streetlight 6 m pole, arm toward +x, sodium lens at (1.7, 5.75, 0).
  dumpster    1.8 m rusty dumpster, lid ajar.
  car         a dead 70s sedan, front at +x.
  fence       3 m chain-link panel along x (material "fence" is alpha-tested in the game).
  pine        a 6 m pine.
  store_sign  7.2 m channel-letter sign, letters on +z, origin at bottom centre.
  open_sign   0.9 m "OPEN ...and after" plate, faces +z.
  canopy      5 x 1.8 m entrance canopy from the wall (z 0) out to +z, top at 3.4.
"""
import math
import sys
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import blender_fixtures as bf  # noqa: E402

Mesh = bf.Mesh
OUT = bf.ROOT / "assets/models/exterior"
ATLAS = OUT / "exterior_atlas.png"

BUS_BODY = (0, 0, 512, 256)
LIVERY = (512, 0, 1024, 128)
MAROON = (514, 2, 532, 18)
DEST = (512, 128, 1024, 192)
RUBBER = (512, 192, 640, 256)
HUB = (640, 192, 768, 256)
HEADLAMP = (768, 192, 832, 256)
TAIL = (832, 192, 896, 256)
CABIN = (896, 192, 1024, 256)
POSTER = (0, 256, 256, 512)
TIMETABLE = (256, 256, 384, 512)
STOPSIGN = (384, 256, 512, 384)
BLACK = (384, 384, 512, 512)
CONCRETE = (512, 256, 768, 512)
RUSTGREEN = (768, 256, 1024, 512)
CARPAINT = (0, 512, 256, 768)
BARK = (256, 512, 384, 768)
NEEDLES = (384, 512, 512, 768)
POLE = (512, 512, 640, 768)
SODIUM = (640, 512, 768, 640)
CHAIN = (768, 512, 1024, 768)
FACADE = (0, 768, 1024, 896)
OPEN = (0, 896, 512, 1024)
FASCIA = (512, 896, 1024, 1024)

EXT, GLOW, CAB, GLASS, FENCE = range(5)


def materials():
    img = bpy.data.images.load(str(ATLAS))
    img.pack()

    def mat(name, emit=0.0, rough=0.7, alpha=False):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rough
        if emit > 0:
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit
        if alpha:
            nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        return m

    glass = bpy.data.materials.new("glass")
    glass.use_nodes = True
    glass.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.02, 0.03, 0.035, 1)
    glass.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.05
    return [mat("ext"), mat("ext_glow", emit=2.0, rough=0.3), mat("cabin", emit=0.6), glass,
            mat("fence", rough=0.5, alpha=True)]


def cone(m, base, radius, height, region, mat=EXT, n=10):
    apex = (base[0], base[1] + height, base[2])
    ring = [(base[0] + math.cos(2 * math.pi * k / n) * radius, base[1],
             base[2] + math.sin(2 * math.pi * k / n) * radius) for k in range(n)]
    for k in range(n):
        p0, p1 = ring[k], ring[(k + 1) % n]
        # Triangle as a degenerate quad (apex twice) so UVs stay simple.
        m.quad(p1, p0, apex, apex, region, mat, k / n, (k + 1) / n, 0, 1)
        m.quad(p0, p1, base, base, region, mat, k / n, (k + 1) / n, 0, 0.2)  # underside


# ---------------------------------------------------------------- bus

def bus(mats):
    m = Mesh()
    x0, x1, z = -5.5, 5.5, 1.25
    door = (3.9, 5.0)
    # Main shell (the -z side is built in pieces around the door).
    m.box((x0, 0.35, -z), (x1, 3.0, z), {"+x": BUS_BODY, "-x": BUS_BODY, "+y": (CONCRETE, 2.0, 2.0),
                                          "-y": BLACK, "+z": (BUS_BODY, 2.75, 2.65)},
          skip=("-z", "+x"))
    # -z side: below windows, above windows, pieces either side of the door.
    for a, b in ((x0, door[0]), (door[1], x1)):
        m.plane((b, 0.35, -z), (-1, 0, 0), (0, 1, 0), b - a, 1.15, BUS_BODY, tile_u=2.75, tile_v=1.15)
        m.plane((b, 2.45, -z), (-1, 0, 0), (0, 1, 0), b - a, 0.55, BUS_BODY, tile_u=2.75, tile_v=1.15)
    m.plane((door[1], 2.45, -z), (-1, 0, 0), (0, 1, 0), door[1] - door[0], 0.55, BUS_BODY)
    # Door well: dim cabin glow behind the opening, a step, side jambs.
    m.plane((door[0], 0.35, -z + 0.5), (1, 0, 0), (0, 1, 0), door[1] - door[0], 2.1, CABIN, mat=CAB)
    m.box((door[0], 0.35, -z), (door[1], 0.55, -z + 0.5), {}, default=BLACK, skip=("-z",))
    for xx in door:
        m.plane((xx, 0.35, -z), (0, 0, 1), (0, 1, 0), 0.5, 2.1, BLACK)
    # Windows: dim interior on both sides, black pillars between them.
    for sgn in (-1, 1):
        zz = sgn * (z + 0.002)
        segs = ((x0 + 0.3, door[0]), (door[1], x1 - 0.1)) if sgn < 0 else ((x0 + 0.3, x1 - 0.1),)
        for a, b in segs:
            if sgn > 0:
                m.plane((a, 1.5, zz), (1, 0, 0), (0, 1, 0), b - a, 0.95, CABIN, mat=CAB, tile_u=1.25)
            else:
                m.plane((b, 1.5, zz), (-1, 0, 0), (0, 1, 0), b - a, 0.95, CABIN, mat=CAB, tile_u=1.25)
        for k in range(10):
            px = x0 + 0.3 + k * 1.1
            if sgn < 0 and door[0] - 0.05 < px < door[1] + 0.05:
                continue
            m.box((px - 0.05, 1.48, sgn * z - 0.012), (px + 0.05, 2.47, sgn * z + 0.012), {}, default=BLACK)
        # Maroon waist stripe and the transit name.
        m.box((x0, 1.2, sgn * z - 0.01 if sgn > 0 else -z - 0.01), (x1 if sgn > 0 else door[0], 1.36,
              z + 0.01 if sgn > 0 else -z + 0.01), {}, default=MAROON)
        if sgn > 0:
            m.plane((-3.2, 0.5, z + 0.012), (1, 0, 0), (0, 1, 0), 2.8, 0.7, LIVERY)
        else:
            m.plane((0.4, 0.5, -z - 0.012), (-1, 0, 0), (0, 1, 0), 2.8, 0.7, LIVERY)
    # Front: lower panel, windshield, destination blind, lamps, bumper, grille.
    m.plane((x1, 0.35, z), (0, 0, -1), (0, 1, 0), 2 * z, 0.95, BUS_BODY)
    m.plane((x1, 1.3, z), (0, 0, -1), (0, 1, 0), 2 * z, 1.2, CABIN, mat=CAB)
    m.plane((x1, 2.5, z), (0, 0, -1), (0, 1, 0), 2 * z, 0.5, BUS_BODY)
    m.plane((x1 + 0.005, 2.55, 1.0), (0, 0, -1), (0, 1, 0), 2.0, 0.32, DEST, mat=GLOW)
    m.box((x1 - 0.02, 1.28, -z), (x1 + 0.03, 1.33, z), {}, default=BLACK)
    for sz in (-0.85, 0.85):
        m.box((x1, 0.62, sz - 0.14), (x1 + 0.04, 0.82, sz + 0.14), {"+x": HEADLAMP}, default=BLACK, mat=0)
        m.plane((x1 + 0.041, 0.64, sz + 0.12), (0, 0, -1), (0, 1, 0), 0.24, 0.16, HEADLAMP, mat=GLOW)
    m.plane((x1 + 0.006, 0.6, 0.45), (0, 0, -1), (0, 1, 0), 0.9, 0.3, BLACK)
    for xx, dx in ((x1, 0.12), (x0 - 0.12, 0.12)):
        m.box((xx, 0.28, -z - 0.03), (xx + dx, 0.5, z + 0.03), {}, default=BLACK)
    # Rear: small window, tail lamps.
    m.plane((x0 - 0.002, 1.9, -0.8), (0, 0, 1), (0, 1, 0), 1.6, 0.5, CABIN, mat=CAB)
    for sz in (-1.0, 0.85):
        m.plane((x0 - 0.004, 0.75, sz), (0, 0, 1), (0, 1, 0), 0.15, 0.4, TAIL, mat=GLOW)
    # Wheels in black arches.
    for wx in (2.9, -3.3):
        for sgn in (-1, 1):
            zf = sgn * (z + 0.003)
            if sgn > 0:
                m.plane((wx - 0.65, 0.0, zf), (1, 0, 0), (0, 1, 0), 1.3, 1.05, BLACK)
            else:
                m.plane((wx + 0.65, 0.0, zf), (-1, 0, 0), (0, 1, 0), 1.3, 1.05, BLACK)
            m.cylinder((wx, 0.5, sgn * 0.95), (wx, 0.5, sgn * (z + 0.02)), 0.5, RUBBER, n=16)
            m.cylinder((wx, 0.5, sgn * (z + 0.02)), (wx, 0.5, sgn * (z + 0.04)), 0.3, HUB, n=12)
    return m.finish("bus", mats)


def bus_door(mats):
    m = Mesh()
    w, h = 1.1, 2.05
    m.box((0, 0.4, -0.03), (w, 0.4 + 0.8, 0.0), {}, default=BUS_BODY)
    m.box((0, 1.2, -0.03), (w, 0.4 + h, 0.0), {"-z": BLACK, "+z": BLACK}, default=BLACK)
    m.plane((w - 0.06, 1.26, -0.031), (-1, 0, 0), (0, 1, 0), w - 0.12, h - 0.9, CABIN, mat=CAB)
    m.box((w / 2 - 0.02, 0.4, -0.035), (w / 2 + 0.02, 0.4 + h, 0.0), {}, default=BLACK)
    return m.finish("bus_door", mats)


# ---------------------------------------------------------------- street furniture

def shelter(mats):
    m = Mesh()
    m.box((-1.9, 0.0, -1.0), (1.9, 0.12, 1.0), {"+y": (CONCRETE, 1.0, 1.0)}, default=CONCRETE)
    for px in (-1.75, 1.75):
        for pz in (-0.8, 0.8):
            m.box((px - 0.04, 0.12, pz - 0.04), (px + 0.04, 2.4, pz + 0.04), {}, default=POLE)
    m.box((-1.95, 2.4, -1.05), (1.95, 2.52, 1.05), {}, default=FASCIA)
    # Back glass with a rail top and bottom.
    m.plane((1.75, 0.35, -0.8), (-1, 0, 0), (0, 1, 0), 3.5, 1.9, BLACK, mat=GLASS)
    m.plane((-1.75, 0.35, -0.8), (1, 0, 0), (0, 1, 0), 3.5, 1.9, BLACK, mat=GLASS)
    for y in (0.3, 2.25):
        m.box((-1.75, y, -0.83), (1.75, y + 0.05, -0.77), {}, default=POLE)
    # Lightbox ad on the -x end, lit both sides.
    m.box((-1.83, 0.3, -0.75), (-1.67, 2.25, 0.75), {}, default=FASCIA)
    m.plane((-1.83 - 0.002, 0.45, -0.62), (0, 0, 1), (0, 1, 0), 1.24, 1.65, POSTER, mat=GLOW)
    m.plane((-1.67 + 0.002, 0.45, 0.62), (0, 0, -1), (0, 1, 0), 1.24, 1.65, POSTER, mat=GLOW)
    # Bench.
    m.box((-1.2, 0.45, -0.72), (1.2, 0.5, -0.38), {}, default=POLE)
    for bx in (-1.0, 1.0):
        m.box((bx - 0.03, 0.12, -0.6), (bx + 0.03, 0.45, -0.5), {}, default=POLE)
    # Timetable on the glass.
    m.plane((0.9, 1.0, -0.77), (1, 0, 0), (0, 1, 0), 0.4, 0.8, TIMETABLE)
    return m.finish("shelter", mats)


def stop_sign(mats):
    m = Mesh()
    m.cylinder((0, 0, 0), (0, 2.9, 0), 0.035, POLE)
    m.box((-0.27, 2.35, -0.015), (0.27, 2.9, 0.015), {"+z": STOPSIGN, "-z": STOPSIGN}, default=BLACK)
    return m.finish("stop_sign", mats)


def streetlight(mats):
    m = Mesh()
    m.box((-0.25, 0.0, -0.25), (0.25, 0.4, 0.25), {}, default=CONCRETE)
    m.cylinder((0, 0.4, 0), (0, 6.0, 0), 0.08, POLE)
    m.cylinder((0, 5.85, 0), (1.5, 5.85, 0), 0.04, POLE)
    m.box((1.3, 5.7, -0.18), (2.1, 5.88, 0.18), {"-y": FASCIA}, default=FASCIA)
    m.plane((1.35, 5.695, 0.14), (1, 0, 0), (0, 0, -1), 0.7, 0.28, SODIUM, mat=GLOW)
    return m.finish("streetlight", mats)


def dumpster(mats):
    m = Mesh()
    m.box((-0.9, 0.15, -0.6), (0.9, 1.15, 0.6), {}, default=(RUSTGREEN, 1.8, 1.0), skip=("+y",))
    m.plane((-0.88, 0.9, -0.58), (1, 0, 0), (0, 0, 1), 1.76, 1.16, BLACK)  # rubbish
    # Lid: back half shut, front half propped open.
    m.quad((-0.92, 1.18, 0.0), (0.92, 1.18, 0.0), (0.92, 1.22, -0.62), (-0.92, 1.22, -0.62), RUSTGREEN)
    m.quad((-0.92, 1.22, -0.62), (0.92, 1.22, -0.62), (0.92, 1.18, 0.0), (-0.92, 1.18, 0.0), RUSTGREEN)
    m.quad((-0.92, 1.18, 0.0), (0.92, 1.18, 0.0), (0.92, 1.42, 0.55), (-0.92, 1.42, 0.55), RUSTGREEN)
    m.quad((-0.92, 1.42, 0.55), (0.92, 1.42, 0.55), (0.92, 1.18, 0.0), (-0.92, 1.18, 0.0), RUSTGREEN)
    for wx in (-0.75, 0.75):
        for wz in (-0.45, 0.45):
            m.cylinder((wx, 0.08, wz - 0.03), (wx, 0.08, wz + 0.03), 0.08, RUBBER, n=8)
    return m.finish("dumpster", mats)


def car(mats):
    m = Mesh()
    m.box((-2.4, 0.3, -0.9), (2.4, 0.92, 0.9), {"-y": BLACK}, default=(CARPAINT, 1.6, 0.62))
    # Cabin: dark glass sides, sloped screens front and back.
    x0, x1, y0, y1, w = -1.2, 0.7, 0.92, 1.38, 0.8
    m.box((x0 + 0.25, y1 - 0.04, -w), (x1 - 0.25, y1, w), {}, default=CARPAINT)
    for sgn in (-1, 1):
        zz = sgn * w
        a = (x0, y0, zz)
        b = (x1, y0, zz)
        c = (x1 - 0.25, y1, zz)
        dd = (x0 + 0.25, y1, zz)
        if sgn > 0:
            m.quad(a, b, c, dd, BLACK, GLASS)
        else:
            m.quad(b, a, dd, c, BLACK, GLASS)
    m.quad((x1, y0, w), (x1, y0, -w), (x1 - 0.25, y1, -w), (x1 - 0.25, y1, w), BLACK, GLASS)
    m.quad((x0, y0, -w), (x0, y0, w), (x0 + 0.25, y1, w), (x0 + 0.25, y1, -w), BLACK, GLASS)
    for sz in (-0.65, 0.65):
        m.plane((2.401, 0.6, sz + 0.12), (0, 0, -1), (0, 1, 0), 0.24, 0.16, HEADLAMP)
        m.plane((-2.401, 0.6, sz - 0.12), (0, 0, 1), (0, 1, 0), 0.24, 0.12, TAIL)
    for xx in (2.4, -2.5):
        m.box((xx, 0.32, -0.92), (xx + 0.1, 0.45, 0.92), {}, default=POLE)
    for wx in (1.5, -1.5):
        for sgn in (-1, 1):
            m.cylinder((wx, 0.33, sgn * 0.78), (wx, 0.33, sgn * 0.92), 0.33, RUBBER, n=14)
            m.cylinder((wx, 0.33, sgn * 0.92), (wx, 0.33, sgn * 0.93), 0.18, HUB, n=10)
    return m.finish("car", mats)


def fence(mats):
    m = Mesh()
    m.plane((-1.5, 0.05, 0.0), (1, 0, 0), (0, 1, 0), 3.0, 1.95, CHAIN, mat=FENCE, tile_u=1.0, tile_v=1.0)
    m.cylinder((-1.5, 0.0, 0.0), (-1.5, 2.1, 0.0), 0.035, POLE, n=8)
    m.cylinder((-1.5, 2.0, 0.0), (1.5, 2.0, 0.0), 0.02, POLE, n=6)
    return m.finish("fence", mats)


def pine(mats):
    m = Mesh()
    m.cylinder((0, 0, 0), (0, 3.2, 0), 0.17, BARK, n=8)
    for y, r, h in ((1.4, 1.9, 2.1), (2.6, 1.55, 1.9), (3.7, 1.15, 1.6), (4.7, 0.75, 1.4)):
        cone(m, (0, y, 0), r, h, NEEDLES)
    return m.finish("pine", mats)


def store_sign(mats):
    m = Mesh()
    m.box((-3.6, 0.0, -0.12), (3.6, 0.9, 0.12), {}, default=FASCIA, skip=("+z",))
    m.plane((-3.6, 0.0, 0.12), (1, 0, 0), (0, 1, 0), 7.2, 0.9, FACADE, mat=GLOW)
    return m.finish("store_sign", mats)


def open_sign(mats):
    m = Mesh()
    m.box((-0.45, 0.0, -0.02), (0.45, 0.225, 0.0), {}, default=BLACK)
    m.plane((-0.45, 0.0, 0.001), (1, 0, 0), (0, 1, 0), 0.9, 0.225, OPEN, mat=GLOW)
    return m.finish("open_sign", mats)


def canopy(mats):
    m = Mesh()
    m.box((-2.5, 3.1, 0.0), (2.5, 3.4, 1.8), {}, default=FASCIA)
    for px in (-2.35, 2.35):
        m.box((px - 0.06, 0.0, 1.62), (px + 0.06, 3.1, 1.74), {}, default=POLE)
    return m.finish("canopy", mats)


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    mats = materials()
    bf.OUT = OUT
    for name, fn in (("bus", bus), ("bus_door", bus_door), ("shelter", shelter), ("stop_sign", stop_sign),
                     ("streetlight", streetlight), ("dumpster", dumpster), ("car", car), ("fence", fence),
                     ("pine", pine), ("store_sign", store_sign), ("open_sign", open_sign), ("canopy", canopy)):
        bf.export(fn(mats), name)


if __name__ == "__main__":
    main()
