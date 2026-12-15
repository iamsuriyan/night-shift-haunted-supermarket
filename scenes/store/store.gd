class_name Store
extends Node3D
## Main floor of Lantern & Sons (greybox until CC0 art is in).
## Builds geometry (batched), shelves with stockable sections, the checkout counter,
## monitors, the freezer door, lights and the navigation mesh. Exposes anchor points.
##
## Layout (metres): x -7..7, z -10..10. Entrance at +z (x -1.5..1.5).
## Checkout counter front-left; shelves mid-store; freezer at the back-right.

const W := 14.0
const D := 20.0
const H := 3.2
const SHELF_X := [-4.5, -1.5, 1.5, 4.5]
const SHELF_Z0 := -6.5
const SHELF_Z1 := 2.0
const SECTIONS_PER_FACE := 4
const TIER_Y := [0.14, 0.72, 1.3]

# Anchor points (world space; the store sits at the origin).
const ENTRANCE_OUT := Vector3(0, 0, 12.0)
const ENTRANCE_IN := Vector3(0, 0, 8.6)
const CASHIER_POINT := Vector3(-5.9, 0, 6.1)
const QUEUE := [Vector3(-3.0, 0, 6.8), Vector3(-2.3, 0, 7.9), Vector3(-1.6, 0, 8.9), Vector3(-0.6, 0, 9.4)]
const COUNTER_TOP := 0.95
const BELT_Z := Vector2(6.5, 7.9) ## z-range where customers set items down
const SCANNER_Z := Vector2(5.65, 6.2)
const BAG_Z := Vector2(4.0, 5.4)
const COUNTER_X := Vector2(-4.6, -3.6)
const COUNTER_Z := Vector2(3.05, 8.05) ## the checkout model's footprint (runs under the monitors)
const FIXTURES := "res://assets/models/fixtures/%s.glb"
const DECALS := preload("res://assets/models/fixtures/decals.png")

var stock: StoreStock
var monitors: Monitors
var freezer_door: Door
var nav_region: NavigationRegion3D
var flicker_light: OmniLight3D
var entrance: EntranceDoors
var exterior: Exterior
var stock_room: StockRoom
var env: Environment
var lights: Array[OmniLight3D] = []
var _flicker_t := 0.0
var _lenses: Array[StandardMaterial3D] = []
## Geometry is batched per zone so each mesh only receives nearby lights
## (the Mobile renderer caps lights per mesh at 8).
var _batches := {"front": MeshBatch.new(), "mid": MeshBatch.new(), "back": MeshBatch.new()}
var _body: StaticBody3D

const C_FLOOR := Color(0.33, 0.34, 0.31)
const C_WALL := Color(0.55, 0.57, 0.5)
const C_CEIL := Color(0.18, 0.18, 0.18)
const C_SHELF := Color(0.45, 0.44, 0.42)
const C_SHELF_DARK := Color(0.3, 0.3, 0.3)
const C_COUNTER := Color(0.24, 0.21, 0.19)
const C_STEEL := Color(0.62, 0.65, 0.67)


