class_name Exterior
extends Node3D
## Everything outside Lantern & Sons: brick shell and parapet, the front sidewalk and canopy,
## the parking lot that wraps around the building, the loading area out back, the road with
## the Route 13 bus shelter, a chain-link fence and the pines beyond it.
##
## Layout (metres, same space as Store): the store is x -7..7, z -10..10 (freezer room behind
## at x 2.3..6.7, z -13.6..-10). Lot: x -20..20, z -20..22. Sidewalk z 22..24, road z 24..31
## running along x (-40..40). Fence on the lot's sides and back; woods beyond.

const EXT := "res://assets/models/exterior/%s.glb"
const LOT := Rect2(-20, -20, 40, 42) ## x, z, w, d
const ROAD_Z := Vector2(24.0, 31.0)
const WALK_Z := Vector2(22.0, 24.0)
const ROAD_X := 40.0
const BUS_LANE_Z := 25.6
const SHELTER := Vector3(6.0, 0, 23.0)
const BUS_DOOR_X := 3.6 ## world x of the bus door when it stops
const PARAPET := 3.9
const TILE := 16.0 ## ground tiles: each only shades the few lights that reach it
const LAYER := 4 ## render layer 3: outdoor geometry (indoor lights skip it)
const LIGHT_MASK := LAYER

var bus: NightBus
var store: Store
var lights: Array[OmniLight3D] = []
var _batches := {} ## Vector2i tile -> MeshBatch
var _body: StaticBody3D
var _flicker := {} ## light -> seconds until next change


func build(s: Store) -> void:
	store = s
	_body = StaticBody3D.new()
	_body.name = "ExteriorStatic"
	add_child(_body)
	_build_ground()
	_build_shell()
	_build_props()
	_build_bounds()
	var mats := {
		"plain": MeshBatch.vertex_color_material(0.9),
		# No normal maps outside: big, dim surfaces where they cost a lot and show little.
		"asphalt": MeshBatch.pbr_material("asphalt_02", 4.0, 1.0, 0.0),
		"walk": MeshBatch.pbr_material("concrete_pavement", 2.5, 1.0, 0.0),
		"brick": MeshBatch.pbr_material("painted_brick", 2.5, 1.0, 0.0),
		"woods": MeshBatch.pbr_material("forest_ground_04", 3.0, 1.0, 0.0),
	}
	for t in _batches:
		var mi := MeshInstance3D.new()
		mi.name = "Ext_%d_%d" % [t.x, t.y]
		mi.mesh = _batches[t].build(mats)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_build_lights()
	for v in find_children("*", "VisualInstance3D", true, false):
		if not v is Light3D:
			(v as VisualInstance3D).layers = LAYER
	bus = NightBus.new()
	bus.name = "Bus"
	bus.stop_x = BUS_DOOR_X - NightBus.DOOR_LOCAL.x
	bus.position = Vector3(bus.stop_x, 0, BUS_LANE_Z)
	add_child(bus)
	for v in bus.find_children("*", "VisualInstance3D", true, false):
		if v is Light3D:
			(v as Light3D).light_cull_mask = LIGHT_MASK
		else:
			(v as VisualInstance3D).layers = LAYER


## True when a point is inside the building (sales floor or freezer).
static func is_indoors(p: Vector3) -> bool:
	if absf(p.x) < 7.0 and p.z > -10.0 and p.z < 10.0:
		return true
	return p.x > 2.3 and p.x < 6.7 and p.z > -13.6 and p.z <= -10.0


# ---------------------------------------------------------------- geometry helpers

func _batch(p: Vector3, tile := TILE) -> MeshBatch:
	var t := Vector3i(floori(p.x / tile), floori(p.z / tile), int(tile))
	if not _batches.has(t):
		_batches[t] = MeshBatch.new()
	return _batches[t]


## A flat slab from x0..x1, z0..z1 with its top at `top`, cut into TILE-sized pieces.
func _slab(key: String, x0: float, x1: float, z0: float, z1: float, top: float, tint := Color.WHITE,
		thick := 0.2, tile := TILE) -> void:
	var x := x0
	while x < x1 - 0.001:
		var xe := minf(x1, (floorf(x / tile) + 1.0) * tile)
		var z := z0
		while z < z1 - 0.001:
			var ze := minf(z1, (floorf(z / tile) + 1.0) * tile)
			var c := Vector3((x + xe) / 2, top - thick / 2, (z + ze) / 2)
			_batch(c, tile).add_box(Vector3(xe - x, thick, ze - z), c, tint, Basis(), key)
			z = ze
		x = xe


