"""Build the store's customers from MakeHuman (MPFB2, CC0 assets) and export rigged GLBs.

Run:  ~/.local/opt/blender-4.5.17-linux-x64/blender -b \
          --python tools/blender_humans.py -- [look ...]

Every customer is a real human body: low-poly proxy mesh, skin, eyes, hair, clothes, the
"game_engine" skeleton. Then each is made wrong in its own way (corpse grading of the skin,
emaciation, height, a face that has been erased). Animation is procedural in Godot.
"""
import os
import sys

import bpy
import numpy as np

from bl_ext.user_default.mpfb.services import HumanService, AssetService, TargetService

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.path.join(ROOT, "assets", "models", "customers")
TEX_MAX = 1024  # mobile budget per texture


def asset(sub, name, ext):
    p = AssetService.find_asset_absolute_path(f"{name}/{name}.{ext}", sub)
    if not p:
        raise RuntimeError(f"missing asset {sub}/{name}")
    return p


# Age: 0 -> 1 yr, 0.1875 -> 11, 0.5 -> 25, 1 -> 90
LOOKS = {
    # The regular: a thin middle-aged man in work clothes who blinks too rarely.
    "pale_man": dict(macro=dict(gender=1.0, age=0.68, weight=0.32, muscle=0.35, height=0.78),
                     skin="middleage_caucasian_male", hair="short02", eyebrows="eyebrow001",
                     clothes=["male_worksuit01", "shoes01"], grade=dict(desat=0.75, tint=(0.86, 0.9, 0.88), dark=0.82)),
    # The widow: old, small, hair long and loose over her face.
    "ghost": dict(macro=dict(gender=0.0, age=0.9, weight=0.4, muscle=0.2, height=0.3),
                  skin="old_caucasian_female", hair="long01", eyebrows="eyebrow002",
                  clothes=["female_elegantsuit01", "shoes03"], grade=dict(desat=0.9, tint=(0.82, 0.9, 1.0), dark=0.95)),
    # The tall gentleman: too tall, too thin, very pale, hat.
    "vampire": dict(macro=dict(gender=1.0, age=0.6, weight=0.15, muscle=0.3, height=1.0, proportions=1.0),
                    skin="young_caucasian_male2", hair="short04", eyebrows="eyebrow006",
                    clothes=["male_elegantsuit01", "shoes02", "fedora01"], grade=dict(desat=0.85, tint=(1.0, 0.94, 0.94), dark=1.12)),
    # The bone man: starved down to the frame. He keeps losing pieces.
    "skeleton": dict(macro=dict(gender=1.0, age=0.95, weight=0.0, muscle=0.0, height=0.62),
                     skin="old_caucasian_male", hair=None, eyebrows=None,
                     clothes=["male_casualsuit04", "shoes05"], grade=dict(desat=0.8, tint=(0.95, 0.92, 0.78), dark=0.9)),
    # Theo: six years old. Where his face should be, there is only skin.
    "faceless": dict(macro=dict(gender=1.0, age=0.095, weight=0.45, muscle=0.4, height=0.5),
                     skin="young_caucasian_male", hair="short01", eyebrows=None, faceless=True,
                     clothes=["male_casualsuit02", "shoes04"], grade=dict(desat=0.55, tint=(0.95, 0.93, 0.92), dark=0.95)),
    # Mr. Halloway: in the freezer since 1974. Frost-blue, in his manager's suit.
    "halloway": dict(macro=dict(gender=1.0, age=0.8, weight=0.55, muscle=0.4, height=0.7),
                     skin="old_caucasian_male", hair="short03", eyebrows="eyebrow003",
                     clothes=["male_elegantsuit01", "shoes06"], grade=dict(desat=0.85, tint=(0.7, 0.82, 0.95), dark=0.85)),
    # The bride: still in white, decades later. Walks as if the music never stopped.
    "bride": dict(macro=dict(gender=0.0, age=0.4, weight=0.3, muscle=0.25, height=0.55),
                  skin="young_caucasian_female", hair="long01", eyebrows="eyebrow002",
                  clothes=["female_elegantsuit01", "shoes03"], grade=dict(desat=0.9, tint=(0.88, 0.9, 0.95), dark=0.92),
                  cloth_grade=dict(desat=1.0, tint=(1.0, 0.98, 0.94), dark=0.35, lift=0.6)),
    # The mother: pushes an empty pram. Do not look in it.
    "mother": dict(macro=dict(gender=0.0, age=0.5, weight=0.5, muscle=0.3, height=0.5),
                   skin="middleage_caucasian_female", hair="bob01", eyebrows="eyebrow002",
                   clothes=["female_casualsuit02", "shoes03"], grade=dict(desat=0.85, tint=(0.9, 0.9, 0.86), dark=0.88)),
    # The counting man: neat, bald, exact. He counts everything, including you.
    "counting_man": dict(macro=dict(gender=1.0, age=0.75, weight=0.35, muscle=0.3, height=0.6),
                         skin="old_caucasian_male", hair=None, eyebrows="eyebrow001",
                         clothes=["male_casualsuit05", "shoes02"], grade=dict(desat=0.8, tint=(0.92, 0.9, 0.86), dark=0.9)),
    # The drowned boy: blue-grey, soaked through, leaving puddles.
    "drowned": dict(macro=dict(gender=1.0, age=0.12, weight=0.4, muscle=0.35, height=0.55),
                    skin="young_caucasian_male2", hair="short01", eyebrows=None,
                    clothes=["male_casualsuit03", "shoes04"], grade=dict(desat=0.85, tint=(0.72, 0.85, 0.95), dark=0.8),
                    cloth_grade=dict(desat=0.7, tint=(0.7, 0.82, 0.9), dark=0.42)),
    # The mail carrier: delivers letters addressed to you, postmarked tomorrow.
    "mail_carrier": dict(macro=dict(gender=1.0, age=0.55, weight=0.6, muscle=0.5, height=0.65),
                         skin="middleage_caucasian_male", hair="short03", eyebrows="eyebrow003",
                         clothes=["male_worksuit01", "shoes01", "fedora_cocked"],
                         grade=dict(desat=0.8, tint=(0.9, 0.9, 0.88), dark=0.88),
                         cloth_grade=dict(desat=0.8, tint=(0.55, 0.66, 0.9), dark=0.75)),
}


