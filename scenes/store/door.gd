class_name Door
extends Interactable
## Hinged door (hinge at local origin, door extends along +x). Tap to open/close.
## Emits EventBus.door_opened/closed with its id; `open_time` tracks how long it's been open.

@export var door_id: StringName = &"door"
@export var size := Vector3(1.0, 2.2, 0.08)
@export var color := Color(0.6, 0.6, 0.6)
@export var open_angle := -100.0
## Optional model (hinge at origin, leaf along +x) replacing the plain box.
@export var model := ""

var is_open := false
var open_time := 0.0
var locked := false
var _pivot: Node3D
var _tween: Tween


func _ready() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	if model != "":
		var leaf: Node3D = (load(model) as PackedScene).instantiate()
		_pivot.add_child(leaf)
		_add_collider(Vector3(size.x / 2, size.y / 2, 0))
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.6
	m.roughness = 0.35
	bm.material = m
	mi.mesh = bm
	mi.position = Vector3(size.x / 2, size.y / 2, 0)
	_pivot.add_child(mi)
	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.05, 0.3, 0.06)
	hm.material = m
	handle.mesh = hm
	handle.position = Vector3(size.x - 0.12, 1.05, 0.07)
	_pivot.add_child(handle)
	_add_collider(mi.position)


## The collider lives on this body but must follow the leaf: set_open() swings it.
func _add_collider(pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	col.name = "Col"
	var bs := BoxShape3D.new()
	bs.size = size + Vector3(0, 0, 0.1)
	col.shape = bs
	col.position = pos
	add_child(col)


func interact(by: Player) -> void:
	if locked:
		super.interact(by)
		return
	set_open(not is_open)
	used.emit(by)


func set_open(v: bool) -> void:
	if v == is_open:
		return
	is_open = v
	open_time = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_pivot, "rotation_degrees:y", open_angle if v else 0.0, 0.45)
	var col: CollisionShape3D = get_node("Col")
	# Swing the collider with the leaf (rotate about the hinge).
	var ang := deg_to_rad(open_angle if v else 0.0)
	col.position = Vector3(cos(ang) * size.x / 2, size.y / 2, -sin(ang) * size.x / 2)
	col.rotation.y = ang
	if v:
		EventBus.door_opened.emit(door_id)
	else:
		EventBus.door_closed.emit(door_id)


func _process(delta: float) -> void:
	if is_open:
		open_time += delta