func _box(key: String, size: Vector3, center: Vector3, tint := Color.WHITE, collide := true) -> void:
	_batch(center).add_box(size, center, tint, Basis(), key)
	if collide:
		_collider(size, center)
	if key == "brick" and size.y >= PARAPET:
		# Full-height walls hide the lot from inside and the store from outside.
		var occ := OccluderInstance3D.new()
		var bo := BoxOccluder3D.new()
		bo.size = size + Vector3(0, -0.4, 0)
		occ.occluder = bo
		occ.position = center + Vector3(0, -0.2, 0)
		add_child(occ)


func _collider(size: Vector3, center: Vector3, body: StaticBody3D = null) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = center
	(body if body else _body).add_child(col)


func _model(name: String, pos: Vector3, rot_y := 0.0, scale := 1.0) -> Node3D:
	var n: Node3D = (load(EXT % name) as PackedScene).instantiate()
	n.position = pos
	n.rotation_degrees.y = rot_y
	n.scale = Vector3.ONE * scale
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


## Many copies of one model in a single draw call per surface.
func _multi(name: String, xforms: Array[Transform3D], fence := false) -> void:
	var src: Node3D = (load(EXT % name) as PackedScene).instantiate()
	var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: Mesh = mi.mesh
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = name.capitalize() + "s"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if fence:
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s)
			if m and m.resource_name == "fence":
				var f := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				f.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				f.alpha_scissor_threshold = 0.5
				f.cull_mode = BaseMaterial3D.CULL_DISABLED
				mesh.surface_set_material(s, f) # the fence mesh is only used here
	add_child(mmi)
	src.free()


# ---------------------------------------------------------------- build

func _build_ground() -> void:
	# Woods floor all round the lot and road (not under them: tiles stay small near the store).
	var wc := Color(0.55, 0.55, 0.5)
	_slab("woods", -60, 60, -45, LOT.position.y, -0.03, wc, 0.3, 40.0)
	_slab("woods", -60, 60, ROAD_Z.y, 55, -0.03, wc, 0.3, 40.0)
	_slab("woods", -60, LOT.position.x, LOT.position.y, ROAD_Z.y, -0.03, wc, 0.3, 40.0)
	_slab("woods", LOT.end.x, 60, LOT.position.y, ROAD_Z.y, -0.03, wc, 0.3, 40.0)
	# Asphalt lot around the building (the store's own floor covers x -7..7, z -10..10).
	var asphalt := Color(0.62, 0.62, 0.6)
	_slab("asphalt", LOT.position.x, LOT.end.x, LOT.position.y, -13.8, 0.0, asphalt)
	_slab("asphalt", LOT.position.x, -7.3, -13.8, 13.5, 0.0, asphalt)
	_slab("asphalt", 7.3, LOT.end.x, -13.8, 13.5, 0.0, asphalt)
	_slab("asphalt", -7.3, 2.1, -13.8, -10.3, 0.0, asphalt)
	_slab("asphalt", 6.9, 7.3, -13.8, -10.3, 0.0, asphalt)
	_slab("asphalt", LOT.position.x, LOT.end.x, 13.5, WALK_Z.x, 0.0, asphalt)
	# Front sidewalk under the canopy (customers walk it, so it's part of the store's navmesh).
	_slab("walk", -9.0, 9.0, 10.3, 13.5, 0.02, Color(0.75, 0.75, 0.72))
	_collider(Vector3(18, 0.2, 3.5), Vector3(0, -0.08, 11.85), store._body)
	# Street sidewalk and road.
	_slab("walk", -ROAD_X, ROAD_X, WALK_Z.x, WALK_Z.y, 0.06, Color(0.75, 0.75, 0.72))
	_slab("asphalt", -ROAD_X, ROAD_X, ROAD_Z.x, ROAD_Z.y, -0.01, Color(0.42, 0.42, 0.42))
	_collider(Vector3(120, 0.4, 120), Vector3(0, -0.23, 5))
	# Paint: parking bays in front, a dashed centre line, the bus stop box.
	var paint := Color(0.75, 0.72, 0.55)
	for row in [[14.5, 19.0]]:
		for i in range(-6, 7):
			var x := i * 2.8
			if absf(x) < 2.0:
				continue
			_batch(Vector3(x, 0, 16)).add_box(Vector3(0.1, 0.01, row[1] - row[0]), Vector3(x, 0.005, (row[0] + row[1]) / 2), paint)
	for i in range(-13, 14):
		var x := i * 3.0
		_batch(Vector3(x, 0, 27.5)).add_box(Vector3(1.5, 0.01, 0.12), Vector3(x, 0.0, ROAD_Z.x + (ROAD_Z.y - ROAD_Z.x) / 2), paint)
	_batch(Vector3(BUS_DOOR_X, 0, 24.2)).add_box(Vector3(12.0, 0.01, 0.15), Vector3(BUS_DOOR_X - 1.0, 0.0, 24.25), Color(0.8, 0.7, 0.2))