func _ready() -> void:
	nav_region = NavigationRegion3D.new()
	nav_region.name = "Nav"
	add_child(nav_region)
	_body = StaticBody3D.new()
	_body.name = "Static"
	nav_region.add_child(_body)

	_build_shell()
	_build_shelves()
	_build_checkout()
	_build_back()
	var mats := {
		"plain": MeshBatch.vertex_color_material(),
		"floor": MeshBatch.pbr_material("old_linoleum_flooring_01", 2.4, 1.0, 0.6),
		"ceiling": MeshBatch.pbr_material("ceiling_interior", 2.4, 1.0, 1.0),
		"wall": MeshBatch.pbr_material("painted_concrete_02", 2.0, 1.0, 1.0),
		"back_wall": MeshBatch.pbr_material("peeling_painted_wall", 2.5, 1.0, 1.0),
		"metal": MeshBatch.pbr_material("metal_plate_02", 1.5, 0.9, 0.4),
		"counter": MeshBatch.pbr_material("linoleum_brown", 1.0, 0.7, 0.4),
	}
	for zone in _batches:
		var mi := MeshInstance3D.new()
		mi.name = "Batched_" + zone
		mi.mesh = _batches[zone].build(mats)
		nav_region.add_child(mi)

	stock = StoreStock.new()
	stock.name = "Stock"
	add_child(stock)
	stock.setup(_make_sections())
	stock_room = StockRoom.new()
	stock_room.name = "StockRoom"
	add_child(stock_room)
	stock_room.build_slots(stock)

	_build_lights()
	_build_environment()
	exterior = Exterior.new()
	exterior.name = "Exterior"
	add_child(exterior)
	exterior.build(self)
	# Indoor lights stop at the walls (no shadows on mobile, so they'd shine through onto the lot).
	for l in find_children("*", "Light3D", true, false):
		if not exterior.is_ancestor_of(l):
			(l as Light3D).light_cull_mask &= ~Exterior.LAYER
	# The entrance sits in both worlds.
	for v in entrance.find_children("*", "VisualInstance3D", true, false):
		(v as VisualInstance3D).layers |= Exterior.LAYER
	_bake_nav()


## Solid box: batched visual + collider.
func _batch_for(z: float) -> MeshBatch:
	return _batches["front"] if z > 3.0 else (_batches["mid"] if z > -4.0 else _batches["back"])


func _add(size: Vector3, center: Vector3, color: Color) -> void:
	var key := _surface_key(color)
	# Textured surfaces: the texture carries the colour; vertex colour only tints.
	var tint := color
	match key:
		"floor": tint = Color(0.9, 0.9, 0.85)
		"ceiling": tint = Color(0.55, 0.55, 0.52)
		"wall": tint = Color(0.78, 0.82, 0.74)
		"back_wall": tint = Color(0.7, 0.72, 0.66)
		"metal": tint = Color(0.95, 0.95, 0.92) if color == C_SHELF else Color(0.6, 0.6, 0.6)
		"counter": tint = Color(0.85, 0.8, 0.75)
	_batch_for(center.z).add_box(size, center, tint, Basis(), key)


func _surface_key(color: Color) -> String:
	if color == C_FLOOR: return "floor"
	if color == C_CEIL: return "ceiling"
	if color == C_WALL: return "wall"
	if color == C_SHELF or color == C_SHELF_DARK or color == C_STEEL: return "metal"
	if color == C_COUNTER: return "counter"
	return "plain"


func _solid(size: Vector3, center: Vector3, color: Color, collide := true) -> void:
	_add(size, center, color)
	if collide:
		_collider(size, center)


