class_name RegisterUI
extends Control
## Register terminal overlay (right side) shown while the player stands at the checkout.
## CRT look: phosphor text on near-black glass. Lists scanned lines, total, tender and a cash
## drawer for building change. Old-coin payments show a coin chart instead of the change due.

signal leave_pressed

const DENOMS := [2000, 1000, 500, 100, 25, 10, 5, 1]

var station: CheckoutStation
var _screen: VBoxContainer
var _lines: Label
var _total: Label
var _status: Label
var _total_btn: Button
var _drawer: Control
var _giving_label: Label
var _giving := 0
var _chart: Label
var _leave: Button
var _panel: PanelContainer
var _header: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	var panel := PanelContainer.new()
	_panel = panel
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.015, 0.03, 0.02, 0.9)
	sb.border_color = Color(UIStyle.PHOSPHOR, 0.25)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	_screen = VBoxContainer.new()
	_screen.add_theme_constant_override("separation", 2)
	panel.add_child(_screen)

	_header = UIStyle.glow(UIStyle.label(tr("REG_HEADER"), "vhs", 22, UIStyle.PHOSPHOR_DIM))
	_screen.add_child(_header)
	_lines = UIStyle.glow(UIStyle.label("", "vhs", 24, UIStyle.PHOSPHOR))
	_lines.custom_minimum_size.y = 3 * 24
	_lines.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_lines.clip_text = true
	_screen.add_child(_lines)
	_total = UIStyle.glow(UIStyle.label("", "vhs", 34, UIStyle.PHOSPHOR))
	_screen.add_child(_total)
	_status = UIStyle.glow(UIStyle.label("", "vhs", 20, UIStyle.PHOSPHOR_DIM))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 300 # autowrap needs a width to measure its height
	_screen.add_child(_status)
	_chart = UIStyle.label("", "type", 14, UIStyle.PENCIL)
	_chart.add_theme_stylebox_override("normal", _paper_box())
	_chart.visible = false
	_screen.add_child(_chart)

	_total_btn = _crt_button(tr("REG_TOTAL"))
	_total_btn.pressed.connect(func(): station.press_total())
	_screen.add_child(_total_btn)

	_drawer = VBoxContainer.new()
	_drawer.add_theme_constant_override("separation", 6)
	_screen.add_child(_drawer)
	_giving_label = UIStyle.glow(UIStyle.label("", "vhs", 26, UIStyle.PHOSPHOR))
	_drawer.add_child(_giving_label)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for d in DENOMS:
		var b := _cash_button(d)
		grid.add_child(b)
	_drawer.add_child(grid)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var clear := _crt_button(tr("REG_CLEAR"))
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.pressed.connect(func(): _giving = 0; refresh(station))
	row.add_child(clear)
	var give := _crt_button(tr("REG_GIVE"))
	give.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	give.pressed.connect(func():
		if station.give_change(_giving):
			_giving = 0)
	row.add_child(give)
	_drawer.add_child(row)

	_leave = UIStyle.icon_button("res://assets/icons/leave.svg", 96)
	UIStyle.pin(_leave, Control.PRESET_BOTTOM_LEFT, Vector2(40, -136), Vector2(96, 96))
	_leave.pressed.connect(func(): leave_pressed.emit())
	add_child(_leave)


func _paper_box() -> StyleBoxFlat:
	var p := StyleBoxFlat.new()
	p.bg_color = UIStyle.PAPER
	p.content_margin_left = 10
	p.content_margin_right = 10
	p.content_margin_top = 6
	p.content_margin_bottom = 6
	return p


func _crt_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 52
	b.add_theme_font_override("font", UIStyle.font("vhs"))
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", UIStyle.PHOSPHOR)
	b.add_theme_color_override("font_pressed_color", UIStyle.INK)
	b.add_theme_color_override("font_disabled_color", Color(UIStyle.PHOSPHOR, 0.25))
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = UIStyle.PHOSPHOR if st == "pressed" else Color(UIStyle.PHOSPHOR, 0.08)
		s.border_color = Color(UIStyle.PHOSPHOR, 0.15 if st == "disabled" else 0.55)
		s.set_border_width_all(2)
		s.set_corner_radius_all(4)
		if st == "focus":
			s.draw_center = false
			s.border_color = Color(0, 0, 0, 0)
		b.add_theme_stylebox_override(st, s)
	return b


func _cash_button(cents: int) -> Button:
	var b := _crt_button(Economy.fmt(cents).replace(".00", "") if cents >= 100 else "%d¢" % cents)
	b.add_theme_font_size_override("font_size", 24)
	b.custom_minimum_size = Vector2(70, 50)
	b.pressed.connect(func():
		_giving += cents
		Sfx.play("coin")
		refresh(station))
	return b


func open() -> void:
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func close() -> void:
	visible = false


## Scanning: a compact receipt under the top-right icons, leaving the counter visible.
## Paying: the full-height drawer (the belt is empty by then).
func _layout(paying: bool) -> void:
	if paying:
		UIStyle.pin(_panel, Control.PRESET_RIGHT_WIDE, Vector2(-372, 112), Vector2(344, -112 - 14))
	else:
		UIStyle.pin(_panel, Control.PRESET_TOP_RIGHT, Vector2(-372, 112), Vector2(344, 0))
	_panel.reset_size()
	_panel.call_deferred("reset_size")


func refresh(s: CheckoutStation) -> void:
	station = s
	var paying := s.phase == "paying"
	_layout(paying)
	_lines.visible = not paying
	_header.visible = not paying
	# Last 3 scanned lines. Double scans show up as repeated lines, which is the only warning.
	var txt := []
	var start := maxi(0, s.lines.size() - 3)
	for i in range(start, s.lines.size()):
		var p: String = s.lines[i]
		txt.append("%-14s %6s" % [tr("PRODUCT_" + p.to_upper()).substr(0, 14), Economy.fmt(ProductDB.price(p))])
	_lines.text = "\n".join(txt)
	_total.text = "%s %s" % [tr("REG_TOTAL_LABEL"), Economy.fmt(s.total)]
	_total_btn.visible = s.phase == "scanning"
	_drawer.visible = s.phase == "paying"
	_chart.visible = false
	match s.phase:
		"idle":
			_status.text = tr("REG_WAITING")
		"scanning":
			_status.text = tr("REG_SCAN_HINT")
		"paying":
			if s.tender_coins.is_empty():
				_status.text = "%s %s\n%s %s" % [tr("REG_TENDERED"), Economy.fmt(s.tender), tr("REG_CHANGE_DUE"), Economy.fmt(s.change_due)]
			else:
				var parts := []
				for k in s.tender_coins:
					parts.append("%d × %s" % [s.tender_coins[k], tr(k)])
				# With the coin guide the register does the arithmetic for you.
				var due := Economy.fmt(s.change_due) if Upgrades.has("coin_book") else "???"
				_status.text = "%s\n%s\n%s %s" % [tr("REG_UNKNOWN_TENDER"), "\n".join(parts), tr("REG_CHANGE_DUE"), due]
				var chart := [tr("COIN_CHART_TITLE")]
				for k in CheckoutStation.OLD_COINS:
					chart.append("%-22s %s" % [tr(k), Economy.fmt(CheckoutStation.OLD_COINS[k])])
				_chart.text = "\n".join(chart)
				_chart.visible = true
			_giving_label.text = "%s %s" % [tr("REG_GIVING"), Economy.fmt(_giving)]