func _build_shell() -> void:
	# Brick skin and parapet around the store's outside, 0.2 m proud of its walls.
	var t := Color(0.85, 0.82, 0.76)
	var h := PARAPET
	_box("brick", Vector3(5.8, h, 0.2), Vector3(-4.4, h / 2, 10.2), t)
	_box("brick", Vector3(5.8, h, 0.2), Vector3(4.4, h / 2, 10.2), t)
	_box("brick", Vector3(3.0, h - 2.5, 0.2), Vector3(0, 2.5 + (h - 2.5) / 2, 10.2), t, false)
	_box("brick", Vector3(0.2, h, 20.6), Vector3(-7.2, h / 2, 0), t)
	_box("brick", Vector3(0.2, h, 20.6), Vector3(7.2, h / 2, 0), t)
	_box("brick", Vector3(9.4, h, 0.2), Vector3(-2.6, h / 2, -10.2), t)
	_box("brick", Vector3(0.4, h, 0.2), Vector3(7.1, h / 2, -10.2), t)
	_box("brick", Vector3(0.2, h, 3.6), Vector3(2.2, h / 2, -11.9), t)
	_box("brick", Vector3(0.2, h, 3.6), Vector3(6.8, h / 2, -11.9), t)
	_box("brick", Vector3(4.8, h, 0.2), Vector3(4.5, h / 2, -13.7), t)
	# Roof deck (seen only from a distance, over the parapet).
	_box("plain", Vector3(14.4, 0.1, 20.4), Vector3(0, 3.45, 0), Color(0.08, 0.08, 0.08), false)
	# A steel back door that doesn't open, and a step.
	_box("plain", Vector3(1.0, 2.1, 0.05), Vector3(-3.0, 1.05, -10.32), Color(0.22, 0.24, 0.24), false)
	_box("walk", Vector3(1.6, 0.15, 1.0), Vector3(-3.0, 0.075, -10.8), Color(0.7, 0.7, 0.68))


func _build_props() -> void:
	_model("canopy", Vector3(0, 0, 10.3))
	_collider(Vector3(0.12, 3.1, 0.12), Vector3(-2.35, 1.55, 11.98))
	_collider(Vector3(0.12, 3.1, 0.12), Vector3(2.35, 1.55, 11.98))
	_model("store_sign", Vector3(0, 3.85, 10.32))
	_model("open_sign", Vector3(-2.6, 1.55, 10.31))
	# Street furniture.
	_model("shelter", SHELTER)
	_collider(Vector3(3.6, 2.0, 0.1), SHELTER + Vector3(0, 1.0, -0.8))
	_collider(Vector3(0.2, 2.0, 1.6), SHELTER + Vector3(-1.75, 1.0, 0))
	_model("stop_sign", Vector3(BUS_DOOR_X - 1.4, 0.06, 23.6))
	_collider(Vector3(0.1, 2.9, 0.1), Vector3(BUS_DOOR_X - 1.4, 1.45, 23.6))
	_model("streetlight", Vector3(-7.6, 0, 17.0))
	_collider(Vector3(0.5, 3.0, 0.5), Vector3(-7.6, 1.5, 17.0))
	_model("streetlight", Vector3(9.0, 0.06, 23.1), 180.0)
	_collider(Vector3(0.5, 3.0, 0.5), Vector3(9.0, 1.5, 23.1))
	_model("streetlight", Vector3(-14.0, 0, -8.0), -90.0)
	_collider(Vector3(0.5, 3.0, 0.5), Vector3(-14.0, 1.5, -8.0))
	# A car nobody has come back for, and the dumpster out back.
	_model("car", Vector3(-11.2, 0, 16.8), 92.0)
	_collider(Vector3(1.9, 1.4, 4.9), Vector3(-11.2, 0.7, 16.8))
	_model("car", Vector3(12.5, 0, -3.0), 175.0)
	_collider(Vector3(4.9, 1.4, 1.9), Vector3(12.5, 0.7, -3.0))
	_model("dumpster", Vector3(-5.2, 0, -11.4))
	_collider(Vector3(1.9, 1.3, 1.3), Vector3(-5.2, 0.65, -11.4))
	# Fence round the lot (sides and back) and along the woods beyond the sidewalk.
	var fx: Array[Transform3D] = []
	var x := LOT.position.x + 1.5
	while x < LOT.end.x:
		fx.append(Transform3D(Basis(), Vector3(x, 0, LOT.position.y)))
		x += 3.0
	for side in [-1.0, 1.0]:
		var z := LOT.position.y + 1.5
		while z < WALK_Z.x:
			fx.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(side * LOT.end.x, 0, z)))
			z += 3.0
		var xs := absf(LOT.end.x) + 1.5
		while xs < ROAD_X:
			fx.append(Transform3D(Basis(), Vector3(side * xs, 0, WALK_Z.x - 0.1)))
			xs += 3.0
	_multi("fence", fx, true)
	# Pines: a ring of woods outside the fence and across the road.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1313
	var px: Array[Transform3D] = []
	for i in 150:
		var p := Vector3(rng.randf_range(-48, 48), 0, rng.randf_range(-36, 50))
		var in_lot := p.x > LOT.position.x - 1.5 and p.x < LOT.end.x + 1.5 and p.z > LOT.position.y - 1.5 and p.z < ROAD_Z.y + 1.5
		var on_street := p.z > WALK_Z.x - 1.5 and p.z < ROAD_Z.y + 1.5
		if in_lot or on_street:
			continue
		var s := rng.randf_range(0.8, 1.6)
		px.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.3), s)), p))
	_multi("pine", px)


