class_name DawnReport
extends Control
## End-of-night screen: a register receipt printing out line by line.

signal continue_pressed
signal retry_pressed

var result: Dictionary
var night := 1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UIStyle.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var fx := UIStyle.screen_fx()
	add_child(fx)

	var success: bool = result.get("success", false)
	var size := Vector2(420, 600)
	var receipt := Control.new()
	UIStyle.pin(receipt, Control.PRESET_CENTER, Vector2(-size.x / 2 - 180, -size.y / 2), size)
	receipt.clip_contents = true
	add_child(receipt)
	var paper := UIStyle.paper_rect(31.0, 0.0, 1.0)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	receipt.add_child(paper)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	UIStyle.pin(col, Control.PRESET_FULL_RECT, Vector2(34, 30), Vector2(-68, -60))
	receipt.add_child(col)

	var lines := [
		[tr("RECEIPT_STORE"), "c"], [tr("RECEIPT_ADDRESS"), "c"], ["-".repeat(30), "c"],
		[tr("RECEIPT_NIGHT") % night, "l"],
		[tr("RECEIPT_CASHIER") % GameState.player_name.to_upper(), "l"],
		["-".repeat(30), "c"],
		[tr("RECEIPT_TAKEN"), Economy.fmt(result.get("earned", 0))],
		[tr("RECEIPT_QUOTA"), Economy.fmt(result.get("quota", 0))],
		["-".repeat(30), "c"],
	]
	if success:
		lines.append([tr("RECEIPT_WAGE"), Economy.fmt(result.get("wage", 0))])
		lines.append([tr("RECEIPT_SAVINGS"), Economy.fmt(GameState.money)])
		if not result.get("clues", []).is_empty():
			lines.append([tr("RECEIPT_CLUES"), str(result.clues.size())])
		lines.append(["", "c"])
		lines.append([tr("RECEIPT_THANKS"), "c"])
	else:
		lines.append(["", "c"])
		lines.append([tr("RECEIPT_FAIL_" + String(result.get("reason", "quota")).to_upper()), "c"])

	var delay := 0.3
	for ln in lines:
		var row := HBoxContainer.new()
		row.modulate.a = 0.0
		var left := UIStyle.label(ln[0], "type", 18, UIStyle.PENCIL)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(left)
		if ln[1] == "c":
			left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		elif ln[1] != "l":
			row.add_child(UIStyle.label(ln[1], "type", 18, UIStyle.PENCIL))
		col.add_child(row)
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_property(row, "modulate:a", 1.0, 0.05)
		delay += 0.14

	# Verdict + actions on the right.
	var side := VBoxContainer.new()
	UIStyle.pin(side, Control.PRESET_CENTER, Vector2(110, -150), Vector2(480, 320))
	add_child(side)
	var verdict := UIStyle.label(tr("DAWN_SURVIVED") if success else tr("DAWN_FAILED"), "title", 64,
		UIStyle.BONE if success else UIStyle.BLOOD)
	side.add_child(UIStyle.shadowed(verdict))
	var time := UIStyle.glow(UIStyle.label("6:00 AM" if success else "--:-- --", "vhs", 40, UIStyle.PHOSPHOR))
	side.add_child(time)
	var gap := Control.new()
	gap.custom_minimum_size.y = 30
	side.add_child(gap)
	var btn := UIStyle.menu_button(tr("DAWN_NEXT") if success else tr("DAWN_RETRY"), 40)
	btn.pressed.connect(func(): continue_pressed.emit() if success else retry_pressed.emit())
	side.add_child(btn)
	side.modulate.a = 0.0
	create_tween().tween_property(side, "modulate:a", 1.0, 0.6).set_delay(delay + 0.2)