## Invisible collision box (the visual comes from a fixture model).
func _collider(size: Vector3, center: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = center
	_body.add_child(col)


## Instance a Blender-built fixture (tools/blender_fixtures.py). Shadows off: mobile budget.
func _fixture(name: String, pos: Vector3) -> Node3D:
	var n: Node3D = (load(FIXTURES % name) as PackedScene).instantiate()
	n.position = pos
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


func _build_shell() -> void:
	# Floor, ceiling and side walls in three z-slices (front 3..10.3, mid -4..3, back -10..-4).
	for slice in [[3.0, 10.3], [-4.0, 3.0], [-10.0, -4.0]]:
		var zc: float = (slice[0] + slice[1]) / 2
		var len: float = slice[1] - slice[0]
		_solid(Vector3(W, 0.2, len), Vector3(0, -0.1, zc), C_FLOOR)
		var wl: float = minf(len, 10.0 - slice[0]) if slice[1] > 10.0 else len
		var wz: float = slice[0] + wl / 2
		_solid(Vector3(W, 0.2, wl), Vector3(0, H + 0.1, wz), C_CEIL, false)
		_solid(Vector3(0.2, H, wl), Vector3(-W / 2, H / 2, wz), C_WALL)
		_solid(Vector3(0.2, H, wl), Vector3(W / 2, H / 2, wz), C_WALL)
	_solid(Vector3(5.5, H, 0.2), Vector3(-4.25, H / 2, D / 2), C_WALL)
	_solid(Vector3(5.5, H, 0.2), Vector3(4.25, H / 2, D / 2), C_WALL)
	_solid(Vector3(3.0, 0.7, 0.2), Vector3(0, H - 0.35, D / 2), C_WALL)
	# Automatic sliding doors in the 3 m gap.
	entrance = EntranceDoors.new()
	entrance.name = "Entrance"
	entrance.position = Vector3(0, 0, D / 2)
	add_child(entrance)
	_build_trim()


## Baseboards, the store sign, posters and aisle markers.
func _build_trim() -> void:
	var base := Color(0.07, 0.065, 0.06)
	for sx in [-1, 1]:
		_add(Vector3(0.02, 0.1, D), Vector3(sx * (W / 2 - 0.11), 0.05, 0), base)
	_add(Vector3(10.8, 0.1, 0.02), Vector3(-1.6, 0.05, -D / 2 + 0.11), base)
	_add(Vector3(1.8, 0.1, 0.02), Vector3(6.1, 0.05, -D / 2 + 0.11), base)
	for sx in [-1, 1]:
		_add(Vector3(5.5, 0.1, 0.02), Vector3(sx * 4.25, 0.05, D / 2 - 0.11), base)
	_decal(Rect2(512, 0, 512, 128), Vector2(3.2, 0.8), Vector3(-1.6, 2.45, -D / 2 + 0.11), 0.0)
	_decal(Rect2(0, 128, 256, 384), Vector2(0.3, 0.45), Vector3(-3.2, 1.45, D / 2 - 0.11), 180.0)
	_decal(Rect2(256, 128, 256, 384), Vector2(0.3, 0.45), Vector3(-W / 2 + 0.11, 1.6, 4.6), 90.0)
	for i in SHELF_X.size():
		for wx in [-0.18, 0.18]: # hanging wires
			_add(Vector3(0.006, H - 2.52, 0.006), Vector3(SHELF_X[i] + wx, (H + 2.52) / 2, SHELF_Z1 + 0.05), base)
		for side in [0.0, 180.0]:
			var z := SHELF_Z1 + 0.06 if side == 0.0 else SHELF_Z1 + 0.04
			_decal(Rect2(512 + i * 128, 384, 128, 128), Vector2(0.45, 0.45), Vector3(SHELF_X[i], 2.3, z), side)


## A sign or poster cut from decals.png (rect in pixels), facing rot_y degrees from +z.
func _decal(rect: Rect2, size: Vector2, pos: Vector3, rot_y: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = DECALS
	m.uv1_scale = Vector3(rect.size.x / 1024.0, rect.size.y / 512.0, 1)
	m.uv1_offset = Vector3(rect.position.x / 1024.0, rect.position.y / 512.0, 0)
	m.roughness = 0.85
	var q := QuadMesh.new()
	q.size = size
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = pos
	mi.rotation_degrees.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_shelves() -> void:
	var length := SHELF_Z1 - SHELF_Z0
	var zc := (SHELF_Z0 + SHELF_Z1) / 2
	for x in SHELF_X:
		_fixture("gondola", Vector3(x, 0, zc))
		_collider(Vector3(0.9, 0.12, length), Vector3(x, 0.06, zc))
		_collider(Vector3(0.12, 1.85, length), Vector3(x, 0.95, zc))


func _make_sections() -> Array:
	var out := []
	var length := SHELF_Z1 - SHELF_Z0
	var seg := length / SECTIONS_PER_FACE
	var idx := 0
	for xi in SHELF_X.size():
		var x: float = SHELF_X[xi]
		for side in [-1, 1]:
			for s in SECTIONS_PER_FACE:
				var z0 := SHELF_Z0 + s * seg
				out.append({
					"index": idx, "unit": xi, "side": side,
					"x_face": x + side * 0.28, "z0": z0 + 0.06, "z1": z0 + seg - 0.06,
					"front": Vector3(x + side * 1.05, 0, z0 + seg / 2),
					"product": "", "count": 0,
				})
				idx += 1
	return out


func _build_checkout() -> void:
	# Counter, belt, scanner, bagging tray, register, card reader and lane sign: one model.
	var cx := (COUNTER_X.x + COUNTER_X.y) / 2
	_fixture("checkout", Vector3(cx, 0, 5.95)).name = "Checkout"
	_collider(Vector3(1.0, COUNTER_TOP, COUNTER_Z.y - COUNTER_Z.x),
		Vector3(cx, COUNTER_TOP / 2, (COUNTER_Z.x + COUNTER_Z.y) / 2))
	# Red laser glow on the scanner window.
	var laser := OmniLight3D.new()
	laser.light_color = Color(1.0, 0.1, 0.08)
	laser.light_energy = 0.35
	laser.omni_range = 0.6
	laser.position = Vector3(cx, COUNTER_TOP + 0.12, (SCANNER_Z.x + SCANNER_Z.y) / 2)
	add_child(laser)
	# Tap target to step behind the register: covers the cashier side of the counter.
	var reg := Interactable.new()
	reg.name = "Register"
	reg.label_key = "OBJ_REGISTER"
	reg.collision_layer = 2
	var rc := CollisionShape3D.new()
	var rs := BoxShape3D.new()
	rs.size = Vector3(2.0, 2.2, 4.4) # whole counter, up to head height
	rc.shape = rs
	reg.add_child(rc)
	reg.position = Vector3(-4.4, 1.1, 5.9)
	add_child(reg)
	# Monitor bank on the far end of the counter, angled toward the cashier.
	monitors = Monitors.new()
	monitors.cameras = [
		[Vector3(-6.4, 2.95, 9.4), Vector3(0.5, 0.6, -3.0), "SALES FLOOR"],
		[Vector3(6.4, 2.95, -9.5), Vector3(1.0, 0.4, -2.0), "BACK / COOLER"],
	]
	monitors.name = "Monitors"
	monitors.position = Vector3(-4.1, COUNTER_TOP, 3.35)
	# Screens face local +z: turn them toward the cashier's spot behind the counter.
	var to_cashier := CASHIER_POINT - monitors.position
	monitors.rotation.y = atan2(to_cashier.x, to_cashier.z)
	add_child(monitors)
	# Rule sheet taped to the wall behind the cashier's left shoulder.
	var rules := Interactable.new()
	rules.name = "RuleSheet"
	rules.label_key = "OBJ_RULES"
	add_child(rules)
	var paper := MeshInstance3D.new()
	var pm := QuadMesh.new()
	pm.size = Vector2(0.3, 0.4)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = load("res://assets/models/fixtures/rule_sheet.png")
	pmat.roughness = 0.9
	pm.material = pmat
	paper.mesh = pm
	paper.rotation_degrees = Vector3(0, 90, -2.5) # facing into the store, taped up a bit crooked
	paper.position.x = 0.012
	rules.add_child(paper)
	var pc := CollisionShape3D.new()
	var ps := BoxShape3D.new()
	ps.size = Vector3(0.06, 0.45, 0.35)
	pc.shape = ps
	rules.add_child(pc)
	rules.position = Vector3(-6.88, 1.5, 7.0)


func _build_back() -> void:
	# Walk-in freezer: a cold box room behind the back wall, door at x = 4.5.
	_solid(Vector3(0.2, H, 3.5), Vector3(2.4, H / 2, -11.75), C_STEEL)
	_solid(Vector3(0.2, H, 3.5), Vector3(6.6, H / 2, -11.75), C_STEEL)
	_solid(Vector3(4.4, H, 0.2), Vector3(4.5, H / 2, -13.5), C_STEEL)
	_solid(Vector3(4.4, 0.2, 3.5), Vector3(4.5, H + 0.1, -11.75), C_STEEL, false)
	_solid(Vector3(4.4, 0.2, 3.5), Vector3(4.5, -0.1, -11.75), C_STEEL)
	# Back wall split around the freezer door gap (x 3.8..5.2).
	_solid(Vector3(10.8, H, 0.2), Vector3(-1.6, H / 2, -D / 2), C_WALL)
	_solid(Vector3(1.8, H, 0.2), Vector3(6.1, H / 2, -D / 2), C_WALL)
	_solid(Vector3(1.4, H - 2.3, 0.2), Vector3(4.5, 2.3 + (H - 2.3) / 2, -D / 2), C_WALL)
	freezer_door = Door.new()
	freezer_door.name = "FreezerDoor"
	freezer_door.door_id = &"freezer"
	freezer_door.label_key = "OBJ_FREEZER"
	freezer_door.size = Vector3(1.4, 2.3, 0.1)
	freezer_door.color = C_STEEL
	freezer_door.model = FIXTURES % "freezer_door"
	freezer_door.position = Vector3(3.8, 0, -D / 2) # hinge on the left edge
	add_child(freezer_door)
	# Cold light inside the freezer.
	var cold := OmniLight3D.new()
	cold.position = Vector3(4.5, 2.6, -11.8)
	cold.light_color = Color(0.6, 0.8, 1.0)
	cold.light_energy = 0.6
	cold.omni_range = 4.0
	add_child(cold)


func _build_lights() -> void:
	# lights[0] hangs over the cashier's side so the counter face toward the player is lit.
	var positions := [Vector3(-5.3, 3.0, 6.0), Vector3(0, 3.0, 4.5), Vector3(-3, 3.0, -2),
		Vector3(3, 3.0, -2), Vector3(3, 3.0, 6.0), Vector3(4.5, 3.0, -8.4), Vector3(-3, 3.0, -8.4)]
	for i in positions.size():
		var l := OmniLight3D.new()
		l.position = positions[i]
		l.omni_range = 7.5
		l.light_energy = 0.9
		l.light_color = Color(0.85, 1.0, 0.9)
		add_child(l)
		lights.append(l)
		# The fluorescent panel it hangs from; its lens goes dark with the light.
		var t := _fixture("troffer", Vector3(l.position.x, H, l.position.z))
		var mi: MeshInstance3D = t.find_children("*", "MeshInstance3D", true, false)[0]
		var lens := (mi.get_active_material(1) as StandardMaterial3D).duplicate() as StandardMaterial3D
		mi.set_surface_override_material(1, lens)
		_lenses.append(lens)
	# The register lamp is warmer: the one spot in the store that feels like yours.
	lights[0].light_color = Color(1.0, 0.86, 0.66)
	lights[0].light_energy = 1.0
	flicker_light = lights[5]


func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_color = Color(0.08, 0.09, 0.1)
	env.ambient_light_energy = 0.4
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.06, 0.06)
	env.fog_density = 0.04
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)


