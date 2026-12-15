extends Node
## Headless gameplay integration tests on the all-systems test night (night 0).
## Run: godot --headless res://tests/test_gameplay.tscn

const EXPECTED_CHECKS := 56
var failures := 0
var checks := 0
var scene: NightScene


func check(cond: bool, label: String) -> void:
	checks += 1
	print(("  PASS " if cond else "  FAIL ") + label)
	if not cond:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func wait_until(cond: Callable, max_frames := 1200) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().physics_frame
	return false


func new_scene() -> void:
	if scene:
		scene.queue_free()
		await frames(2)
	GameState.upgrades.clear() # a developer's save must not change the rules under test
	scene = NightScene.new()
	scene.night = 0
	scene.auto_pause = false
	get_tree().root.add_child(scene)
	await frames(5)
	scene.director.start_shift()
	scene.director.time_scale = 0.0 # events only when we say so


func checkout(items: Array, id := "regular") -> Customer:
	var c := scene.customers.spawn(id)
	await frames(1)
	c.debug_checkout(items)
	await wait_until(func(): return scene.station.current == c)
	return c


func drag(it: ItemNode, z: float) -> void:
	scene.station.grab(it)
	# Several small steps so zone transitions are seen like a real finger.
	var from := it.global_position
	for i in 6:
		scene.station.drag_to(from.lerp(Vector3(from.x, from.y, z), (i + 1) / 6.0))
	scene.station.touch_up(Vector2.ZERO)


func _ready() -> void:
	await get_tree().process_frame
	GameState.player_name = "Test"
	await _run()
	if checks < EXPECTED_CHECKS:
		print("  FAIL only %d/%d checks ran (script error?)" % [checks, EXPECTED_CHECKS])
		failures += 1
	print("\n%s (%d failure(s))" % ["OK" if failures == 0 else "FAILED", failures])
	get_tree().quit(failures)


## Every authored night must reference only things that exist.
func validate_nights() -> void:
	const EVENT_TYPES := ["customer", "flicker", "subtitle", "sound", "lights_out", "freezer_ajar"]
	const RULES := ["monitors", "freezer", "faceless", "vampire", "bones", "stroller", "counting", "drowned"]
	var cust: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/customers.json"))
	var problems := []
	var count := 0
	for f in DirAccess.get_files_at("res://data/nights"):
		if not f.ends_with(".json"):
			continue
		count += 1
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/nights/" + f))
		if not d is Dictionary:
			problems.append(f + ": bad JSON")
			continue
		for r in d.get("rules", []):
			if r not in RULES:
				problems.append("%s: unknown rule %s" % [f, r])
			elif tr("RULE_" + r.to_upper()) == "RULE_" + r.to_upper():
				problems.append("%s: rule text missing for %s" % [f, r])
		for p in d.get("stock", {}):
			if ProductDB.get_def(p).is_empty():
				problems.append("%s: unknown product %s" % [f, p])
		for k in ["intro", "title"]:
			if d.has(k) and tr(d[k]) == d[k]:
				problems.append("%s: missing string %s" % [f, d[k]])
		var last := -999
		for e in d.get("events", []):
			var t := NightDirector.parse_time(e.get("at", "x:x"))
			if t < last:
				problems.append("%s: events out of order at %s" % [f, e.at])
			last = t
			if e.get("type") not in EVENT_TYPES:
				problems.append("%s: unknown event type %s" % [f, e.get("type")])
			if e.get("type") == "customer" and not cust.has(e.get("id")):
				problems.append("%s: unknown customer %s" % [f, e.get("id")])
			if e.get("type") == "subtitle" and tr(e.key) == e.key:
				problems.append("%s: missing string %s" % [f, e.key])
			if e.get("type") == "sound" and not ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % e.id):
				problems.append("%s: missing sound %s" % [f, e.id])
	for c in cust:
		if tr("CUST_NAME_" + c.to_upper()) == "CUST_NAME_" + c.to_upper():
			problems.append("customer %s: missing CUST_NAME string" % c)
	for p in ProductDB.defs():
		if tr("PRODUCT_" + p.to_upper()) == "PRODUCT_" + p.to_upper():
			problems.append("product %s: missing PRODUCT string" % p)
	for pr in problems:
		print("    - " + pr)
	check(problems.is_empty(), "%d night files reference only existing content" % count)


