class_name HUD
extends Control
## In-shift HUD. Display only; the joystick/look input lives in TouchControls (a child).
## Layout (landscape): clock top-left, quota receipt top-centre, rules/pause top-right,
## use/light bottom-right, focus reticle centre, subtitles bottom-centre.

signal rules_pressed
signal pause_pressed

var player: Player
var touch: TouchControls

var _clock: Label
var _phase: Label
var _quota_label: Label
var _quota_bar: ColorRect
var _quota_fill: ColorRect
var _reticle: Control
var _focus_label: Label
var _subtitle: Label
var _subtitle_t := 0.0
var _use_btn: Button
var _light_btn: Button
var _safe: Control
var _fps: Label
var _perf_t := 0.0


func _ready() -> void:
	if OS.is_debug_build():
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	touch = TouchControls.new()
	touch.player = player
	add_child(touch)

	# Everything else sits inside the display safe area (notch / rounded corners).
	_safe = Control.new()
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_safe)
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)

	_build_clock()
	_build_quota()
	_build_buttons()
	_build_reticle()
	_build_subtitle()
	if OS.is_debug_build():
		_fps = UIStyle.label("", "vhs", 18, UIStyle.PHOSPHOR_DIM)
		UIStyle.pin(_fps, Control.PRESET_BOTTOM_LEFT, Vector2(0, -24), Vector2(200, 24))
		_safe.add_child(_fps)


func _apply_safe_area() -> void:
	var win := Vector2(DisplayServer.window_get_size())
	var vp := get_viewport_rect().size
	var safe := DisplayServer.get_display_safe_area()
	var k := vp.x / maxf(win.x, 1.0)
	var left := maxf(safe.position.x * k, 0.0)
	var top := maxf(safe.position.y * k, 0.0)
	var right := maxf((win.x - safe.end.x) * k, 0.0) if safe.size.x > 0 else 0.0
	var bottom := maxf((win.y - safe.end.y) * k, 0.0) if safe.size.y > 0 else 0.0
	_safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe.offset_left = left + 28
	_safe.offset_top = top + 18
	_safe.offset_right = -(right + 28)
	_safe.offset_bottom = -(bottom + 18)


func _build_clock() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(box)
	_clock = UIStyle.glow(UIStyle.label("12:00 AM", "vhs", 58, UIStyle.PHOSPHOR))
	_phase = UIStyle.glow(UIStyle.label("NIGHT 01", "vhs", 26, UIStyle.PHOSPHOR_DIM))
	box.add_child(_clock)
	box.add_child(_phase)


func _build_quota() -> void:
	# A short strip of receipt paper pinned at the top-centre.
	var strip := Control.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	strip.offset_left = -150
	strip.offset_right = 150
	strip.offset_top = -18
	strip.offset_bottom = 58
	_safe.add_child(strip)
	var paper := UIStyle.paper_rect(7.0, 0.0, 0.0)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.modulate = Color(1, 1, 1, 0.92)
	strip.add_child(paper)
	_quota_label = UIStyle.label("", "type", 22, UIStyle.PENCIL)
	_quota_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quota_label.offset_top = 22
	_quota_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip.add_child(_quota_label)
	_quota_bar = ColorRect.new()
	_quota_bar.color = Color(UIStyle.PENCIL, 0.2)
	_quota_bar.position = Vector2(24, 56)
	_quota_bar.size = Vector2(252, 3)
	strip.add_child(_quota_bar)
	_quota_fill = ColorRect.new()
	_quota_fill.color = UIStyle.BLOOD
	_quota_fill.size = Vector2(0, 3)
	_quota_bar.add_child(_quota_fill)
	set_quota(0, 0)


func _build_buttons() -> void:
	var rules := UIStyle.icon_button("res://assets/icons/rules.svg", 78)
	UIStyle.pin(rules, Control.PRESET_TOP_RIGHT, Vector2(-78, 0), Vector2(78, 78))
	rules.pressed.connect(func(): rules_pressed.emit())
	_safe.add_child(rules)
	var pause := UIStyle.icon_button("res://assets/icons/pause.svg", 78)
	UIStyle.pin(pause, Control.PRESET_TOP_RIGHT, Vector2(-170, 0), Vector2(78, 78))
	pause.pressed.connect(func(): pause_pressed.emit())
	_safe.add_child(pause)

	_use_btn = UIStyle.icon_button("res://assets/icons/use.svg", 132)
	UIStyle.pin(_use_btn, Control.PRESET_BOTTOM_RIGHT, Vector2(-132, -150), Vector2(132, 132))
	_use_btn.pressed.connect(func(): player.try_interact())
	_safe.add_child(_use_btn)
	_light_btn = UIStyle.icon_button("res://assets/icons/light.svg", 92)
	UIStyle.pin(_light_btn, Control.PRESET_BOTTOM_RIGHT, Vector2(-250, -92), Vector2(92, 92))
	_light_btn.pressed.connect(func(): player.toggle_flashlight())
	_safe.add_child(_light_btn)


