class_name Office
extends Control
## Between nights: the back office. Spend your savings on Halloway's catalogue, then clock in.

signal clock_in_pressed

var night := 1

var _savings: Label
var _rows := {} ## id -> Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UIStyle.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	add_child(UIStyle.screen_fx())

	var head := VBoxContainer.new()
	UIStyle.pin(head, Control.PRESET_TOP_LEFT, Vector2(80, 40), Vector2(900, 120))
	add_child(head)
	head.add_child(UIStyle.glow(UIStyle.label(tr("OFFICE_TITLE"), "vhs", 60, UIStyle.PHOSPHOR)))
	head.add_child(UIStyle.label(tr("OFFICE_SUB"), "ui", 20, UIStyle.FADED))
	_savings = UIStyle.glow(UIStyle.label("", "vhs", 40, UIStyle.PHOSPHOR))
	UIStyle.pin(_savings, Control.PRESET_TOP_RIGHT, Vector2(-460, 50), Vector2(400, 50))
	_savings.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_savings)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 60)
	UIStyle.pin(cols, Control.PRESET_FULL_RECT, Vector2(80, 170), Vector2(-160, -290))
	add_child(cols)
	for kind in ["upgrade", "decor"]:
		var scroll := ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_stretch_ratio = 1.6 if kind == "upgrade" else 1.0
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		cols.add_child(scroll)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 14)
		scroll.add_child(col)
		col.add_child(UIStyle.label(tr("OFFICE_UPGRADES" if kind == "upgrade" else "OFFICE_DECOR"), "title", 26, UIStyle.BONE))
		for id in Upgrades.defs():
			if Upgrades.defs()[id].kind != kind:
				continue
			col.add_child(_row(id))

	var go := UIStyle.menu_button(tr("OFFICE_CLOCK_IN") % night, 44)
	UIStyle.pin(go, Control.PRESET_BOTTOM_RIGHT, Vector2(-620, -110), Vector2(560, 70))
	go.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	go.pressed.connect(func(): clock_in_pressed.emit())
	add_child(go)
	_refresh()


func _row(id: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	text.add_child(UIStyle.label(tr("UPG_" + id.to_upper()), "title", 24, UIStyle.BONE))
	var d := UIStyle.label(tr("UPG_%s_D" % id.to_upper()), "ui", 17, UIStyle.FADED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(d)
	var b := UIStyle.menu_button("", 24)
	b.custom_minimum_size = Vector2(170, 0)
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.pressed.connect(func():
		if Upgrades.buy(id):
			Sfx.play("register_close", -4.0)
		else:
			Sfx.play("error", -8.0)
		_refresh())
	row.add_child(b)
	_rows[id] = b
	return row


func _refresh() -> void:
	_savings.text = tr("OFFICE_SAVINGS") % Economy.fmt(GameState.money)
	for id in _rows:
		var b: Button = _rows[id]
		if Upgrades.has(id):
			b.text = tr("OFFICE_OWNED")
			b.disabled = true
		else:
			b.text = tr("OFFICE_BUY") % Economy.fmt(Upgrades.price(id))
			b.disabled = GameState.money < Upgrades.price(id)