## Invisible walls: the fence lines, the far side of the road, the road's ends.
func _build_bounds() -> void:
	var w := LOT.end.x
	_collider(Vector3(2 * w, 3, 0.3), Vector3(0, 1.5, LOT.position.y))
	for side in [-1.0, 1.0]:
		_collider(Vector3(0.3, 3, WALK_Z.x - LOT.position.y), Vector3(side * w, 1.5, (LOT.position.y + WALK_Z.x) / 2))
		_collider(Vector3(ROAD_X - w, 3, 0.3), Vector3(side * (w + ROAD_X) / 2, 1.5, WALK_Z.x - 0.1))
		_collider(Vector3(0.3, 3, ROAD_Z.y - WALK_Z.x + 1), Vector3(side * ROAD_X, 1.5, (WALK_Z.x + ROAD_Z.y) / 2))
	_collider(Vector3(2 * ROAD_X, 3, 0.3), Vector3(0, 1.5, ROAD_Z.y + 0.5))


func _build_lights() -> void:
	var sodium := Color(1.0, 0.55, 0.22)
	_light(Vector3(-5.9, 5.4, 17.0), sodium, 3.2, 15.0, true)
	_light(Vector3(7.3, 5.4, 23.1), sodium, 2.6, 12.0, false)
	_light(Vector3(-14.0, 5.4, -6.3), sodium, 2.2, 12.0, true)
	# Under the canopy: this one also reaches in through the glass doors.
	_light(Vector3(0, 2.9, 11.2), Color(0.75, 0.85, 1.0), 1.0, 6.0, false).light_cull_mask = 0xFFFFF
	_light(Vector3(-3.0, 2.55, -10.75), Color(1.0, 0.8, 0.5), 0.9, 7.0, true) # caged bulb, back door
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	var bm := StandardMaterial3D.new()
	bm.emission_enabled = true
	bm.emission = Color(1.0, 0.8, 0.5)
	bm.emission_energy_multiplier = 3.0
	sm.material = bm
	bulb.mesh = sm
	bulb.position = Vector3(-3.0, 2.55, -10.4)
	add_child(bulb)


func _light(pos: Vector3, col: Color, energy: float, rng: float, flickers: bool) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.0
	l.light_cull_mask = LIGHT_MASK
	add_child(l)
	lights.append(l)
	if flickers:
		_flicker[l] = randf_range(2.0, 8.0)
	return l


func _process(delta: float) -> void:
	for l: OmniLight3D in _flicker:
		_flicker[l] -= delta
		if _flicker[l] <= 0.0:
			l.visible = not l.visible if randf() < 0.85 else true
			_flicker[l] = randf_range(0.03, 0.2) if not l.visible else (randf_range(0.04, 0.3) if randf() < 0.4 else randf_range(3.0, 12.0))