def grade_image(img, desat, tint, dark, lift=0.0):
    """Corpse grading: drain colour, cool it, darken. lift adds a floor (bleaches toward white)."""
    px = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
    lum = px[:, :3] @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    rgb = px[:, :3] * (1 - desat) + lum[:, None] * desat
    rgb = np.clip(rgb * np.array(tint, dtype=np.float32) * dark + lift, 0, 1)
    px[:, :3] = rgb
    img.pixels[:] = px.ravel()
    img.update()


def erase_face(proxy, skin_img):
    """Smooth away nose, lips and eye sockets on the proxy mesh, and blur the face in the skin."""
    import bmesh
    me = proxy.data
    bm = bmesh.new()
    bm.from_mesh(me)
    zs = [v.co.z for v in bm.verts]
    top = max(zs)
    # Face = front of the head (Blender -Y is the character's front for MakeHuman).
    face = [v for v in bm.verts if v.co.z > top - 0.21 * (top / 1.15) and v.co.z < top - 0.02 and v.co.y < -0.01]
    if face:
        for _ in range(80):
            bmesh.ops.smooth_vert(bm, verts=face, factor=0.8, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    # Blur the face's UV area in the texture.
    uv = bm.loops.layers.uv.active
    us, vs = [], []
    face_set = set(face)
    for f in bm.faces:
        if all(v in face_set for v in f.verts):
            for loop in f.loops:
                us.append(loop[uv].uv.x)
                vs.append(loop[uv].uv.y)
    bm.to_mesh(me)
    bm.free()
    if skin_img and us:
        w, h = skin_img.size
        px = np.array(skin_img.pixels[:], dtype=np.float32).reshape(h, w, 4)
        x0, x1 = int(min(us) * w), int(max(us) * w)
        y0, y1 = int(min(vs) * h), int(max(vs) * h)
        region = px[y0:y1, x0:x1, :3]
        mean = region.reshape(-1, 3).mean(axis=0)
        # Fill with the average skin tone, feathered at the edges.
        yy, xx = np.mgrid[y0:y1, x0:x1]
        cy, cx = (y0 + y1) / 2, (x0 + x1) / 2
        d = np.sqrt(((yy - cy) / max(1, (y1 - y0) / 2)) ** 2 + ((xx - cx) / max(1, (x1 - x0) / 2)) ** 2)
        a = np.clip((1.0 - d) * 3.0, 0, 1)[..., None]
        px[y0:y1, x0:x1, :3] = region * (1 - a) + mean * a
        skin_img.pixels[:] = px.ravel()
        skin_img.update()


def simplify_materials():
    """Rebuild every material as image -> Principled (colour + alpha), which glTF exports
    faithfully. MakeSkin node graphs route colour through nodes the exporter can't trace."""
    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        nodes = mat.node_tree.nodes
        diffuse = None
        normal = None
        for n in nodes:
            if n.type == "TEX_IMAGE" and n.image:
                nm = (n.image.name + n.label + n.name).lower()
                if "normal" in nm or "nmap" in nm:
                    normal = n.image
                elif diffuse is None or "diffuse" in nm:
                    diffuse = n.image
        nodes.clear()
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        mat.node_tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
        bsdf.inputs["Roughness"].default_value = 0.75
        if diffuse:
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = diffuse
            mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
            if diffuse.depth == 32 or diffuse.channels == 4:
                mat.node_tree.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
                mat.blend_method = "CLIP" if hasattr(mat, "blend_method") else None
                try:
                    mat.alpha_threshold = 0.4
                except AttributeError:
                    pass
        if normal:
            nt = nodes.new("ShaderNodeTexImage")
            nt.image = normal
            nt.image.colorspace_settings.name = "Non-Color"
            nm = nodes.new("ShaderNodeNormalMap")
            mat.node_tree.links.new(nt.outputs["Color"], nm.inputs["Color"])
            mat.node_tree.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])


