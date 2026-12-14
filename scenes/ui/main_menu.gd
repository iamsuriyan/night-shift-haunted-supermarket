class_name MainMenu
extends Node3D
## Title screen framed as a live security-camera feed of the empty store.

signal clock_in_pressed
signal settings_pressed

var _cam: Camera3D
var _t := 0.0
var _title: Label
var _rec: Label
var _stamp: Label
var _flicker_t := 0.0


func _ready() -> void:
	var store := Store.new()
	add_child(store)
	# Stocked shelves, and someone standing at the end of aisle 2 who shouldn't be there.
	var i := 0
	for sec in store.stock.sections:
		var ids := ProductDB.defs().keys()
		var p: String = ids[i % ids.size()]
		store.stock.stock_section(sec.index, p, int(store.stock.capacity(sec, p) * 0.7))
		i += 1
	var figure := Mannequin.new()
	store.add_child(figure)
	figure.build("pale_man")
	figure.position = Vector3(0.0, 0, -4.5)
	# Security-feed grade: desaturated, contrasty, slightly green.
	var env: Environment = store.get_node("WorldEnvironment").environment.duplicate()
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.25
	env.adjustment_contrast = 1.25
	env.adjustment_brightness = 1.1
	store.get_node("WorldEnvironment").environment = env

	_cam = Camera3D.new()
	_cam.fov = 78
	_cam.position = Vector3(6.2, 2.9, 9.2)
	_cam.current = true
	add_child(_cam)

	var fx := CameraFX.new()
	_cam.add_child(fx)
	fx.set_param("grain", 0.09)
	fx.set_param("vignette", 0.9)

	var ui := CanvasLayer.new()
	ui.layer = 2
	add_child(ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)

	# Camera overlay text.
	_rec = UIStyle.glow(UIStyle.label("● REC", "vhs", 34, Color(0.9, 0.15, 0.12)), Color(0.9, 0.15, 0.12))
	UIStyle.pin(_rec, Control.PRESET_TOP_RIGHT, Vector2(-190, 30), Vector2(160, 40))
	root.add_child(_rec)
	var cam_label := UIStyle.glow(UIStyle.label(tr("MENU_CAM_LABEL"), "vhs", 30, UIStyle.PHOSPHOR))
	UIStyle.pin(cam_label, Control.PRESET_TOP_LEFT, Vector2(48, 30), Vector2(500, 40))
	root.add_child(cam_label)
	_stamp = UIStyle.glow(UIStyle.label("", "vhs", 30, UIStyle.PHOSPHOR))
	UIStyle.pin(_stamp, Control.PRESET_BOTTOM_RIGHT, Vector2(-330, -64), Vector2(300, 40))
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_stamp)

	# Title block, lower-left.
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 0)
	UIStyle.pin(block, Control.PRESET_BOTTOM_LEFT, Vector2(64, -470), Vector2(640, 440))
	root.add_child(block)
	_title = UIStyle.shadowed(UIStyle.label(tr("GAME_TITLE"), "title", 92, UIStyle.BONE))
	block.add_child(_title)
	var sub := UIStyle.glow(UIStyle.label(tr("GAME_SUBTITLE"), "vhs", 34, UIStyle.PHOSPHOR))
	block.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 34
	block.add_child(gap)

	var first := GameState.player_name == ""
	var clock_in := UIStyle.menu_button(tr("MENU_CLOCK_IN") if first else tr("MENU_CONTINUE") % GameState.night)
	clock_in.pressed.connect(func(): clock_in_pressed.emit())
	block.add_child(clock_in)
	var settings := UIStyle.menu_button(tr("MENU_SETTINGS"), 30)
	settings.pressed.connect(func(): settings_pressed.emit())
	block.add_child(settings)
	var quit := UIStyle.menu_button(tr("MENU_QUIT"), 30)
	quit.pressed.connect(func(): get_tree().quit())
	block.add_child(quit)


func _process(delta: float) -> void:
	_t += delta
	# Slow security-camera pan across the store.
	# Forward is (-sin(yaw), 0, -cos(yaw)): ~26 deg looks from the front-right corner to the back-left.
	var yaw := deg_to_rad(26.0 + sin(_t * 0.12) * 20.0)
	_cam.rotation = Vector3(deg_to_rad(-17.0), yaw, 0.0)
	_rec.visible = fmod(_t, 1.4) < 0.9
	var dt := Time.get_datetime_dict_from_system()
	_stamp.text = "%02d-%02d-%04d  %02d:%02d:%02d" % [dt.month, dt.day, dt.year, dt.hour, dt.minute, dt.second]
	# The title occasionally loses power like a dying tube.
	_flicker_t -= delta
	if _flicker_t <= 0.0:
		_title.modulate.a = 1.0 if randf() > 0.25 else randf_range(0.15, 0.6)
		_flicker_t = randf_range(2.0, 5.0) if _title.modulate.a == 1.0 else randf_range(0.04, 0.12)
