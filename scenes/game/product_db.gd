class_name ProductDB
extends RefCounted
## Product catalogue (data/products.json) and procedural meshes for each product shape.
## Meshes are cached per product id so MultiMeshes and loose items share them.

static var _defs: Dictionary = {}
static var _meshes: Dictionary = {}

const SHAPE_SIZE := {
	"carton": Vector3(0.09, 0.22, 0.09), "loaf": Vector3(0.12, 0.11, 0.26),
	"can": Vector3(0.07, 0.11, 0.07), "bottle": Vector3(0.07, 0.26, 0.07),
	"box": Vector3(0.07, 0.28, 0.19), "smallbox": Vector3(0.1, 0.05, 0.14),
	"canister": Vector3(0.08, 0.14, 0.08), "tray": Vector3(0.16, 0.05, 0.22),
	"jar": Vector3(0.09, 0.12, 0.09), "eggbox": Vector3(0.11, 0.07, 0.3),
}


static func defs() -> Dictionary:
	if _defs.is_empty():
		_defs = JSON.parse_string(FileAccess.get_file_as_string("res://data/products.json"))
	return _defs


static func get_def(id: String) -> Dictionary:
	return defs().get(id, {})


static func price(id: String) -> int:
	return int(get_def(id).get("price", 0))


static func size_of(id: String) -> Vector3:
	return SHAPE_SIZE.get(get_def(id).get("shape", "box"), Vector3(0.1, 0.1, 0.1))


static func mesh_for(id: String) -> Mesh:
	if _meshes.has(id):
		return _meshes[id]
	# Modelled product (tools/blender_products.py) if present, else the primitive fallback.
	var path := "res://assets/models/products/%s.glb" % id
	if ResourceLoader.exists(path):
		var inst: Node = (load(path) as PackedScene).instantiate()
		var mi := inst.find_children("*", "MeshInstance3D", true, false)
		if not mi.is_empty():
			var m: Mesh = (mi[0] as MeshInstance3D).mesh
			inst.free()
			_meshes[id] = m
			return m
		inst.free()
	var d := get_def(id)
	var shape: String = d.get("shape", "box")
	var size := size_of(id)
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(d.get("color", "#888888"))
	body.roughness = 0.55 if shape in ["can", "bottle", "jar"] else 0.85
	if shape == "can":
		body.metallic = 0.5
	if shape == "bottle":
		body.albedo_color.a = 0.92
	var band := StandardMaterial3D.new()
	band.albedo_color = Color(d.get("band", "#ffffff"))
	band.roughness = 0.9

	# Build from primitives into one ArrayMesh (2 surfaces: body + label band).
	var am := ArrayMesh.new()
	var round := shape in ["can", "bottle", "canister", "jar"]
	var main: PrimitiveMesh
	if round:
		var c := CylinderMesh.new()
		c.top_radius = size.x * 0.5 * (0.55 if shape == "bottle" else 1.0)
		c.bottom_radius = size.x * 0.5
		c.height = size.y
		c.radial_segments = 10
		c.rings = 1
		main = c
	else:
		var b := BoxMesh.new()
		b.size = size
		main = b
	_append(am, main, body, Vector3(0, size.y * 0.5, 0))
	# Label band around the middle (slightly larger so it shows).
	var label: PrimitiveMesh
	if round:
		var c2 := CylinderMesh.new()
		c2.top_radius = size.x * 0.51
		c2.bottom_radius = size.x * 0.51
		c2.height = size.y * 0.3
		c2.radial_segments = 10
		c2.rings = 1
		label = c2
	else:
		var b2 := BoxMesh.new()
		b2.size = Vector3(size.x * 1.02, size.y * 0.3, size.z * 1.02)
		label = b2
	_append(am, label, band, Vector3(0, size.y * (0.35 if shape == "bottle" else 0.5), 0))
	if shape == "bottle":
		var cap := CylinderMesh.new()
		cap.top_radius = size.x * 0.2
		cap.bottom_radius = size.x * 0.2
		cap.height = 0.03
		cap.radial_segments = 8
		cap.rings = 1
		_append(am, cap, band, Vector3(0, size.y + 0.015, 0))
	_meshes[id] = am
	return am


static func _append(am: ArrayMesh, prim: PrimitiveMesh, mat: Material, offset: Vector3) -> void:
	var arrays := prim.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i] += offset
	arrays[Mesh.ARRAY_VERTEX] = verts
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(am.get_surface_count() - 1, mat)