func _bake_nav() -> void:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.35
	nm.agent_height = 1.7
	nm.agent_max_climb = 0.05 # shelf plinths (0.12 m) must not be walkable
	nm.cell_size = 0.1
	nm.cell_height = 0.1
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nav_region.navigation_mesh = nm
	nav_region.bake_navigation_mesh(false)


func _process(delta: float) -> void:
	for i in _lenses.size():
		_lenses[i].emission_energy_multiplier = 1.6 if lights[i].visible else 0.0
	# The light by the freezer never quite works.
	_flicker_t -= delta
	if flicker_light and _flicker_t <= 0.0:
		flicker_light.visible = randf() > 0.3
		_flicker_t = randf_range(0.03, 0.6) if flicker_light.visible else randf_range(0.02, 0.15)


## Which part of the counter a world-space point is over: "belt", "scanner", "bag" or "".
static func counter_zone(p: Vector3) -> String:
	if p.x < COUNTER_X.x - 0.05 or p.x > COUNTER_X.y + 0.05:
		return ""
	if p.z >= SCANNER_Z.x and p.z <= SCANNER_Z.y:
		return "scanner"
	if p.z >= BELT_Z.x and p.z <= BELT_Z.y + 0.1:
		return "belt"
	if p.z >= BAG_Z.x - 0.1 and p.z <= BAG_Z.y:
		return "bag"
	return "counter"
