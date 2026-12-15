class_name NightScene
extends Node3D
## One playable night. Owns the store, player, HUD and the night's systems,
## and reports the outcome through `finished`.

signal finished(result: Dictionary) ## {success: bool, reason: String, earned: int, quota: int}
signal quit_to_menu

var night := 1
var def: Dictionary
var store: Store
var player: Player
var hud: HUD
var director: NightDirector
var customers: CustomerManager
var station: CheckoutStation
var register_ui: RegisterUI
var rules: RuleEngine
var death: DeathSequence
var rule_note: RuleNote
var pause_menu: PauseMenu
var fx: CameraFX
var earned := 0 ## cents taken tonight
var auto_pause := true ## pause on app focus loss (off for automated screenshots)
var _ended := false
var _clocked_out := false ## 6:00 with quota met: waiting for the bus
var _outside := false
var _fade: ColorRect
var journal: Journal
var found_clues: Array = [] ## picked up tonight; saved only if you survive


func _ready() -> void:
	def = NightDirector.load_def(night)
	store = Store.new()
	add_child(store)
	_stock_shelves()
	_place_clues()

	player = Player.new()
	player.position = Vector3(0, 0.1, 4.6) # head of the centre aisle, clear of the queue
	add_child(player)
	fx = CameraFX.new()
	player.camera.add_child(fx)
	if OS.is_debug_build():
		var probe := PerfProbe.new()
		probe.scene = self
		add_child(probe)

	customers = CustomerManager.new()
	customers.store = store
	customers.player = player
	add_child(customers)

	var ui := CanvasLayer.new()
	ui.layer = 2
	add_child(ui)
	hud = HUD.new()
	hud.player = player
	ui.add_child(hud)
	hud.rules_pressed.connect(open_rules)
	hud.pause_pressed.connect(pause)

	register_ui = RegisterUI.new()
	hud._safe.add_child(register_ui) # same safe-area frame as the HUD icons
	station = CheckoutStation.new()
	station.store = store
	station.player = player
	station.manager = customers
	station.ui = register_ui
	add_child(station)
	register_ui.station = station
	register_ui.leave_pressed.connect(_leave_register)
	station.sale_finished.connect(func(_total, kept): add_earnings(kept))
	hud.touch.station = station
	(store.get_node("Register") as Interactable).used.connect(func(_p): _enter_register())

	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(_fade)

	rule_note = RuleNote.new()
	ui.add_child(rule_note)
	rule_note.set_rules(active_rules())
	rule_note.closed.connect(func(): hud.touch.release_all())

	journal = Journal.new()
	ui.add_child(journal)
	journal.closed.connect(func():
		hud.touch.release_all()
		if pause_menu.visible:
			return
		get_tree().paused = false)

	pause_menu = PauseMenu.new()
	ui.add_child(pause_menu)
	pause_menu.resume_pressed.connect(resume)
	pause_menu.rules_pressed.connect(func(): resume(); open_rules())
	pause_menu.journal_pressed.connect(func(): journal.extra = found_clues; journal.open())
	pause_menu.settings_pressed.connect(func(): get_tree().root.get_node("Main").open_settings())
	pause_menu.quit_pressed.connect(func(): get_tree().paused = false; quit_to_menu.emit())

	director = NightDirector.new()
	add_child(director)
	director.setup(def)
	director.clock_changed.connect(_on_clock)
	director.phase_changed.connect(_on_phase)
	director.event_fired.connect(_on_event)
	director.dawn.connect(_on_dawn)

	death = DeathSequence.new()
	death.scene = self
	add_child(death)
	rules = RuleEngine.new()
	rules.scene = self
	add_child(rules)
	rules.setup(def.get("rules", []))
	rules.violated.connect(_on_rule_violated)
	Upgrades.apply(self)

	(store.get_node("RuleSheet") as Interactable).used.connect(func(_p): open_rules())
	EventBus.show_message.connect(_on_message)
	EventBus.customer_entered.connect(_on_customer_entered)

	_on_clock(NightDirector.PREP_START_MINUTES)
	hud.set_quota(earned, def.get("quota", 0))
	if def.has("intro"):
		hud.show_subtitle(tr(def.intro), 6.0)
	if night <= 2:
		get_tree().create_timer(7.0).timeout.connect(func():
			if is_inside_tree() and director.phase == NightDirector.Phase.PREP:
				hud.show_subtitle(tr("MSG_STOCK_HINT"), 8.0))
	if not DisplayServer.is_touchscreen_available():
		hud.set_controls_visible(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_start_ambience()
	Settings.changed.connect(_apply_settings)
	_apply_settings()


func _apply_settings() -> void:
	hud.touch.look_scale = Settings.look_sensitivity
	if hud.touch.left_handed != Settings.left_handed:
		hud.touch.left_handed = Settings.left_handed
		hud.apply_handedness()
	fx.set_param("grain", 0.05 if Settings.film_grain else 0.0)


func _exit_tree() -> void:
	Sfx.stop_all_loops()


func _start_ambience() -> void:
	Sfx.loop("fluorescent_hum", -20.0)
	Sfx.loop("drone", -16.0)
	Sfx.loop("freezer_hum", -6.0, store, Vector3(4.5, 1.2, -10.5))
	Sfx.loop("night_wind", -34.0)


## Opening stock: {"milk": 2, ...} = number of shelf sections to fill with each product.
func _stock_shelves() -> void:
	var sec_i := 0
	var order: Array = store.stock.sections.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = night * 7919
	# Deterministic shuffle so a night's shelves look the same on every retry.
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	# The day shift left the shelves thin: a few of everything out front, the rest still boxed
	# up in the back. "stock_thin" is how full the shelves start (fraction of stock_fill).
	var stock_def: Dictionary = def.get("stock", {})
	var thin: float = def.get("stock_thin", 0.35)
	var fill: float = def.get("stock_fill", 1.0)
	var boxes := {}
	for product in stock_def:
		boxes[product] = clampi(int(stock_def[product]), 1, 4)
		for k in int(stock_def[product]):
			if sec_i >= order.size():
				break
			var s: Dictionary = order[sec_i]
			var cap := store.stock.capacity(s, product)
			store.stock.stock_section(s.index, product, maxi(1, int(cap * fill * thin)))
			sec_i += 1
	store.stock_room.build(boxes)


## Tonight's notes, letters and photos, unless you already have them.
func _place_clues() -> void:
	for id in Clues.for_night(night):
		if id in GameState.clues:
			continue
		var item := Clues.Item.new()
		item.setup(id)
		item.picked.connect(_on_clue)
		store.add_child(item)


func _on_clue(id: String) -> void:
	if id not in found_clues:
		found_clues.append(id)
	hud.show_subtitle(tr("MSG_CLUE_FOUND"), 3.0)
	hud.touch.release_all()
	journal.extra = found_clues
	get_tree().paused = true
	journal.open(id)


func active_rules() -> Array:
	var out := []
	for id in def.get("rules", []):
		out.append({"key": "RULE_" + String(id).to_upper(), "style": "normal"})
	return out


func open_rules() -> void:
	hud.touch.release_all()
	rule_note.open()


func pause() -> void:
	if _ended:
		return
	hud.touch.release_all()
	get_tree().paused = true
	pause_menu.visible = true


func resume() -> void:
	pause_menu.visible = false
	get_tree().paused = false


func add_earnings(cents: int) -> void:
	earned += cents
	hud.set_quota(earned, def.get("quota", 0))


func _enter_register() -> void:
	hud.touch.release_all()
	hud.set_station_mode(true)
	station.enter()


func _leave_register() -> void:
	hud.touch.release_all()
	hud.set_station_mode(false)
	station.exit()


func _on_message(key: String) -> void:
	hud.show_subtitle(tr(key))


func _on_customer_entered(_c: Node) -> void:
	Sfx.play("door_chime", -4.0)


func _on_clock(m: int) -> void:
	var phase_text := tr("HUD_NIGHT") % night
	if director and director.phase == NightDirector.Phase.PREP:
		phase_text += "  ·  " + tr("HUD_PREP")
	hud.set_clock(m, phase_text)
	store.monitors.clock_minutes = m


func _on_phase(p: int) -> void:
	if p == NightDirector.Phase.SHIFT:
		hud.show_subtitle(tr("MSG_DOORS_OPEN"))
		Sfx.play("thud", -6.0)


func _on_event(e: Dictionary) -> void:
	match e.get("type"):
		"subtitle":
			hud.show_subtitle(tr(e.key), e.get("seconds", 4.0))
		"customer":
			customers.spawn(e.id)
		"flicker":
			store.monitors.flicker(float(e.get("seconds", 6.0)))
		"sound":
			Sfx.play(e.id, float(e.get("db", 0.0)))
		"lights_out":
			_lights_out(float(e.get("seconds", 4.0)))
		"freezer_ajar":
			if not store.freezer_door.is_open:
				store.freezer_door.set_open(true)
				Sfx.play_at("door_creak", store.freezer_door.global_position + Vector3(0, 1.2, 0), self, 4.0)


func _lights_out(seconds: float) -> void:
	for l in store.lights:
		l.visible = false
	Sfx.play("thud")
	await get_tree().create_timer(seconds).timeout
	if is_inside_tree():
		for l in store.lights:
			l.visible = true


func _on_rule_violated(rule_id: String) -> void:
	if _ended or _clocked_out:
		return
	_leave_register()
	player.mode = "dead"
	hud.set_controls_visible(false)
	await death.play(rule_id)
	end_night(false, "death")


func _on_dawn() -> void:
	var quota: int = def.get("quota", 0)
	if earned >= quota:
		clock_out()
	else:
		end_night(false, "quota")


## 6:00 AM and the quota's made: the store lets you go. The rules stop, the customers are gone,
## and the Route 13 bus pulls up out front. The night ends when you get on it.
func clock_out() -> void:
	if _clocked_out or _ended:
		return
	_clocked_out = true
	director.end()
	rules.set_process(false)
	rules.set_physics_process(false)
	customers.vanish_all()
	_leave_register()
	hud.show_subtitle(tr("MSG_SHIFT_OVER"), 7.0)
	Sfx.stop_loop("drone", 3.0)
	# First grey in the sky.
	var tw := create_tween().set_parallel()
	tw.tween_property(store.env, "background_color", Color(0.05, 0.06, 0.09), 20.0)
	tw.tween_property(store.env, "fog_light_color", Color(0.1, 0.11, 0.14), 20.0)
	tw.tween_property(store.env, "ambient_light_energy", 0.8, 20.0)
	store.exterior.bus.boarded.connect(_board_bus, CONNECT_ONE_SHOT)
	store.exterior.bus.arrive()


func _board_bus() -> void:
	var bus := store.exterior.bus
	player.mode = "cutscene"
	hud.set_controls_visible(false)
	hud.touch.release_all()
	var tw := create_tween()
	tw.tween_property(player, "global_position", bus.door_outside(), 0.6)
	tw.tween_property(player, "global_position", bus.door_inside(), 0.9)
	tw.tween_callback(bus.leave)
	tw.tween_property(_fade, "modulate:a", 1.0, 2.0)
	tw.tween_interval(1.5)
	await tw.finished
	if is_inside_tree():
		end_night(true, "")


func end_night(success: bool, reason: String) -> void:
	if _ended:
		return
	_ended = true
	director.end()
	hud.touch.release_all()
	finished.emit({"success": success, "reason": reason, "earned": earned, "quota": def.get("quota", 0),
		"clues": found_clues.duplicate()})


func _process(_delta: float) -> void:
	# Outside, the hum of the tubes falls away and the wind takes over.
	var out := not Exterior.is_indoors(player.global_position)
	if out != _outside:
		_outside = out
		Sfx.loop("fluorescent_hum", -40.0 if out else -20.0)
		Sfx.loop("night_wind", -12.0 if out else -34.0)


func _notification(what: int) -> void:
	# Auto-pause when the app loses focus (phone call, home button).
	# On Android, overlays (notification shade, OEM game toolbars) steal focus without the app
	# leaving, so only a real background (PAUSED) counts there.
	var leaving := what == NOTIFICATION_APPLICATION_PAUSED
	if OS.get_name() != "Android":
		leaving = leaving or what == NOTIFICATION_APPLICATION_FOCUS_OUT
	if leaving and auto_pause and not _ended and is_inside_tree():
		pause()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_ESCAPE: pause() if not get_tree().paused else resume()
			KEY_TAB: open_rules()
			# Debug-build perf bisection (adb shell input keyevent KEYCODE_F1..F5).
			KEY_F1 when OS.is_debug_build():
				register_ui.visible = not register_ui.visible
				print("DBG register_ui ", register_ui.visible)
			KEY_F2 when OS.is_debug_build():
				fx.visible = not fx.visible
				print("DBG camera_fx ", fx.visible)
			KEY_F3 when OS.is_debug_build():
				for i in range(2, store.lights.size()):
					store.lights[i].visible = not store.lights[i].visible
				print("DBG lights>=2 ", store.lights[2].visible)
			KEY_F4 when OS.is_debug_build():
				hud.visible = not hud.visible
				print("DBG hud ", hud.visible)
			KEY_F5 when OS.is_debug_build():
				player.flashlight.visible = not player.flashlight.visible
				print("DBG flashlight ", player.flashlight.visible)
	elif event is InputEventMouseButton and event.pressed and not DisplayServer.is_touchscreen_available() \
			and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
