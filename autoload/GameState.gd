extends Node
## Persistent campaign state. A night in progress is never saved (full-restart rule);
## save() is called only at night end and in the office.

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1

var night: int = 1
var money: int = 0
var player_name: String = ""
var clues: Array[String] = []
var upgrades: Array[String] = []
var unlocked_wings: Array[String] = ["main_floor"]
var campaign_complete: bool = false


func _ready() -> void:
	_setup_input()
	load_game()


## Desktop/dev key bindings (the game itself is touch-first).
func _setup_input() -> void:
	var binds := {
		"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A,
		"move_right": KEY_D, "interact": KEY_E, "flashlight": KEY_F,
	}
	for action in binds:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var ev := InputEventKey.new()
			ev.physical_keycode = binds[action]
			InputMap.action_add_event(action, ev)


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"night": night,
		"money": money,
		"player_name": player_name,
		"clues": clues,
		"upgrades": upgrades,
		"unlocked_wings": unlocked_wings,
		"campaign_complete": campaign_complete,
	}


func from_dict(d: Dictionary) -> void:
	night = int(d.get("night", 1))
	money = int(d.get("money", 0))
	player_name = str(d.get("player_name", ""))
	clues.assign(d.get("clues", []))
	upgrades.assign(d.get("upgrades", []))
	unlocked_wings.assign(d.get("unlocked_wings", ["main_floor"]))
	campaign_complete = bool(d.get("campaign_complete", false))


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Save failed: %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(to_dict()))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if parsed is Dictionary:
		from_dict(parsed)
