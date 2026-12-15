extends Node

var _settings: SettingsMenu
## App flow: main menu -> (time card) -> night -> dawn report -> next night / retry.

var current: Node
var ui_layer: CanvasLayer


func _ready() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_debug_shot(a.substr(7))
			return
	go_menu()


## Debug: jump straight to a screen for screenshots/tests (godot ... -- --shot=rules).
func _debug_shot(which: String) -> void:
	if GameState.player_name == "":
		GameState.player_name = "Sam"
	match which:
		"menu": go_menu()
		"timecard":
			go_menu()
			ui_layer.add_child(TimeCard.new())
		"night", "rules", "pause":
			start_night()
			current.auto_pause = false
			await get_tree().process_frame
			if which == "rules": current.open_rules()
			if which == "pause": current.pause()
		"settings":
			open_settings()
		"products":
			GameState.night = 0
			start_night()
			var n: NightScene = current
			n.auto_pause = false
			n.director.time_scale = 0.0
			var ids := ProductDB.defs().keys()
			for i in ids.size():
				var mi := MeshInstance3D.new()
				mi.mesh = ProductDB.mesh_for(ids[i])
				n.add_child(mi)
				mi.position = Vector3(-4.0 + (i % 7) * 0.2 + 0.1, Store.COUNTER_TOP, 4.35 + (i / 7) * 0.9 + 0.5)
			n._enter_register()
		"walk":
			# Side view of every look walking in place (for judging gaits).
			GameState.night = 0
			start_night()
			var n: NightScene = current
			n.auto_pause = false
			n.director.time_scale = 0.0
			var looks := ["pale_man", "ghost", "vampire", "skeleton", "faceless", "halloway"]
			if OS.get_cmdline_user_args().has("--new"):
				looks = ["bride", "mother", "counting_man", "drowned", "mail_carrier"]
			for i in looks.size():
				var m := Mannequin.new()
				n.add_child(m)
				m.build(looks[i])
				m.position = Vector3(-2.9 + i * 1.3, 0, 3.6)
				m.rotation.y = -PI / 2
				m.walking = true
				m.speed = 1.1
			n.player.global_position = Vector3(0, 0.1, 7.6)
			n.player.rotation.y = 0
		"lineup":
			GameState.night = 0
			start_night()
			var n: NightScene = current
			n.auto_pause = false
			n.director.time_scale = 0.0
			var looks := ["pale_man", "ghost", "vampire", "skeleton", "faceless", "halloway"]
			for i in looks.size():
				var m := Mannequin.new()
				n.add_child(m)
				m.build(looks[i])
				m.position = Vector3(-2.6 + i * 1.05, 0, 3.2)
			n.player.global_position = Vector3(0, 0.1, 7.4)
			n.player.rotation.y = 0
		"checkout", "paying", "customers", "death":
			GameState.night = 0
			start_night()
			var n: NightScene = current
			n.auto_pause = false
			await get_tree().create_timer(0.3).timeout
			n.director.start_shift()
			n.director.time_scale = 0.0
			if which == "customers":
				for id in ["regular", "widow", "tall_gentleman", "bone_man", "faceless"]:
					n.customers.spawn(id)
					await get_tree().create_timer(0.7).timeout
				n.player.global_position = Vector3(0, 0.1, 5.5)
				return
			if which == "death":
				n.rules._violate("vampire")
				return
			var c := n.customers.spawn("widow" if which == "paying" else "regular")
			await get_tree().process_frame
			c.debug_checkout(["milk", "peaches", "red_soda", "cereal"])
			n._enter_register()
			while n.station.current != c:
				await get_tree().process_frame
			if which == "paying":
				for it in n.station.items.duplicate():
					n.station.grab(it)
					for z in [6.4, 6.0, 5.5, 4.6]:
						n.station.drag_to(Vector3(it.global_position.x, 1, z))
					n.station.touch_up(Vector2.ZERO)
				n.station.press_total()
		"view":
			# --pos=x,y,z --yaw=deg [--pitch=deg] [--doors]: look at any spot in the store.
			GameState.night = 0
			start_night()
			var n: NightScene = current
			n.auto_pause = false
			await get_tree().create_timer(0.3).timeout
			var args := {}
			for a in OS.get_cmdline_user_args():
				var kv := a.trim_prefix("--").split("=")
				args[kv[0]] = kv[1] if kv.size() > 1 else ""
			var p: PackedStringArray = args.get("pos", "0,0.1,0").split(",")
			n.player.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
			n.player.rotation.y = deg_to_rad(float(args.get("yaw", "0")))
			n.player._pitch = float(args.get("pitch", "0"))
			n.player.head.rotation_degrees.x = n.player._pitch
			if args.has("doors"):
				n.store.entrance.open_for(30.0)
			if args.has("clue"):
				var it := Clues.Item.new()
				it.setup(args.clue)
				n.store.add_child(it)
			if args.has("journal"):
				n.found_clues = Clues.defs().keys()
				n.journal.extra = n.found_clues
				n.journal.open(args.journal)
			if args.has("decor"):
				GameState.upgrades.assign(["calendar", "plant", "radio"])
				Upgrades.apply(n)
			if args.has("box"):
				n.player.pick_up_box(args.box, StockRoom.BOX_ITEMS)
			if args.has("freezer"):
				n.store.freezer_door.set_open(true)
			if args.has("bus"):
				# --bus: skip to 6:00 with the quota made; --bus=parked puts it at the stop now.
				n.earned = 999999
				n.clock_out()
				if args.bus == "parked":
					var bus: NightBus = n.store.exterior.bus
					bus.get_tree().create_timer(0.1).timeout.connect(func():
						for t in bus.get_tree().get_processed_tweens():
							t.custom_step(30.0))
		"office":
			GameState.money = 15500
			GameState.upgrades.assign(["thermos", "plant"])
			GameState.night = 4
			open_office()
		"counter":
			GameState.night = 0
			start_night()
			var n: NightScene = current
			n.auto_pause = false
			await get_tree().create_timer(0.3).timeout
			n.player.global_position = Vector3(-5.6, 0.1, 9.4)
			n.player.rotation.y = deg_to_rad(-12)
		"dawn_ok", "dawn_fail":
			var ok := which == "dawn_ok"
			var r := {"success": ok, "reason": "" if ok else "death", "earned": 14250, "quota": 12000, "wage": 3800}
			var report := DawnReport.new()
			report.result = r
			report.night = 3
			_swap(report)


