class_name SettingsMenu
extends Control
## Settings as a clipped "employee preferences" form. Every change applies and saves at once.

signal closed

var _rows := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var size := Vector2(620, 580)
	var card := Control.new()
	UIStyle.pin(card, Control.PRESET_CENTER, -size / 2, size)
	card.pivot_offset = size / 2
	card.rotation_degrees = -0.8
	add_child(card)
	var paper := UIStyle.paper_rect(41.0, 0.6, 0.0)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(paper)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	UIStyle.pin(col, Control.PRESET_FULL_RECT, Vector2(44, 22), Vector2(-88, -40))
	card.add_child(col)
	var title := UIStyle.label(tr("SET_TITLE"), "type", 24, UIStyle.PENCIL)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := UIStyle.label(tr("SET_SUB"), "type", 14, Color(UIStyle.PENCIL, 0.7))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	col.add_child(_rule())

	_stepper(col, "look_sensitivity", "SET_LOOK", 0.1, 0.4, 2.0, func(v): return "%.1f×" % v)
	_toggle(col, "left_handed", "SET_LEFT_HANDED")
	_choice(col, "fps_cap", "SET_FPS", [30, 60], func(v): return tr("SET_FPS_30") if v == 30 else tr("SET_FPS_60"))
	_choice(col, "quality", "SET_QUALITY", [0, 1, 2], func(v): return tr(["SET_Q_LOW", "SET_Q_MED", "SET_Q_HIGH"][v]))
	_toggle(col, "film_grain", "SET_GRAIN")
	_toggle(col, "reduce_flashing", "SET_FLASHING")
	_stepper(col, "master_volume", "SET_VOLUME", 0.1, 0.0, 1.0, func(v): return "%d%%" % roundi(v * 100))

	col.add_child(_rule())
	var note := UIStyle.label(tr("SET_NOTE"), "scrawl", 24, Color(0.45, 0.06, 0.05, 0.85))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)

	var done := UIStyle.menu_button(tr("SET_DONE"), 30)
	done.add_theme_color_override("font_color", UIStyle.PENCIL)
	done.add_theme_color_override("font_hover_color", UIStyle.BLOOD)
	done.add_theme_color_override("font_pressed_color", UIStyle.BLOOD)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(close)
	col.add_child(done)
	visible = false


func open() -> void:
	_refresh()
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)


func close() -> void:
	Settings.save_settings()
	visible = false
	closed.emit()


func _row(col: Control, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 52
	var l := UIStyle.label(tr(key), "type", 19, UIStyle.PENCIL)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	col.add_child(row)
	return row


func _value_label() -> Label:
	var v := UIStyle.label("", "hand", 20, Color(0.1, 0.09, 0.3))
	v.custom_minimum_size.x = 150
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return v


func _pen_button(text: String) -> Button:
	var b := UIStyle.menu_button(text, 32)
	b.custom_minimum_size = Vector2(54, 50)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pad := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, pad)
	b.add_theme_color_override("font_color", UIStyle.PENCIL)
	b.add_theme_color_override("font_hover_color", UIStyle.PENCIL)
	b.add_theme_color_override("font_pressed_color", UIStyle.BLOOD)
	return b


func _changed(prop: String, v) -> void:
	Settings.set(prop, v)
	Settings.apply()
	Sfx.play("scan_beep", -14.0, 0.8)
	_refresh()


func _stepper(col: Control, prop: String, key: String, step: float, lo: float, hi: float, fmt: Callable) -> void:
	var row := _row(col, key)
	var minus := _pen_button("−")
	var v := _value_label()
	var plus := _pen_button("+")
	minus.pressed.connect(func(): _changed(prop, snappedf(clampf(Settings.get(prop) - step, lo, hi), 0.01)))
	plus.pressed.connect(func(): _changed(prop, snappedf(clampf(Settings.get(prop) + step, lo, hi), 0.01)))
	row.add_child(minus)
	row.add_child(v)
	row.add_child(plus)
	_rows[prop] = func(): v.text = fmt.call(Settings.get(prop))


func _toggle(col: Control, prop: String, key: String) -> void:
	var row := _row(col, key)
	var b := _pen_button("")
	b.custom_minimum_size.x = 262
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_override("font", UIStyle.font("hand"))
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(func(): _changed(prop, not Settings.get(prop)))
	row.add_child(b)
	_rows[prop] = func():
		b.text = "[ ✓ ]" if Settings.get(prop) else "[   ]"
		b.add_theme_color_override("font_color", Color(0.1, 0.09, 0.3) if Settings.get(prop) else UIStyle.PENCIL)


func _choice(col: Control, prop: String, key: String, options: Array, fmt: Callable) -> void:
	var row := _row(col, key)
	var b := _pen_button("")
	b.custom_minimum_size.x = 262
	b.add_theme_font_override("font", UIStyle.font("hand"))
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(func():
		var i := options.find(Settings.get(prop))
		_changed(prop, options[(i + 1) % options.size()]))
	row.add_child(b)
	_rows[prop] = func():
		b.text = "‹ %s ›" % fmt.call(Settings.get(prop))
		b.add_theme_color_override("font_color", Color(0.1, 0.09, 0.3))


func _refresh() -> void:
	for k in _rows:
		_rows[k].call()


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(UIStyle.PENCIL, 0.35)
	r.custom_minimum_size.y = 2
	return r


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
