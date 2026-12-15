class_name RuleEngine
extends Node
## Enforces the night's posted rules. Continuous rules (monitors, freezer) are checked every
## frame; event rules (faceless, vampire, bones) react to EventBus signals.
## Most rules warn first (sound, red pulse, caption) so death is always telegraphed.

signal warned(rule_id: String)
signal violated(rule_id: String)

const GAZE_LIMIT := 1.1 ## seconds of looking at a flickering monitor
const GAZE_ANGLE := 24.0 ## degrees from view centre that counts as "looking"
const FREEZER_WARN := 12.0
const FREEZER_LIMIT := 22.0
const STROLLER_LIMIT := 1.4 ## seconds looking into the pram
const STROLLER_ANGLE := 16.0
const DROWNED_WARN := 30.0 ## seconds the drowned boy will wait
const DROWNED_LIMIT := 48.0

var freezer_warn := FREEZER_WARN ## upgrades move these
var freezer_limit := FREEZER_LIMIT
var drowned_extra := 0.0
var freezer_beeper := false

var scene: NightScene
var active: Array = []
var _gaze := 0.0
var _warned := {}
var _done := false
var _heart_t := 0.0
var _pram_gaze := 0.0


func setup(rule_ids: Array) -> void:
	active = rule_ids
	EventBus.item_scanned.connect(_on_item_scanned)
	EventBus.customer_left.connect(_on_customer_left)
	EventBus.monitor_flicker_started.connect(_on_flicker_start)
	EventBus.monitor_flicker_ended.connect(_on_flicker_end)


func has(rule_id: String) -> bool:
	return rule_id in active


func _process(delta: float) -> void:
	if _done:
		return
	var danger := 0.0
	if has("monitors"):
		danger = maxf(danger, _check_monitors(delta))
	if has("freezer"):
		danger = maxf(danger, _check_freezer())
	if has("stroller"):
		danger = maxf(danger, _check_stroller(delta))
	if has("drowned"):
		danger = maxf(danger, _check_drowned())
	scene.fx.set_param("danger", danger)
	# Heartbeat quickens with danger.
	if danger > 0.15:
		_heart_t -= delta
		if _heart_t <= 0.0:
			Sfx.play("heartbeat", lerpf(-14.0, 0.0, danger))
			_heart_t = lerpf(1.1, 0.45, danger)


func _check_monitors(delta: float) -> float:
	var m := scene.store.monitors
	if not m.flickering:
		_gaze = maxf(0.0, _gaze - delta * 2.0)
		return 0.0
	var cam := scene.player.camera
	var fwd := -cam.global_basis.z
	var looking := false
	for p in m.screen_centres():
		var to: Vector3 = p - cam.global_position
		if to.length() < 9.0 and rad_to_deg(fwd.angle_to(to.normalized())) < GAZE_ANGLE:
			looking = true
	_gaze = _gaze + delta if looking else maxf(0.0, _gaze - delta * 1.5)
	if _gaze > 0.2:
		_warn("monitors")
	if _gaze >= GAZE_LIMIT:
		_violate("monitors")
	return clampf(_gaze / GAZE_LIMIT, 0.0, 1.0)


func _check_freezer() -> float:
	var door := scene.store.freezer_door
	if not door.is_open:
		_warned.erase("freezer")
		return 0.0
	var t := door.open_time
	if t > freezer_warn:
		if not _warned.has("freezer"):
			if freezer_beeper:
				Sfx.play_at("error", door.global_position + Vector3(-0.8, 2.2, 0.2), scene, 4.0, 1.6)
			else:
				Sfx.play_at("whisper", door.global_position + Vector3(0.7, 1.5, -0.5), scene, 2.0)
		_warn("freezer")
	if t >= freezer_limit:
		_violate("freezer")
	return clampf((t - freezer_warn * 0.6) / (freezer_limit - freezer_warn * 0.6), 0.0, 1.0)


## Don't look into the mother's pram. Occluders (the counter) block the look.
func _check_stroller(delta: float) -> float:
	var cam := scene.player.camera
	var fwd := -cam.global_basis.z
	var looking := false
	for c in get_tree().get_nodes_in_group("customers"):
		var cu := c as Customer
		if cu.body.pram == null or cu.state == Customer.S.GONE:
			continue
		var p: Vector3 = cu.body.pram.global_position + Vector3(0, 0.7, 0)
		var to := p - cam.global_position
		if to.length() > 5.0 or rad_to_deg(fwd.angle_to(to.normalized())) > STROLLER_ANGLE:
			continue
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, 1, [cu.get_rid()])
		if scene.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			looking = true
	_pram_gaze = _pram_gaze + delta if looking else maxf(0.0, _pram_gaze - delta)
	if _pram_gaze > 0.35:
		_warn("stroller")
	if _pram_gaze >= STROLLER_LIMIT:
		_violate("stroller")
	return clampf(_pram_gaze / STROLLER_LIMIT, 0.0, 1.0)


## Don't keep the drowned boy waiting: the water rises while he does.
func _check_drowned() -> float:
	var worst := 0.0
	for c in get_tree().get_nodes_in_group("customers"):
		var cu := c as Customer
		if cu.def.get("rule", "") != "drowned" or cu.state == Customer.S.GONE or cu.state == Customer.S.LEAVING:
			continue
		if cu.waited > DROWNED_WARN + drowned_extra:
			_warn("drowned")
		if cu.waited >= DROWNED_LIMIT + drowned_extra:
			_violate("drowned")
		worst = maxf(worst, clampf((cu.waited - DROWNED_WARN * 0.7) / (DROWNED_LIMIT - DROWNED_WARN * 0.7), 0.0, 1.0))
	return worst


func _on_flicker_start() -> void:
	if not _done:
		Sfx.loop("static", -4.0, scene.store, scene.store.monitors.global_position + Vector3(0, 0.3, 0))


func _on_flicker_end() -> void:
	Sfx.stop_loop("static", 0.2)


func _on_item_scanned(product: String, customer: Node, scan_count: int) -> void:
	if customer == null or _done:
		return
	var c := customer as Customer
	if has("faceless") and c.id == "faceless" and scan_count >= 2:
		_violate("faceless")
	elif has("vampire") and c.def.get("rule", "") == "vampire" and not ProductDB.get_def(product).get("red_drink", false):
		_violate("vampire")
	elif has("counting") and c.def.get("rule", "") == "counting" and scan_count == 1 \
			and not scene.station.last_scan_in_order:
		_violate("counting")


func _on_customer_left(customer: Node) -> void:
	var c := customer as Customer
	if has("bones") and c and c.lost_bone and not _done:
		_violate("bones")


func _warn(rule_id: String) -> void:
	if _warned.has(rule_id):
		return
	_warned[rule_id] = true
	warned.emit(rule_id)
	EventBus.rule_warning.emit(rule_id)
	scene.hud.show_subtitle(tr("WARN_" + rule_id.to_upper()), 3.0)


func _violate(rule_id: String) -> void:
	if _done:
		return
	_done = true
	scene.fx.set_param("danger", 0.0)
	EventBus.rule_violated.emit(rule_id)
	violated.emit(rule_id)