func _swap(node: Node) -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for c in ui_layer.get_children():
		c.queue_free()
	if current:
		current.queue_free()
	current = node
	add_child(node)


func go_menu() -> void:
	var menu := MainMenu.new()
	_swap(menu)
	menu.clock_in_pressed.connect(_on_clock_in)
	menu.settings_pressed.connect(open_settings)


## Settings live on their own top layer so both the menu and the pause screen can use them.
func open_settings() -> void:
	if _settings == null:
		var layer := CanvasLayer.new()
		layer.layer = 10
		add_child(layer)
		_settings = SettingsMenu.new()
		layer.add_child(_settings)
	_settings.open()


func _on_clock_in() -> void:
	if GameState.player_name != "":
		start_night()
		return
	var card := TimeCard.new()
	ui_layer.add_child(card)
	card.punched.connect(func(n: String):
		GameState.player_name = n
		GameState.save_game()
		start_night())


func start_night() -> void:
	var scene := NightScene.new()
	scene.night = GameState.night
	_swap(scene)
	scene.finished.connect(_on_night_finished)
	scene.quit_to_menu.connect(go_menu)


## Between nights: spend wages, then clock in.
func open_office() -> void:
	var office := Office.new()
	office.night = GameState.night
	_swap(office)
	office.clock_in_pressed.connect(start_night)


func _on_night_finished(result: Dictionary) -> void:
	if result.success:
		result["wage"] = Progression.wage_for(GameState.night, result.earned, result.quota)
		GameState.money += result.wage
		for id in result.get("clues", []):
			if id not in GameState.clues:
				GameState.clues.append(id)
		GameState.night += 1
		GameState.save_game()
	var report := DawnReport.new()
	report.result = result
	report.night = GameState.night - 1 if result.success else GameState.night
	# Let the last frame of the night (or the death) linger before the receipt.
	await get_tree().create_timer(0.6).timeout
	_swap(report)
	report.continue_pressed.connect(open_office)
	report.retry_pressed.connect(start_night)
