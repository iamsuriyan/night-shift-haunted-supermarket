class_name StockRoom
extends Node3D
## Restocking. Delivery boxes wait on pallets against the back wall; tap a stack to pick up a
## box (12 of one product), carry it to a shelf section and tap the section to fill it.
## Shelves start each night thin, so stocking during prep is how you make quota: customers
## who find a product sold out just leave without it.

const BOX_ITEMS := 12
const BOX_SIZE := Vector3(0.5, 0.32, 0.4)
const AREA := Vector3(-6.0, 0, -9.4) ## back-left corner, against the back wall
const COLS := 5
const BOX_TEX := preload("res://assets/models/fixtures/box_cardboard.png")

var stock: StoreStock
var stacks: Array[BoxStack] = []
var slots: Array[ShelfSlot] = []
static var _box_mat: StandardMaterial3D


static func box_material() -> StandardMaterial3D:
	if _box_mat == null:
		_box_mat = StandardMaterial3D.new()
		_box_mat.albedo_texture = BOX_TEX
		_box_mat.roughness = 0.95
	return _box_mat


## A stack of delivery boxes of one product.
class BoxStack extends Interactable:
	var product := ""
	var boxes := 0
	var _mesh: MeshInstance3D
	var _tag: Label3D

	func setup(p: String, n: int) -> void:
		product = p
		boxes = n
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(BOX_SIZE.x, BOX_SIZE.y * 4, BOX_SIZE.z)
		c.shape = s
		c.position.y = BOX_SIZE.y * 2
		add_child(c)
		collision_layer = 1 | 2 # solid, and tappable
		_mesh = MeshInstance3D.new()
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mesh)
		_tag = Label3D.new()
		_tag.font = load("res://assets/fonts/ReenieBeanie.ttf")
		_tag.font_size = 64
		_tag.pixel_size = 0.0032
		_tag.modulate = Color(0.08, 0.06, 0.05)
		_tag.outline_size = 0
		_tag.double_sided = false
		add_child(_tag)
		_refresh()

	func can_interact(by: Player) -> bool:
		return boxes > 0 and by.box_product == ""

	func interact(by: Player) -> void:
		if not can_interact(by):
			return
		boxes -= 1
		by.pick_up_box(product, Upgrades.box_items())
		Sfx.play("bag_rustle", -4.0, 0.7)
		_refresh()

	func _refresh() -> void:
		label_key = tr("OBJ_TAKE_BOX") % tr("PRODUCT_" + product.to_upper())
		visible = boxes > 0
		if boxes <= 0:
			collision_layer = 0
			return
		_mesh.mesh = StockRoom.stack_mesh(boxes, hash(product))
		_tag.text = tr("PRODUCT_" + product.to_upper())
		_tag.position = Vector3(0, BOX_SIZE.y * boxes - 0.12, BOX_SIZE.z / 2 + 0.01)


## The tap target in front of one shelf section.
class ShelfSlot extends Interactable:
	var section: Dictionary
	var stock: StoreStock
	var _busy := false

	func can_interact(by: Player) -> bool:
		if _busy or by.box_product == "":
			return false
		var same: bool = section.product == by.box_product or section.count == 0
		return same and section.count < stock.capacity(section, by.box_product)

	func interact(by: Player) -> void:
		if not can_interact(by):
			return
		_busy = true
		var product := by.box_product
		var room: int = stock.capacity(section, product) - (int(section.count) if section.product == product else 0)
		var n := mini(room, by.box_left)
		# Items go on one at a time: it should feel like work.
		for i in n:
			stock.stock_section(section.index, product, 1)
			by.box_left -= 1
			if i % 3 == 0:
				Sfx.play("bag_rustle", -14.0, randf_range(1.2, 1.5))
			await get_tree().create_timer(0.07).timeout
			if not is_inside_tree():
				return
		if by.box_left <= 0:
			by.drop_box()
		_busy = false


## `n` boxes stacked, each a little crooked, in one mesh (one draw call per stack).
static func stack_mesh(n: int, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var src := BoxMesh.new()
	src.size = BOX_SIZE
	var a: Array = src.get_mesh_arrays()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in n:
		var x := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)),
			Vector3(rng.randf_range(-0.02, 0.02), BOX_SIZE.y * (k + 0.5), rng.randf_range(-0.02, 0.02)))
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in idx:
			st.set_normal(x.basis * norms[i])
			st.set_uv(uvs[i])
			st.add_vertex(x * verts[i])
	st.set_material(box_material())
	return st.commit()


func build(product_boxes: Dictionary) -> void:
	# Pallets under the whole delivery, then the stacks in rows of COLS.
	var pallet := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(COLS * 0.56 + 0.1, 0.14, 1.9)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.32, 0.22)
	wood.roughness = 0.9
	pm.material = wood
	pallet.mesh = pm
	pallet.position = AREA + Vector3((COLS - 1) * 0.28, 0.07, 0.6)
	pallet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pallet)
	var i := 0
	for p in product_boxes:
		var n := int(product_boxes[p])
		if n <= 0:
			continue
		var st := BoxStack.new()
		st.name = "Boxes_" + p
		st.position = AREA + Vector3((i % COLS) * 0.56, 0.14, (i / COLS) * 0.6)
		st.setup(p, mini(n, 4))
		add_child(st)
		stacks.append(st)
		i += 1


func build_slots(s: StoreStock) -> void:
	stock = s
	for sec in stock.sections:
		var slot := ShelfSlot.new()
		slot.section = sec
		slot.stock = stock
		slot.collision_layer = 2
		slot.label_key = "OBJ_STOCK_SHELF"
		var c := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.3, 1.7, sec.z1 - sec.z0)
		c.shape = shape
		c.position = Vector3(sec.x_face + sec.side * 0.05, 1.0, (sec.z0 + sec.z1) / 2)
		slot.add_child(c)
		add_child(slot)
		slots.append(slot)


func boxes_left() -> int:
	var n := 0
	for st in stacks:
		n += st.boxes
	return n