func _build_reticle() -> void:
	_reticle = Control.new()
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_reticle.draw.connect(_draw_reticle)
	add_child(_reticle)
	_focus_label = UIStyle.shadowed(UIStyle.label("", "title", 22, UIStyle.BONE))
	_focus_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_focus_label.offset_left = -200
	_focus_label.offset_right = 200
	_focus_label.offset_top = 30
	_focus_label.offset_bottom = 60
	_focus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_focus_label)


var _focus_amount := 0.0


func _draw_reticle() -> void:
	# Dot at rest; opens into a ring when something can be used.
	var r := lerpf(2.5, 14.0, _focus_amount)
	if _focus_amount < 0.05:
		_reticle.draw_circle(Vector2.ZERO, 2.5, Color(UIStyle.BONE, 0.7))
	else:
		_reticle.draw_arc(Vector2.ZERO, r, 0, TAU, 32, Color(UIStyle.BONE, 0.8 * _focus_amount), 2.0, true)
		_reticle.draw_circle(Vector2.ZERO, 2.0, Color(UIStyle.BONE, 0.9))


func _build_subtitle() -> void:
	_subtitle = UIStyle.label("", "ui", 28, UIStyle.BONE)
	_subtitle.add_theme_stylebox_override("normal", UIStyle.dark_band(0.55))
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_subtitle.offset_left = -420
	_subtitle.offset_right = 420
	_subtitle.offset_top = -150
	_subtitle.offset_bottom = -100
	_subtitle.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_subtitle.visible = false
	add_child(_subtitle)


# --- Public API -------------------------------------------------------------

func set_clock(minutes_after_midnight: int, phase_text: String) -> void:
	# Negative minutes are the prep window before midnight (11:50 PM ...).
	var total := posmod(minutes_after_midnight, 24 * 60)
	var h24 := total / 60
	var h := h24 % 12
	_clock.text = "%d:%02d %s" % [12 if h == 0 else h, total % 60, "PM" if h24 >= 12 else "AM"]
	_phase.text = phase_text


func set_quota(earned: int, target: int) -> void:
	# Money is stored in cents to avoid float drift.
	_quota_label.text = "%s  /  %s" % [Economy.fmt(earned), Economy.fmt(target)] if target > 0 else tr("HUD_STORE_CLOSED")
	var frac := clampf(float(earned) / float(target), 0.0, 1.0) if target > 0 else 0.0
	_quota_fill.size.x = _quota_bar.size.x * frac
	_quota_fill.color = UIStyle.PHOSPHOR.darkened(0.3) if frac >= 1.0 else UIStyle.BLOOD


func show_subtitle(text: String, seconds := 3.5) -> void:
	_subtitle.text = text
	_subtitle.visible = true
	_subtitle.modulate.a = 1.0
	_subtitle_t = seconds


## At the register: no Use/Light buttons (the register UI takes the right side).
## Mirror the action buttons to the left side for left-handed players (joystick moves right).
func apply_handedness() -> void:
	if touch.left_handed:
		UIStyle.pin(_use_btn, Control.PRESET_BOTTOM_LEFT, Vector2(0, -150), Vector2(132, 132))
		UIStyle.pin(_light_btn, Control.PRESET_BOTTOM_LEFT, Vector2(158, -92), Vector2(92, 92))
	else:
		UIStyle.pin(_use_btn, Control.PRESET_BOTTOM_RIGHT, Vector2(-132, -150), Vector2(132, 132))
		UIStyle.pin(_light_btn, Control.PRESET_BOTTOM_RIGHT, Vector2(-250, -92), Vector2(92, 92))
	touch.queue_redraw()


func set_station_mode(on: bool) -> void:
	_use_btn.visible = not on
	_light_btn.visible = not on
	_reticle.visible = not on
	_focus_label.visible = not on


func set_controls_visible(v: bool) -> void:
	touch.visible = v
	_use_btn.visible = v
	_light_btn.visible = v


func _process(delta: float) -> void:
	var target: Node = player.get_focus_target() if player else null
	var want := 1.0 if target else 0.0
	_focus_amount = move_toward(_focus_amount, want, delta * 6.0)
	_focus_label.text = tr(target.get("label_key")) if target and target.get("label_key") else ""
	_focus_label.modulate.a = _focus_amount
	_use_btn.modulate.a = lerpf(0.45, 1.0, _focus_amount)
	_reticle.queue_redraw()

	if _subtitle_t > 0.0:
		_subtitle_t -= delta
		if _subtitle_t < 0.4:
			_subtitle.modulate.a = maxf(_subtitle_t / 0.4, 0.0)
		if _subtitle_t <= 0.0:
			_subtitle.visible = false

	if _fps:
		_perf_t += delta
		if _perf_t >= 2.0:
			_perf_t = 0.0
			print("PERF fps=%d proc=%.1fms phys=%.1fms gpu=%.1fms dc=%d" % [Engine.get_frames_per_second(),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		_fps.text = "%d fps · %d dc" % [Engine.get_frames_per_second(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
