class_name TimeCard
extends Control
## First-launch name entry styled as a punch-in employee time card.

signal punched(player_name: String)

var _name_edit: LineEdit


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var size := Vector2(520, 560)
	var card := Control.new()
	UIStyle.pin(card, Control.PRESET_CENTER, -size / 2 + Vector2(0, -40), size)
	card.pivot_offset = size / 2
	card.rotation_degrees = 1.2
	add_child(card)
	var paper := UIStyle.paper_rect(23.0, 0.0, 0.0)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(paper)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	UIStyle.pin(col, Control.PRESET_FULL_RECT, Vector2(40, 34), Vector2(-80, -68))
	card.add_child(col)

	for k in ["TIMECARD_STORE", "TIMECARD_TITLE"]:
		var l := UIStyle.label(tr(k), "type", 24 if k == "TIMECARD_TITLE" else 18, UIStyle.PENCIL)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	col.add_child(_rule())
	col.add_child(UIStyle.label(tr("TIMECARD_NAME"), "type", 18, UIStyle.PENCIL))

	_name_edit = LineEdit.new()
	_name_edit.max_length = 16
	_name_edit.placeholder_text = tr("TIMECARD_NAME_HINT")
	_name_edit.add_theme_font_override("font", UIStyle.font("hand"))
	_name_edit.add_theme_font_size_override("font_size", 30)
	_name_edit.add_theme_color_override("font_color", Color(0.1, 0.09, 0.25))
	_name_edit.add_theme_color_override("font_placeholder_color", Color(UIStyle.PENCIL, 0.3))
	_name_edit.add_theme_color_override("caret_color", UIStyle.PENCIL)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(UIStyle.PENCIL, 0.45)
	sb.border_width_bottom = 2
	sb.content_margin_bottom = 6
	for st in ["normal", "focus", "read_only"]:
		_name_edit.add_theme_stylebox_override(st, sb)
	col.add_child(_name_edit)

	for pair in [["TIMECARD_SHIFT", "TIMECARD_SHIFT_VAL"], ["TIMECARD_RATE", "TIMECARD_RATE_VAL"]]:
		var row := HBoxContainer.new()
		row.add_child(UIStyle.label(tr(pair[0]), "type", 18, UIStyle.PENCIL))
		var v := UIStyle.label(tr(pair[1]), "type", 18, UIStyle.PENCIL)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(v)
		col.add_child(row)

	col.add_child(_rule())
	# Previous card holder's punches, left on the card. He never clocked out.
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 40)
	for h in ["TIMECARD_COL_NAME", "TIMECARD_COL_IN", "TIMECARD_COL_OUT"]:
		grid.add_child(UIStyle.label(tr(h), "type", 14, Color(UIStyle.PENCIL, 0.7)))
	for row in [["Dale M.", "11:58", ""], ["Dale M.", "11:57", ""], ["Dale M.", "11:59", "—"]]:
		for i in 3:
			var cell := UIStyle.label(row[i], "scrawl", 26, Color(0.12, 0.1, 0.3, 0.8))
			cell.custom_minimum_size.x = 120 if i == 0 else 60
			grid.add_child(cell)
	col.add_child(grid)
	col.add_child(_rule())
	var fine := UIStyle.label(tr("TIMECARD_FINE_PRINT"), "type", 14, Color(UIStyle.PENCIL, 0.75))
	fine.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(fine)

	var punch := UIStyle.menu_button(tr("TIMECARD_PUNCH"), 36)
	punch.flat = false # flat buttons skip their styleboxes
	punch.alignment = HORIZONTAL_ALIGNMENT_CENTER
	punch.add_theme_color_override("font_color", UIStyle.BONE)
	UIStyle.pin(punch, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -96), Vector2(320, 64))
	var punch_bg := StyleBoxFlat.new()
	punch_bg.bg_color = UIStyle.BLOOD.darkened(0.3)
	punch_bg.set_corner_radius_all(4)
	var punch_down := punch_bg.duplicate()
	punch_down.bg_color = UIStyle.BLOOD.darkened(0.55)
	for st in ["normal", "hover", "focus"]:
		punch.add_theme_stylebox_override(st, punch_bg)
	punch.add_theme_stylebox_override("pressed", punch_down)
	punch.pressed.connect(_on_punch)
	add_child(punch)


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(UIStyle.PENCIL, 0.35)
	r.custom_minimum_size = Vector2(0, 2)
	return r


func _on_punch() -> void:
	var n := _name_edit.text.strip_edges()
	if n == "":
		_name_edit.placeholder_text = tr("TIMECARD_NAME_REQUIRED")
		return
	DisplayServer.virtual_keyboard_hide()
	punched.emit(n)