func _run() -> void:
	validate_nights()
	# --- Shelves & nav -----------------------------------------------------------
	await new_scene()
	check(scene.store.stock.count_of("milk") > 0, "opening stock placed on shelves")
	var c := scene.customers.spawn("regular")
	var reached := await wait_until(func(): return scene.station.current == c, 60 * 90)
	check(reached, "regular customer shops via navmesh and reaches the counter")
	check(c.basket.size() > 0, "customer took items off the shelves (%d)" % c.basket.size())

	# --- Scanning, bagging, payment -------------------------------------------
	await new_scene()
	c = await checkout(["milk", "peaches"])
	check(scene.station.items.size() == 2, "items placed on the belt")
	var it: ItemNode = scene.station.items[0]
	var p0 := ProductDB.price(it.product)
	drag(it, (Store.BAG_Z.x + Store.BAG_Z.y) / 2)
	check(scene.station.total == p0 and it.scans == 1, "drag belt->bag scans exactly once")
	check(it.bagged, "item released in the bag zone is bagged")
	var it2: ItemNode = scene.station.items[0]
	drag(it2, (Store.BAG_Z.x + Store.BAG_Z.y) / 2)
	var total := scene.station.total
	scene.station.press_total()
	check(scene.station.phase == "paying", "TOTAL moves to payment")
	check(not scene.station.give_change(scene.station.change_due - 1), "short change is refused")
	var due := scene.station.change_due
	check(scene.station.give_change(due), "exact change accepted")
	check(scene.earned == total, "earnings += total (%d)" % scene.earned)

	# --- Double scan on a regular is just an overcharge ---------------------
	await new_scene()
	c = await checkout(["salt"])
	it = scene.station.items[0]
	scene.station.grab(it)
	scene.station.drag_to(Vector3(it.global_position.x, 1, Store.SCANNER_Z.x + 0.2))
	scene.station.drag_to(Vector3(it.global_position.x, 1, Store.BELT_Z.x + 0.3))
	scene.station.drag_to(Vector3(it.global_position.x, 1, Store.SCANNER_Z.x + 0.2))
	scene.station.touch_up(Vector2.ZERO)
	check(it.scans == 2 and scene.station.total == 2 * ProductDB.price("salt"), "dragging back across the glass scans again")
	check(not scene.rules._done, "double scan on a regular breaks no rule")

	# --- Faceless: double scan kills ----------------------------------------
	await new_scene()
	var died := [""]
	scene.rules.violated.connect(func(r): died[0] = r)
	c = await checkout(["peaches"], "faceless")
	it = scene.station.items[0]
	scene.station.grab(it)
	scene.station.drag_to(Vector3(it.global_position.x, 1, Store.SCANNER_Z.x + 0.2))
	check(died[0] == "", "first scan for the boy is fine")
	scene.station.drag_to(Vector3(it.global_position.x, 1, Store.BELT_Z.x + 0.3))
	scene.station.drag_to(Vector3(it.global_position.x, 1, Store.SCANNER_Z.x + 0.2))
	check(died[0] == "faceless", "second scan for the faceless boy violates the rule")
	await wait_until(func(): return scene._ended, 600)
	check(scene._ended, "death sequence ends the night")

	# --- Vampire: non-red item kills, red drink is fine ----------------------
	await new_scene()
	died = [""]
	scene.rules.violated.connect(func(r): died[0] = r)
	c = await checkout(["red_soda", "liver"], "tall_gentleman")
	for x in scene.station.items.duplicate():
		if x.product == "red_soda":
			drag(x, Store.BAG_Z.x + 0.5)
	check(died[0] == "", "red soda for the tall gentleman is fine")
	for x in scene.station.items.duplicate():
		if x.product == "liver":
			drag(x, Store.BAG_Z.x + 0.5)
	check(died[0] == "vampire", "ringing up liver for him violates the rule")

	# --- Monitors: looking during flicker kills, looking away doesn't ------
	await new_scene()
	died = [""]
	scene.rules.violated.connect(func(r): died[0] = r)
	scene.station.enter()
	await frames(40)
	var cam := scene.player.camera
	scene.store.monitors.flicker(5.0)
	cam.look_at(scene.store.monitors.global_position + Vector3(0, 0.25, 0))
	await frames(30)
	check(died[0] == "", "a glance (0.5s) is survivable")
	cam.rotation = Vector3.ZERO
	scene.player.rotation_degrees.y = 90.0 # look away
	await frames(60)
	check(died[0] == "", "looking away is safe")
	cam.look_at(scene.store.monitors.global_position + Vector3(0, 0.25, 0))
	await frames(90)
	check(died[0] == "monitors", "staring at flickering monitors violates rule 1")

	# --- Freezer: door left open kills ---------------------------------------
	await new_scene()
	died = [""]
	scene.rules.violated.connect(func(r): died[0] = r)
	scene.store.freezer_door.set_open(true)
	scene.store.freezer_door.open_time = RuleEngine.FREEZER_LIMIT - 0.5
	await frames(20)
	check(died[0] == "", "freezer open just under the limit is fine")
	await frames(30)
	check(died[0] == "freezer", "freezer left open violates rule 2")

	# --- Bones: return the bone and he leaves peacefully ---------------------
	await new_scene()
	died = [""]
	scene.rules.violated.connect(func(r): died[0] = r)
	c = scene.customers.spawn("bone_man")
	await frames(2)
	c.lost_bone = true
	scene.player.carrying = "bone"
	c.interact(scene.player)
	check(not c.lost_bone and c.bone_returned, "giving the bone back clears it")
	EventBus.customer_left.emit(c)
	check(died[0] == "", "he leaves without incident")
	c.lost_bone = true
	EventBus.customer_left.emit(c)
	check(died[0] == "bones", "leaving with a lost bone violates the rule")

	# --- Counting man: scan nearest-first; out of order kills ----------------
	await new_scene()
	died = [""]
	scene.rules.violated.connect(func(r): died[0] = r)
	c = await checkout(["salt", "matches", "water"], "counting_man")
	var placed := scene.station.placed.duplicate()
	check(placed.size() == 3 and placed[0].global_position.z < placed[2].global_position.z,
		"his items lie single file, first nearest the scanner")
	drag(placed[0], Store.BAG_Z.x + 0.5)
	check(died[0] == "", "scanning his first item first is fine")
	drag(placed[2], Store.BAG_Z.x + 0.5)
	check(died[0] == "counting", "skipping ahead violates the counting rule")

	# --- Stroller: looking into the pram kills --------------------------------
	await new_scene()
	died = [""]
	scene.rules.violated.connect(func(r): died[0] = r)
	c = scene.customers.spawn("mother")
	await frames(3)
	c.set_physics_process(false) # stand still for the test
	c.global_position = scene.player.global_position + Vector3(0, 0, -2.8)
	c.rotation.y = 0.0 # facing the player, pram between them
	await frames(10)
	check(c.body.pram != null, "the mother has a pram")
	scene.player.rotation_degrees.y = 90.0
	await frames(30)
	check(died[0] == "", "not looking at the pram is safe")
	scene.player.camera.look_at(c.body.pram.global_position + Vector3(0, 0.7, 0))
	await frames(100)
	check(died[0] == "stroller", "staring into the pram violates the rule")

	# --- Drowned boy: kept waiting kills ---------------------------------------
	await new_scene()
	died = [""]
	scene.rules.violated.connect(func(r): died[0] = r)
	c = await checkout(["water"], "drowned_boy")
	c.waited = RuleEngine.DROWNED_LIMIT - 1.0
	await frames(10)
	check(died[0] == "", "he waits a little")
	await frames(70)
	check(died[0] == "drowned", "kept waiting past the limit violates the rule")

	# --- Restocking from delivery boxes ----------------------------------------------
	await new_scene()
	var room := scene.store.stock_room
	var stack: StockRoom.BoxStack = room.stacks[0]
	var prod := stack.product
	var before_boxes := stack.boxes
	var slot: StockRoom.ShelfSlot = null
	for sl in room.slots:
		if sl.section.product == prod:
			slot = sl
			break
	check(slot != null and not slot.can_interact(scene.player), "a shelf can't be stocked empty-handed")
	stack.interact(scene.player)
	check(scene.player.box_product == prod and stack.boxes == before_boxes - 1, "tapping a stack picks up a box of %s" % prod)
	var had: int = slot.section.count
	var cap: int = scene.store.stock.capacity(slot.section, prod)
	slot.interact(scene.player)
	await wait_until(func(): return not slot._busy, 300)
	var added: int = slot.section.count - had
	check(added == mini(cap - had, StockRoom.BOX_ITEMS) and added > 0, "stocking adds items to the shelf (+%d)" % added)
	check(scene.player.box_left == StockRoom.BOX_ITEMS - added, "and takes them out of the box")

	# --- Clues: pick one up, read it, it rides out with the night's result ------------
	await new_scene()
	check(Clues.defs().size() >= 10 and Clues.for_night(1).size() >= 1, "clue data loads (%d clues)" % Clues.defs().size())
	var bad := []
	for cid in Clues.defs():
		if Clues.title(cid).begins_with("CLUE_") or Clues.body(cid).begins_with("CLUE_") or not Clues.KINDS.has(Clues.defs()[cid].kind):
			bad.append(cid)
	check(bad.is_empty(), "every clue has a title, text and known kind %s" % [bad])
	var item := Clues.Item.new()
	item.setup("dale_note_1")
	item.picked.connect(scene._on_clue)
	scene.store.add_child(item)
	await frames(1)
	item.interact(scene.player)
	check("dale_note_1" in scene.found_clues and scene.journal.visible and get_tree().paused,
		"picking up a clue opens it in the journal")
	scene.journal.close()
	await get_tree().create_timer(0.3, true).timeout
	check(not get_tree().paused and not scene.journal.visible, "closing the journal resumes the night")
	var res := [{}]
	scene.finished.connect(func(r): res[0] = r)
	scene.end_night(true, "")
	check(res[0].get("clues", []) == ["dale_note_1"], "tonight's clues are reported with the result")

	# --- Office: buying upgrades, and what they do ------------------------------------
	var saved := GameState.to_dict()
	GameState.upgrades.clear()
	GameState.money = 1000
	check(not Upgrades.buy("door_alarm"), "can't buy what you can't afford")
	GameState.money = 100000
	var ok_buy := Upgrades.buy("door_alarm") and Upgrades.buy("hand_truck") and Upgrades.buy("thermos") and Upgrades.buy("tubes")
	check(ok_buy and GameState.money == 100000 - 9000 - 5000 - 2500 - 6000, "buying deducts from savings")
	check(not Upgrades.buy("thermos"), "can't buy the same thing twice")
	scene.queue_free()
	await frames(2)
	scene = NightScene.new()
	scene.night = 0
	scene.auto_pause = false
	get_tree().root.add_child(scene)
	await frames(5)
	check(scene.rules.freezer_limit > RuleEngine.FREEZER_LIMIT and scene.rules.freezer_beeper, "door alarm buys time at the freezer")
	check(Upgrades.box_items() == 2 * StockRoom.BOX_ITEMS and scene.player.walk_speed > 2.5, "hand truck and thermos apply")
	check(scene.store.flicker_light == null, "new tubes stop the flicker")
	GameState.from_dict(saved)
	GameState.save_game()

	# --- Outside: walk out of the store; 6:00 brings the bus ----------------------
	await new_scene()
	var result := [{}]
	scene.finished.connect(func(r): result[0] = r)
	var p := scene.player
	p.global_position = Vector3(0, 0.1, 7.5)
	p.rotation.y = 0.0
	p.move_input = Vector2(0, 1) # walk backwards (+z), out through the front doors
	var outside := await wait_until(func(): return p.global_position.z > 14.0, 600)
	p.move_input = Vector2.ZERO
	check(outside, "the player can walk out through the front doors (z %.1f)" % p.global_position.z)
	check(not Exterior.is_indoors(p.global_position) and p.is_on_floor(), "there is ground outside")
	p.global_position = Vector3(0, 0.3, 30.5)
	p.move_input = Vector2(0, 1)
	await frames(60)
	p.move_input = Vector2.ZERO
	check(p.global_position.z < 31.6, "the far side of the road is walled off")
	scene.earned = 0
	scene._on_dawn()
	check(scene._ended and result[0].get("reason") == "quota", "6:00 short of quota still fails the night")
	await new_scene()
	result = [{}]
	scene.finished.connect(func(r): result[0] = r)
	var bus := scene.store.exterior.bus
	scene.earned = scene.def.get("quota", 0)
	scene.customers.spawn("regular")
	scene._on_dawn()
	check(scene._clocked_out and not scene._ended and scene.customers.active_count() == 0,
		"6:00 with quota made: shift over, customers gone, night not yet ended")
	check(await wait_until(func(): return bus.state == "waiting", 900), "the bus arrives and opens its door")
	scene.player.global_position = bus.door_outside() + Vector3(0, 0.1, 0)
	var to_door := bus.door_target.global_position - scene.player.global_position
	scene.player.rotation.y = atan2(-to_door.x, -to_door.z)
	await frames(3)
	check(scene.player.get_focus_target() == bus.door_target, "the open bus door can be tapped")
	scene.player.try_interact()
	check(await wait_until(func(): return result[0].has("success"), 900) and result[0].success,
		"boarding the bus ends the night as a success")
	scene.queue_free()
	await frames(2)
