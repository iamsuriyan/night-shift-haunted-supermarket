class_name Upgrades
extends RefCounted
## What you've bought in the Office (data/upgrades.json, names in UPG_<ID> / UPG_<ID>_D),
## and what each one does to a night. Owned ids live in GameState.upgrades.

static var _defs: Dictionary


static func defs() -> Dictionary:
	if _defs.is_empty():
		_defs = JSON.parse_string(FileAccess.get_file_as_string("res://data/upgrades.json"))
	return _defs


static func has(id: String) -> bool:
	return id in GameState.upgrades


static func price(id: String) -> int:
	return int(defs()[id].price)


## Spend savings on an upgrade. Returns false if owned or unaffordable.
static func buy(id: String) -> bool:
	if has(id) or not defs().has(id) or GameState.money < price(id):
		return false
	GameState.money -= price(id)
	GameState.upgrades.append(id)
	GameState.save_game()
	return true


## Items per delivery box.
static func box_items() -> int:
	return StockRoom.BOX_ITEMS * (2 if has("hand_truck") else 1)


## Apply everything owned to a freshly built night.
static func apply(scene: NightScene) -> void:
	if has("thermos"):
		scene.player.walk_speed *= 1.12
	if has("batteries"):
		scene.player.flashlight.spot_range = 14.0
		scene.player.flashlight.light_energy = 3.4
	if has("tubes"):
		for l in scene.store.lights:
			l.light_energy *= 1.25
		scene.store.flicker_light = null
	if has("heater"):
		scene.rules.drowned_extra = 15.0
	if has("door_alarm"):
		scene.rules.freezer_beeper = true
		scene.rules.freezer_warn = 8.0
		scene.rules.freezer_limit = RuleEngine.FREEZER_LIMIT + 6.0
	if has("calendar"):
		var q := QuadMesh.new()
		q.size = Vector2(0.32, 0.48)
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/models/fixtures/calendar.png")
		m.roughness = 0.9
		q.material = m
		var mi := MeshInstance3D.new()
		mi.name = "Calendar"
		mi.mesh = q
		mi.position = Vector3(-6.885, 1.55, 5.35)
		mi.rotation_degrees = Vector3(0, 90, 1.5)
		scene.store.add_child(mi)
	if has("plant"):
		var plant := Node3D.new()
		plant.name = "Fern"
		var pot := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.16
		pm.bottom_radius = 0.12
		pm.height = 0.3
		var clay := StandardMaterial3D.new()
		clay.albedo_color = Color(0.45, 0.25, 0.16)
		pm.material = clay
		pot.mesh = pm
		pot.position.y = 0.15
		plant.add_child(pot)
		var dead := StandardMaterial3D.new()
		dead.albedo_color = Color(0.32, 0.26, 0.14)
		dead.roughness = 1.0
		for i in 9:
			var frond := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(0.05, 0.5, 0.012)
			fm.material = dead
			frond.mesh = fm
			var a := TAU * i / 9.0
			frond.position = Vector3(cos(a) * 0.08, 0.5, sin(a) * 0.08)
			frond.rotation = Vector3(sin(a) * 0.9, -a, cos(a) * 0.9 * -1.0) # drooping outward
			plant.add_child(frond)
		plant.position = Vector3(-6.55, 0, 3.4)
		scene.store.add_child(plant)
	if has("radio"):
		var radio := MeshInstance3D.new()
		radio.name = "Radio"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 0.15, 0.27)
		var bak := StandardMaterial3D.new()
		bak.albedo_color = Color(0.22, 0.13, 0.08)
		bak.roughness = 0.4
		bm.material = bak
		radio.mesh = bm
		radio.position = Vector3(-4.45, 0.95 + 0.075, 3.8)
		var dial := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = 0.025
		dm.bottom_radius = 0.025
		dm.height = 0.02
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(1.0, 0.75, 0.4)
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.6, 0.25)
		dm.material = glow
		dial.mesh = dm
		dial.rotation_degrees.z = 90
		dial.position = Vector3(-0.07, 0.02, 0.06)
		radio.add_child(dial)
		var music := AudioStreamPlayer3D.new()
		music.stream = load("res://assets/audio/sfx/radio_tune.wav")
		music.volume_db = -12.0
		music.unit_size = 1.5
		music.autoplay = true
		radio.add_child(music)
		scene.store.add_child(radio)
