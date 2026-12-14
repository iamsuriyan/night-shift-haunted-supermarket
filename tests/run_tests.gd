extends SceneTree
## Minimal headless test runner (GUT comes in M2).
## Run: godot --headless -s tests/run_tests.gd

var failures := 0


func check(cond: bool, label: String) -> void:
	print(("  PASS " if cond else "  FAIL ") + label)
	if not cond:
		failures += 1


func _initialize() -> void:
	var gs: Node = load("res://autoload/GameState.gd").new()
	gs.night = 7
	gs.money = 420
	gs.clues.assign(["crayon_drawing"])
	var d: Dictionary = JSON.parse_string(JSON.stringify(gs.to_dict()))
	var gs2: Node = load("res://autoload/GameState.gd").new()
	gs2.from_dict(d)
	check(gs2.night == 7 and gs2.money == 420, "save round-trip keeps night and money")
	check(gs2.clues == ["crayon_drawing"], "save round-trip keeps clues")
	gs.free()
	gs2.free()

	var store_script := load("res://scenes/store/store.gd")
	check(store_script != null, "store script loads")

	print("\n%s (%d failure(s))" % ["OK" if failures == 0 else "FAILED", failures])
	quit(failures)