def hide_covered_skin(body, clothes):
    """Delete body faces that sit under clothing (they only poke through when posed)."""
    import bmesh
    from mathutils.bvhtree import BVHTree
    deps = bpy.context.evaluated_depsgraph_get()
    trees = [BVHTree.FromObject(c, deps) for c in clothes]
    if not trees:
        return
    me = body.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    covered = set()
    for v in bm.verts:
        n = v.normal
        for t in trees:
            hit = t.ray_cast(v.co - n * 0.002, n, 0.06)
            if hit[0] is not None:
                covered.add(v.index)
                break
    kill = [f for f in bm.faces if all(v.index in covered for v in f.verts)]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(me)
    bm.free()
    print("hid", len(kill), "covered body faces")


def build(look):
    spec = LOOKS[look]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    macro = TargetService.get_default_macro_info_dict()
    macro.update(spec["macro"])
    macro["race"] = {"asian": 0.0, "caucasian": 1.0, "african": 0.0}
    basemesh = HumanService.create_human(macro_detail_dict=macro)
    # Rig first: MPFB only binds proxies/clothes to an armature that already exists.
    HumanService.add_builtin_rig(basemesh, "game_engine")
    proxy_name = "male1591" if spec["macro"].get("gender", 0.5) > 0.5 else "female1605"
    proxy = HumanService.add_mhclo_asset(asset("proxymeshes", proxy_name, "proxy"), basemesh,
                                         asset_type="Proxymeshes", subdiv_levels=0, material_type="MAKESKIN")
    HumanService.set_character_skin(asset("skins", spec["skin"], "mhmat"), basemesh, bodyproxy=proxy, skin_type="MAKESKIN")
    HumanService.add_mhclo_asset(AssetService.find_asset_absolute_path("low-poly/low-poly.mhclo", "eyes"), basemesh,
                                 asset_type="Eyes", subdiv_levels=0, material_type="MAKESKIN")
    if spec.get("eyebrows"):
        HumanService.add_mhclo_asset(asset("eyebrows", spec["eyebrows"], "mhclo"), basemesh, asset_type="Eyebrows",
                                     subdiv_levels=0, material_type="MAKESKIN")
    if spec.get("hair"):
        HumanService.add_mhclo_asset(asset("hair", spec["hair"], "mhclo"), basemesh, asset_type="Hair",
                                     subdiv_levels=0, material_type="MAKESKIN")
    for c in spec["clothes"]:
        HumanService.add_mhclo_asset(asset("clothes", c, "mhclo"), basemesh, asset_type="Clothes",
                                     subdiv_levels=0, material_type="MAKESKIN")

    # Find the skin image on the proxy and grade all body-ish textures.
    skin_img = None
    for slot in proxy.material_slots:
        if slot.material and slot.material.use_nodes:
            for n in slot.material.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image and "diffuse" in n.image.name.lower():
                    skin_img = n.image
    # Texture budget by screen coverage: skin/clothes 1024, hair 512, small parts 256.
    for img in bpy.data.images:
        n = img.name.lower()
        cap = TEX_MAX
        if any(k in n for k in ("eye", "brow", "lash", "shoe", "teeth", "tongue")):
            cap = 256
        elif any(k in n for k in ("hair", "short", "long", "bob", "braid", "ponytail", "fedora")):
            cap = 512
        if img.size[0] > cap:
            img.scale(cap, max(1, int(img.size[1] * cap / img.size[0])))
    if skin_img:
        grade_image(skin_img, **spec["grade"])
    # Clothes and hair: worn, dirty, drained. Nothing in this store is new. A look can give
    # its clothes their own grade (the bride's white, the carrier's postal blue).
    cloth_imgs = set()
    for o in bpy.data.objects:
        if o.type == "MESH" and any(k in o.name for k in spec["clothes"]):
            for slot in o.material_slots:
                if slot.material and slot.material.use_nodes:
                    for n in slot.material.node_tree.nodes:
                        if n.type == "TEX_IMAGE" and n.image:
                            cloth_imgs.add(n.image.name)
    default = dict(desat=0.55, tint=(0.92, 0.9, 0.84), dark=spec.get("cloth_dark", 0.55))
    for img in bpy.data.images:
        if img != skin_img and img.has_data and img.size[0] > 0 and "normal" not in img.name.lower():
            g = spec.get("cloth_grade", default) if img.name in cloth_imgs else default
            grade_image(img, **g)
    if spec.get("faceless"):
        eyes = [o for o in bpy.data.objects if o.type == "MESH" and o != proxy and ("eye" in o.name.lower() or o.name.endswith("low-poly"))]
        for o in eyes:
            bpy.data.objects.remove(o)
        erase_face(proxy, skin_img)
    simplify_materials()
    for img in bpy.data.images:
        if img.has_data:
            img.pack()

    hide_covered_skin(proxy, [o for o in bpy.data.objects if o.type == "MESH" and o not in (basemesh, proxy)
                              and any(k in o.name for k in spec["clothes"])])

    # Bake the hide-under-clothes masks (and any non-armature modifier) but keep skinning live.
    for o in bpy.data.objects:
        if o.type != "MESH" or o == basemesh:
            continue
        bpy.context.view_layer.objects.active = o
        for mod in list(o.modifiers):
            if mod.type != "ARMATURE":
                try:
                    bpy.ops.object.modifier_apply(modifier=mod.name)
                except RuntimeError as e:
                    print("could not apply", o.name, mod.name, e)
                    o.modifiers.remove(mod)

    # Export everything except the hidden high-poly basemesh.
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        if o != basemesh and o.type in ("MESH", "ARMATURE"):
            o.hide_set(False)
            o.select_set(True)
    basemesh.hide_set(True)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, look + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_skins=True,
                              export_animations=False, export_apply=False, export_yup=True,
                              export_image_format="AUTO", export_texcoords=True, export_normals=True)
    tris = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and o != basemesh)
    print("EXPORTED", look, "polys", tris, "objects", [o.name for o in bpy.data.objects if o.select_get()])


argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for lk in (argv or list(LOOKS)):
    build(lk)
