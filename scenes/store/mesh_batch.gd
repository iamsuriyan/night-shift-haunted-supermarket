class_name MeshBatch
extends RefCounted
## Accumulates many boxes into ONE ArrayMesh with one surface per material key
## ("floor", "wall", "metal"...). UVs are world-space metres on each face's plane, so a
## tiling texture lines up across neighbouring boxes; materials set the tile size via uv1_scale.

var _surfaces := {} ## key -> {verts, normals, colors, uvs, indices}


func _surface(key: String) -> Dictionary:
	if not _surfaces.has(key):
		_surfaces[key] = {"verts": PackedVector3Array(), "normals": PackedVector3Array(),
			"colors": PackedColorArray(), "uvs": PackedVector2Array(), "indices": PackedInt32Array()}
	return _surfaces[key]


func add_box(size: Vector3, center: Vector3, color: Color, basis := Basis(), key := "plain") -> void:
	var s := _surface(key)
	var h := size * 0.5
	# 6 faces: normal, then two tangent axes.
	var faces := [
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
		[Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var base: int = s.verts.size()
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p: Vector3 = center + basis * (n * h + u * h * c.x + v * h * c.y)
			s.verts.append(p)
			s.normals.append(basis * n)
			s.colors.append(color)
			# World-space planar UV (metres). V runs downward so textures aren't upside down.
			s.uvs.append(Vector2(p.dot(basis * u), -p.dot(basis * v)))
		# u x v = -n for every face above, so (0,1,2)/(0,2,3) is clockwise seen from outside,
		# which is Godot's front-face winding.
		s.indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## `materials` maps surface key -> Material; unknown keys fall back to materials["plain"].
func build(materials: Dictionary) -> ArrayMesh:
	var m := ArrayMesh.new()
	for key in _surfaces:
		var s: Dictionary = _surfaces[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s.verts
		arrays[Mesh.ARRAY_NORMAL] = s.normals
		arrays[Mesh.ARRAY_COLOR] = s.colors
		arrays[Mesh.ARRAY_TEX_UV] = s.uvs
		arrays[Mesh.ARRAY_INDEX] = s.indices
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(m.get_surface_count() - 1, materials.get(key, materials["plain"]))
	# Tangents for normal maps.
	var st := SurfaceTool.new()
	var out := ArrayMesh.new()
	for i in m.get_surface_count():
		st.create_from(m, i)
		st.generate_tangents()
		st.commit(out)
		out.surface_set_material(i, m.surface_get_material(i))
	return out


static func vertex_color_material(rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	return m


## Tiling PBR material from a Poly Haven folder; vertex colour tints it. `tile` = metres per repeat.
static func pbr_material(asset: String, tile: float, rough_scale := 1.0, normal_strength := 1.0) -> StandardMaterial3D:
	var dir := "res://assets/third_party/polyhaven/%s/%s_" % [asset, asset]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(dir + "diff.jpg")
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	if normal_strength > 0.0 and ResourceLoader.exists(dir + "nor.jpg"):
		m.normal_enabled = true
		m.normal_texture = load(dir + "nor.jpg")
		m.normal_scale = normal_strength
	if ResourceLoader.exists(dir + "rough.jpg"):
		m.roughness_texture = load(dir + "rough.jpg")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = rough_scale
	m.uv1_scale = Vector3.ONE / tile
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m
