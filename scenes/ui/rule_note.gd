class_name RuleNote
extends Control
## Full-screen view of the rule sheet: a taped, coffee-stained page in Halloway's hand.
## Lines can be marked "forged" (different handwriting, Act 3) or "lost" (faded, Act 5).

signal closed

const PAGE_SIZE := Vector2(560, 640)

var _page: Control
var _lines: VBoxContainer
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.pin(_page, Control.PRESET_CENTER, -PAGE_SIZE / 2, PAGE_SIZE)
	_page.pivot_offset = PAGE_SIZE / 2
	_page.rotation_degrees = -1.6
	add_child(_page)

	var paper := UIStyle.paper_rect(11.0, 1.0, 1.0)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.add_child(paper)

	# Two strips of yellowed tape holding the page to the wall.
	for x in [70.0, PAGE_SIZE.x - 170.0]:
		var tape := ColorRect.new()
		tape.color = Color(0.93, 0.88, 0.62, 0.55)
		tape.position = Vector2(x, -14)
		tape.size = Vector2(100, 34)
		tape.rotation_degrees = -6.0 if x < 100 else 5.0
		tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_page.add_child(tape)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 46)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 40)
	_page.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)

	var head := UIStyle.label(tr("RULES_TITLE"), "type", 22, UIStyle.PENCIL)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	var sub := UIStyle.label(tr("RULES_SUBTITLE"), "type", 16, Color(UIStyle.PENCIL, 0.7))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	var rule := ColorRect.new()
	rule.color = Color(UIStyle.PENCIL, 0.35)
	rule.custom_minimum_size = Vector2(0, 2)
	col.add_child(rule)

	_lines = VBoxContainer.new()
	_lines.add_theme_constant_override("separation", 10)
	_lines.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_lines)

	var sig := UIStyle.label(tr("RULES_SIGNED"), "hand", 26, Color(0.12, 0.1, 0.3))
	sig.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(sig)

	var hint := UIStyle.label(tr("UI_TAP_TO_CLOSE"), "ui", 18, UIStyle.FADED)
	UIStyle.pin(hint, Control.PRESET_CENTER_BOTTOM, Vector2(-200, -44), Vector2(400, 30))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)


## rules: Array of {key: String, style: "normal"|"forged"|"lost"}
func set_rules(rules: Array) -> void:
	for c in _lines.get_children():
		c.queue_free()
	var n := 1
	for r in rules:
		var style: String = r.get("style", "normal")
		var text := "%d. %s" % [n, tr(r.key)]
		var l: Label
		match style:
			"forged":
				l = UIStyle.label(text, "scrawl", 30, Color(0.35, 0.05, 0.05))
			"lost":
				l = UIStyle.label("%d. " % n + "_".repeat(18), "hand", 17, Color(UIStyle.PENCIL, 0.25))
			_:
				l = UIStyle.label(text, "hand", 17, Color(0.1, 0.09, 0.22))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = PAGE_SIZE.x - 92
		_lines.add_child(l)
		n += 1


func open() -> void:
	visible = true
	_page.scale = Vector2(0.92, 0.92)
	modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate:a", 1.0, 0.18)
	_tween.tween_property(_page, "scale", Vector2.ONE, 0.25)


func close() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.15)
	_tween.tween_callback(func(): visible = false; closed.emit())


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		accept_event()
		close()
