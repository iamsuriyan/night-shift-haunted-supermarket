class_name TouchControls
extends Control
## Touch input layer: floating joystick on the move side, swipe-to-look on the other.
## Buttons live in HUD and consume their own touches, so only unhandled touches land here.

const JOY_RADIUS := 80.0

var player: Player
var station: CheckoutStation ## when the player is at the register, touches may grab items
var left_handed := false
var look_scale := 1.0 ## user sensitivity multiplier (Settings)

var _joy_finger := -1
var _joy_origin := Vector2.ZERO
var _joy_pos := Vector2.ZERO
var _look_finger := -1
var _drag_finger := -1
var _hint_alpha := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _is_move_side(pos: Vector2) -> bool:
	var half := get_viewport_rect().size.x * 0.5
	return pos.x > half if left_handed else pos.x < half


func _rest_point() -> Vector2:
	var s := get_viewport_rect().size
	return Vector2(s.x - 200.0, s.y - 170.0) if left_handed else Vector2(200.0, s.y - 170.0)


func release_all() -> void:
	_joy_finger = -1
	_look_finger = -1
	_drag_finger = -1
	if player:
		player.move_input = Vector2.ZERO
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if player == null or not visible:
		return
	if player.mode == "station":
		_station_input(event)
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _is_move_side(event.position) and _joy_finger == -1:
				_joy_finger = event.index
				_joy_origin = event.position
				_joy_pos = event.position
			elif not _is_move_side(event.position) and _look_finger == -1:
				_look_finger = event.index
		else:
			if event.index == _joy_finger:
				_joy_finger = -1
				player.move_input = Vector2.ZERO
			elif event.index == _look_finger:
				_look_finger = -1
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == _joy_finger:
			var offset: Vector2 = (event.position - _joy_origin).limit_length(JOY_RADIUS)
			_joy_pos = _joy_origin + offset
			# Small dead zone so a resting thumb doesn't drift.
			var v := offset / JOY_RADIUS
			player.move_input = v if v.length() > 0.12 else Vector2.ZERO
			queue_redraw()
		elif event.index == _look_finger:
			player.look(event.relative * look_scale)


## At the register there is no joystick: a touch either grabs an item or looks around.
func _station_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _drag_finger == -1 and station and station.touch_down(event.position):
				_drag_finger = event.index
			elif _look_finger == -1:
				_look_finger = event.index
		else:
			if event.index == _drag_finger:
				_drag_finger = -1
				station.touch_up(event.position)
			elif event.index == _look_finger:
				_look_finger = -1
	elif event is InputEventScreenDrag:
		if event.index == _drag_finger:
			station.touch_drag(event.position)
		elif event.index == _look_finger:
			player.look(event.relative * look_scale)


func _process(delta: float) -> void:
	# The idle hint fades out after the player has moved once, then stays subtle.
	if _joy_finger != -1 or (player and player.mode != "walk"):
		if _hint_alpha > 0.0:
			_hint_alpha = 0.0
			queue_redraw()
	elif _hint_alpha < 0.35:
		_hint_alpha = minf(_hint_alpha + delta * 0.5, 0.35)
		queue_redraw()


func _draw() -> void:
	var bone := UIStyle.BONE
	if _joy_finger == -1:
		var p := _rest_point()
		draw_arc(p, JOY_RADIUS, 0, TAU, 64, Color(bone, 0.18 * _hint_alpha / 0.35), 1.5, true)
		draw_circle(p, 26.0, Color(bone, 0.10 * _hint_alpha / 0.35))
		return
	draw_circle(_joy_origin, JOY_RADIUS, Color(0, 0, 0, 0.22))
	draw_arc(_joy_origin, JOY_RADIUS, 0, TAU, 64, Color(bone, 0.35), 2.0, true)
	draw_circle(_joy_pos, 30.0, Color(bone, 0.28))
	draw_arc(_joy_pos, 30.0, 0, TAU, 32, Color(bone, 0.6), 2.0, true)
