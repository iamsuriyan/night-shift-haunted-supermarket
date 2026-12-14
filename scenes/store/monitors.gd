class_name Monitors
extends Node3D
## Two CCTV monitors on the counter. `flicker()` drives the screen shader and is what the
## "don't look at the monitors when they flicker" rule watches.

signal flicker_started
signal flicker_ended

var flickering := false
var _mats: Array[ShaderMaterial] = []
var _amount := 0.0
var _t := 0.0
var screen_points: Array[Vector3] = [] ## world-space screen centres (for gaze checks)


func _ready() -> void:
	# Housings come from tools/blender_fixtures.py; the screens are shader quads in the bezels.
	var bank: Node3D = (load("res://assets/models/fixtures/monitor_bank.glb") as PackedScene).instantiate()
	add_child(bank)
	for i in 2:
		var x := -0.24 + i * 0.48
		var screen := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.38, 0.28)
		screen.mesh = q
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/monitor_screen.gdshader")
		m.set_shader_parameter("cam_id", float(i) * 0.37)
		screen.material_override = m
		screen.position = Vector3(x, 0.24, 0.165)
		add_child(screen)
		_mats.append(m)


func screen_centres() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for c in get_children():
		if c is MeshInstance3D and c.mesh is QuadMesh:
			out.append(c.global_position)
	return out


func flicker(seconds: float) -> void:
	flickering = true
	_t = seconds
	flicker_started.emit()
	EventBus.monitor_flicker_started.emit()


func _process(delta: float) -> void:
	if flickering:
		_t -= delta
		if _t <= 0.0:
			flickering = false
			flicker_ended.emit()
			EventBus.monitor_flicker_ended.emit()
	var target := 1.0 if flickering else 0.0
	# Jittery transitions: it never cleanly switches.
	_amount = move_toward(_amount, target, delta * (6.0 if randf() > 0.2 else 1.0))
	var shown := _amount * (0.7 + 0.3 * randf()) if flickering else _amount
	for m in _mats:
		m.set_shader_parameter("flicker", shown * (0.45 if Settings.reduce_flashing else 1.0))
