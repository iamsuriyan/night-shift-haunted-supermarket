class_name NightBus
extends Node3D
## Route 13, the only bus that stops at Lantern & Sons: it comes at 6:00 AM, for the cashier.
## Drives in along the road (+x), stops with its door at the shelter, waits with the door open,
## and leaves once you're aboard. The model's front is +x and its door side is -z.

signal boarded

const EXT := "res://assets/models/exterior/%s.glb"
const DOOR_LOCAL := Vector3(4.45, 0.0, -1.25) ## centre of the door opening, bus space
const ARRIVE_SECONDS := 9.0
const LEAVE_SECONDS := 7.0

var stop_x := 0.0 ## world x where the bus parks (its origin)
var state := "away" ## away | arriving | waiting | leaving
var door_target: Interactable

var _door: Node3D
var _engine: AudioStreamPlayer3D
var _cabin_light: OmniLight3D
var _heads: Array[SpotLight3D] = []
var _flick := 0.0


func _ready() -> void:
	var body: Node3D = (load(EXT % "bus") as PackedScene).instantiate()
	add_child(body)
	_door = (load(EXT % "bus_door") as PackedScene).instantiate()
	_door.position = Vector3(3.9, 0, -1.26)
	add_child(_door)
	for n in [body, _door]:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sz in [-0.85, 0.85]:
		var s := SpotLight3D.new()
		s.position = Vector3(5.6, 0.72, sz)
		s.rotation_degrees = Vector3(-4, -90, 0) # -z of the light -> +x of the bus
		s.light_color = Color(1.0, 0.9, 0.7)
		s.light_energy = 4.0
		s.spot_range = 26.0
		s.spot_angle = 28.0
		add_child(s)
		_heads.append(s)
	_cabin_light = OmniLight3D.new()
	_cabin_light.position = Vector3(1.0, 2.3, 0.0)
	_cabin_light.light_color = Color(0.55, 0.8, 0.5)
	_cabin_light.light_energy = 0.7
	_cabin_light.omni_range = 4.5
	add_child(_cabin_light)
	_engine = AudioStreamPlayer3D.new()
	_engine.stream = load("res://assets/audio/sfx/bus_engine.wav")
	_engine.unit_size = 6.0
	_engine.volume_db = -4.0
	_engine.position = Vector3(-4.5, 0.8, 0)
	add_child(_engine)
	door_target = Interactable.new()
	door_target.name = "BusDoor"
	door_target.label_key = "OBJ_BUS"
	door_target.collision_layer = 0 # only tappable while the bus waits
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.3, 2.4, 0.8)
	c.shape = shape
	door_target.add_child(c)
	door_target.position = DOOR_LOCAL + Vector3(0, 1.3, -0.2)
	add_child(door_target)
	door_target.used.connect(func(_p): _on_board())
	visible = false


## Start the run in from the left end of the road.
func arrive() -> void:
	if state != "away":
		return
	state = "arriving"
	visible = true
	position.x = stop_x - 80.0
	_engine.play()
	var tw := create_tween()
	tw.tween_property(self, "position:x", stop_x, ARRIVE_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): Sfx.play_at("air_brake", global_position + Vector3(0, 0.5, 0), get_parent(), -2.0))
	tw.tween_interval(0.8)
	tw.tween_callback(_open_door)


## World position just inside the door, where the player stands once aboard.
func door_inside() -> Vector3:
	return to_global(DOOR_LOCAL + Vector3(0, 0.55, 0.6))


func door_outside() -> Vector3:
	return to_global(DOOR_LOCAL + Vector3(0, 0, -1.0))


func _open_door() -> void:
	Sfx.play_at("air_brake", door_outside() + Vector3(0, 1.5, 0), get_parent(), -6.0, 1.3)
	create_tween().tween_property(_door, "rotation_degrees:y", 80.0, 0.8).set_trans(Tween.TRANS_SINE)
	state = "waiting"
	door_target.collision_layer = 2


func _on_board() -> void:
	if state != "waiting":
		return
	door_target.collision_layer = 0
	boarded.emit()


## Close up and drive off to the right.
func leave() -> void:
	state = "leaving"
	Sfx.play_at("air_brake", door_outside() + Vector3(0, 1.5, 0), get_parent(), -6.0, 1.2)
	var tw := create_tween()
	tw.tween_property(_door, "rotation_degrees:y", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.6)
	tw.tween_property(self, "position:x", stop_x + 90.0, LEAVE_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_engine.stop()
		visible = false
		state = "away")


func _process(delta: float) -> void:
	if not visible:
		return
	# The cabin tube is dying.
	_flick -= delta
	if _flick <= 0.0:
		_cabin_light.visible = randf() > 0.15
		_flick = randf_range(0.05, 0.8)
	_engine.pitch_scale = 1.0 + (0.25 if state == "arriving" or state == "leaving" else 0.0)
