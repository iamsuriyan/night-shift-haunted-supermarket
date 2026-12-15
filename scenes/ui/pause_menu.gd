class_name PauseMenu
extends Control
## Pause overlay. Runs while the tree is paused (process_mode ALWAYS).

signal resume_pressed
signal rules_pressed
signal quit_pressed
signal settings_pressed
signal journal_pressed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	UIStyle.pin(col, Control.PRESET_CENTER_LEFT, Vector2(96, -200), Vector2(600, 400))
	add_child(col)
	col.add_child(UIStyle.glow(UIStyle.label(tr("PAUSE_TITLE"), "vhs", 64, UIStyle.PHOSPHOR)))
	var warn := UIStyle.label(tr("PAUSE_WARNING"), "ui", 20, UIStyle.FADED)
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(warn)
	var gap := Control.new()
	gap.custom_minimum_size.y = 20
	col.add_child(gap)
	for pair in [["PAUSE_RESUME", resume_pressed], ["PAUSE_RULES", rules_pressed], ["PAUSE_JOURNAL", journal_pressed], ["PAUSE_SETTINGS", settings_pressed], ["PAUSE_QUIT", quit_pressed]]:
		var b := UIStyle.menu_button(tr(pair[0]), 36)
		var sig: Signal = pair[1]
		b.pressed.connect(func(): sig.emit())
		col.add_child(b)
