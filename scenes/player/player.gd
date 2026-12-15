class_name Player
extends CharacterBody3D
## First-person cashier. Movement comes from the touch joystick (move_input) or
## keyboard on desktop; looking comes from touch swipes (look()) or the mouse.

@export var walk_speed := 2.4
@export var look_sensitivity := 0.18 ## degrees per pixel
@export var interact_distance := 2.2

var move_input := Vector2.ZERO
var mode := "walk" ## walk | station | dead
var carrying := "" ## e.g. "bone"
var box_product := "" ## the delivery box in your arms, if any
var box_left := 0
var _box_view: Node3D
var _station_yaw := 0.0
var head: Node3D
var camera: Camera3D
var ray: RayCast3D
var flashlight: SpotLight3D
var _pitch := 0.0
var _bob_time := 0.0


func _ready() -> void:
	add_to_group("player")
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.7
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.85
	add_child(col)

	head = Node3D.new()
	head.position.y = 1.6
	add_child(head)

	camera = Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.05
	camera.current = true
	head.add_child(camera)

	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -interact_distance)
	ray.collide_with_areas = true
	ray.collision_mask = 1 | 2 # world + interaction volumes (not checkout items)
	camera.add_child(ray)

	flashlight = SpotLight3D.new()
	flashlight.spot_range = 9.0
	flashlight.spot_angle = 24.0
	flashlight.light_energy = 2.5
	flashlight.light_color = Color(1.0, 0.93, 0.8)
	flashlight.shadow_enabled = false # real-time shadows cost ~25 FPS on Mali-G615; revisit with a quality setting
	flashlight.visible = false
	flashlight.position = Vector3(0.15, -0.1, 0)
	camera.add_child(flashlight)


func look(delta_px: Vector2) -> void:
	if mode == "dead":
		return
	rotate_y(deg_to_rad(-delta_px.x * look_sensitivity))
	if mode == "station":
		# Behind the counter you can turn your head, not your whole body.
		var rel := wrapf(rotation_degrees.y - _station_yaw, -180.0, 180.0)
		rotation_degrees.y = _station_yaw + clampf(rel, -110.0, 110.0)
	_pitch = clampf(_pitch - delta_px.y * look_sensitivity, -85.0, 85.0)
	head.rotation_degrees.x = _pitch


func enter_station(pos: Vector3, yaw_deg: float) -> void:
	mode = "station"
	move_input = Vector2.ZERO
	_station_yaw = yaw_deg
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position", Vector3(pos.x, global_position.y, pos.z), 0.45)
	var target_yaw := global_rotation_degrees.y + wrapf(yaw_deg - global_rotation_degrees.y, -180.0, 180.0)
	tw.tween_property(self, "rotation_degrees:y", target_yaw, 0.45)
	_pitch = -24.0
	tw.tween_property(head, "rotation_degrees:x", _pitch, 0.45)


func exit_station() -> void:
	mode = "walk"
	_pitch = clampf(_pitch, -20.0, 20.0)
	create_tween().tween_property(head, "rotation_degrees:x", _pitch, 0.3)


func toggle_flashlight() -> void:
	flashlight.visible = not flashlight.visible
	EventBus.flashlight_toggled.emit(flashlight.visible)


## Carry a delivery box (shown in the lower right of the view).
func pick_up_box(product: String, items: int) -> void:
	box_product = product
	box_left = items
	if _box_view == null:
		_box_view = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = StockRoom.BOX_SIZE
		bm.material = StockRoom.box_material()
		(_box_view as MeshInstance3D).mesh = bm
		(_box_view as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_box_view.position = Vector3(0.34, -0.4, -0.66)
		_box_view.rotation_degrees = Vector3(12, -14, 0)
		_box_view.scale = Vector3.ONE * 0.75
		var tag := Label3D.new()
		tag.name = "Tag"
		tag.font = load("res://assets/fonts/ReenieBeanie.ttf")
		tag.font_size = 64
		tag.pixel_size = 0.0022
		tag.modulate = Color(0.08, 0.06, 0.05)
		tag.outline_size = 0
		tag.pixel_size = 0.0021
		tag.rotation_degrees.x = -90 # written on the lid, where you can read it
		tag.position = Vector3(0, StockRoom.BOX_SIZE.y / 2 + 0.004, 0)
		_box_view.add_child(tag)
		camera.add_child(_box_view)
	(_box_view.get_node("Tag") as Label3D).text = tr("PRODUCT_" + product.to_upper())
	_box_view.visible = true


func drop_box() -> void:
	box_product = ""
	box_left = 0
	if _box_view:
		_box_view.visible = false


func _usable(target: Node) -> bool:
	if target == null or not target.has_method("interact"):
		return false
	return not target.has_method("can_interact") or target.can_interact(self)


func try_interact() -> void:
	if not ray.is_colliding():
		return
	var target := ray.get_collider() as Node
	if _usable(target):
		target.interact(self)
		EventBus.interacted.emit(target)


func get_focus_target() -> Node:
	if ray.is_colliding():
		var target := ray.get_collider() as Node
		if _usable(target):
			return target
	return null


func _physics_process(delta: float) -> void:
	if mode != "walk":
		velocity = Vector3.ZERO
		return
	var kb := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var input := move_input if move_input.length() > kb.length() else kb
	var dir := transform.basis * Vector3(input.x, 0.0, input.y)
	velocity.x = dir.x * walk_speed
	velocity.z = dir.z * walk_speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()

	# Subtle head bob: sells the slow, heavy walk of a tired night worker.
	if input.length() > 0.1 and is_on_floor():
		_bob_time += delta * 7.0
		head.position.y = 1.6 + sin(_bob_time) * 0.025
	else:
		head.position.y = lerpf(head.position.y, 1.6, delta * 8.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative)
	elif event.is_action_pressed("interact"):
		try_interact()
	elif event.is_action_pressed("flashlight"):
		toggle_flashlight()
