class_name Journal
extends Control
## The things you've found: a list on the left, the selected one on a page on the right
## (its picture, then what it says). open_entry() shows one straight away, as when you
## pick something up.

signal closed

var extra: Array = [] ## found tonight, not yet saved (a night only counts if you survive it)

var _list: VBoxContainer
var _count: Label
var _page: Control
var _pic: TextureRect
var _title: Label
var _body: Label
var _empty: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var left := VBoxContainer.new()
	UIStyle.pin(left, Control.PRESET_CENTER_LEFT, Vector2(70, -280), Vector2(420, 560))
	left.add_theme_constant_override("separation", 2)
	add_child(left)
	left.add_child(UIStyle.glow(UIStyle.label(tr("JOURNAL_TITLE"), "vhs", 44, UIStyle.PHOSPHOR)))
	_count = UIStyle.label("", "ui", 20, UIStyle.FADED)
	left.add_child(_count)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var back := UIStyle.menu_button(tr("UI_BACK"), 30)
	back.pressed.connect(close)
	left.add_child(back)

	var size := Vector2(560, 620)
	_page = Control.new()
	UIStyle.pin(_page, Control.PRESET_CENTER, Vector2(-40, -size.y / 2), size)
	_page.pivot_offset = size / 2
	_page.rotation_degrees = 1.2
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	var paper := UIStyle.paper_rect(23.0, 0.6, 0.6)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.add_child(paper)
	var col := VBoxContainer.new()
	UIStyle.pin(col, Control.PRESET_FULL_RECT, Vector2(40, 34), Vector2(-80, -60))
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(col)
	_pic = TextureRect.new()
	_pic.custom_minimum_size = Vector2(0, 150)
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	col.add_child(_pic)
	_title = UIStyle.label("", "type", 22, UIStyle.PENCIL)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_title)
	_body = UIStyle.label("", "hand", 18, Color(0.1, 0.09, 0.22))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_body)
	_empty = UIStyle.label(tr("JOURNAL_EMPTY"), "hand", 24, Color(UIStyle.PENCIL, 0.6))
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UIStyle.pin(_empty, Control.PRESET_FULL_RECT, Vector2(40, 200), Vector2(-80, -260))
	_page.add_child(_empty)


func found() -> Array:
	var out: Array = GameState.clues.duplicate()
	for id in extra:
		if id not in out:
			out.append(id)
	return out


func open(select := "") -> void:
	for c in _list.get_children():
		c.queue_free()
	var ids := found()
	_count.text = tr("JOURNAL_COUNT") % [ids.size(), Clues.defs().size()]
	for id in ids:
		var b := UIStyle.menu_button(Clues.title(id), 24)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x = 400
		b.pressed.connect(func(): _show(id))
		_list.add_child(b)
	_empty.visible = ids.is_empty()
	_pic.visible = not ids.is_empty()
	if not ids.is_empty():
		_show(select if select in ids else ids[-1])
	else:
		_title.text = ""
		_body.text = ""
	move_to_front()
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)


func _show(id: String) -> void:
	_pic.texture = Clues.image(id)
	_title.text = Clues.title(id)
	_body.text = Clues.body(id)
	_page.scale = Vector2(0.96, 0.96)
	create_tween().tween_property(_page, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_CUBIC)


func close() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	tw.tween_callback(func(): visible = false; closed.emit())
