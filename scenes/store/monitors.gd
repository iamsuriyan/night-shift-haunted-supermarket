class_name Monitors
extends Node3D
## Two flat-panel CCTV monitors on the counter, facing the cashier. `flicker()` drives the screen shader and is what the
## "don't look at the monitors when they flicker" rule watches.

signal flicker_started
signal flicker_ended

var flickering := false
var _mats: Array[ShaderMaterial] = []
var _amount := 0.0
var _t := 0.0
var screen_points: Array[Vector3] = [] ## world-space screen centres (for gaze checks)
## Security cameras: [position, look-at target, label]. Set before adding to the tree.
var cameras: Array = []
var clock_minutes := 0 ## game clock (minutes after midnight) for the burnt-in timestamp

const FEED_SIZE := Vector2i(256, 144)
const FEED_FPS := 5.0 ## per camera; the feeds alternate so only one renders per update
const FX_LAYER := 20 ## visual layer of the player's camera overlay, hidden from the CCTV

var _feeds: Array[SubViewport] = []
var _stamps: Array[Label] = []
var _feed_t := 0.0
var _next_feed := 0


func _ready() -> void:
	# Housings come from tools/blender_fixtures.py; the screens are shader quads in the bezels.
	var bank: Node3D = (load("res://assets/models/fixtures/monitor_bank.glb") as PackedScene).instantiate()
	add_child(bank)
	for i in 2:
		var x := -0.28 + i * 0.56
		var screen := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.52, 0.29)
		screen.mesh = q
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/monitor_screen.gdshader")
		m.set_shader_parameter("cam_id", float(i) * 0.37)
		if i < cameras.size():
			m.set_shader_parameter("feed_tex", _make_feed(i).get_texture())
			m.set_shader_parameter("has_feed", true)
		screen.material_override = m
		screen.position = Vector3(x, 0.36, 0.012)
		add_child(screen)
		_mats.append(m)


## A low-res live view of the store from a ceiling camera, with burnt-in CCTV text.
func _make_feed(i: int) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = FEED_SIZE
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 78.0
	cam.cull_mask = (0xFFFFF & ~(1 << (FX_LAYER - 1))) & ~Exterior.LAYER # indoor cameras: skip the lot
	vp.add_child(cam)
	var spec: Array = cameras[i]
	cam.position = spec[0]
	cam.look_at_from_position(spec[0], spec[1], Vector3.UP)
	cam.top_level = true
	var font := load("res://assets/fonts/VT323-Regular.ttf")
	var tag := Label.new()
	tag.text = "CAM %02d  %s" % [i + 1, spec[2]]
	tag.position = Vector2(6, 2)
	tag.add_theme_font_override("font", font)
	tag.add_theme_font_size_override("font_size", 14)
	tag.add_theme_color_override("font_outline_color", Color.BLACK)
	tag.add_theme_constant_override("outline_size", 3)
	vp.add_child(tag)
	var rec := tag.duplicate() as Label
	rec.text = "● REC"
	rec.position = Vector2(FEED_SIZE.x - 52, 2)
	rec.add_theme_color_override("font_color", Color(1, 0.2, 0.15))
	vp.add_child(rec)
	var stamp := tag.duplicate() as Label
	stamp.position = Vector2(6, FEED_SIZE.y - 20)
	vp.add_child(stamp)
	_stamps.append(stamp)
	_feeds.append(vp)
	return vp


func _update_feeds(delta: float) -> void:
	if _feeds.is_empty():
		return
	_feed_t -= delta
	if _feed_t > 0.0:
		return
	_feed_t = 1.0 / (FEED_FPS * _feeds.size())
	var secs := int(Time.get_ticks_msec() / 1000) % 60
	var h24 := (clock_minutes / 60) % 24
	var stamp := "10/31/1998  %02d:%02d:%02d %s" % [12 if h24 % 12 == 0 else h24 % 12, clock_minutes % 60, secs,
		"PM" if h24 >= 12 else "AM"]
	var vp := _feeds[_next_feed]
	_stamps[_next_feed].text = stamp
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_next_feed = (_next_feed + 1) % _feeds.size()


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
	_update_feeds(delta)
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
