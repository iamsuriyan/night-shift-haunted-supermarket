class_name CheckoutStation
extends Node3D
## The register. While the player stands here: items appear on the belt, are dragged across
## the scanner glass into the bagging area, then the customer pays and the player makes change.

signal sale_finished(total: int, kept: int)

const ITEM_MASK := 1 << 3
const OLD_COINS := {
	# Read from the coin chart taped to the register. Values in cents.
	"COIN_1921_DOLLAR": 400, "COIN_1931_HALF": 150, "COIN_1943_CENT": 25, "COIN_1964_QUARTER": 75,
}

var store: Store
var player: Player
var manager: CustomerManager
var ui: RegisterUI
var active := false
var current: Customer
var items: Array[ItemNode] = []
var placed: Array[ItemNode] = [] ## everything the current customer set down, in order
var last_scan_in_order := true ## was the latest first-scan the earliest unscanned item?
var lines: Array[String] = []
var total := 0
var phase := "idle" ## idle | scanning | paying
var tender := 0 ## cents (for coins: their true value)
var tender_coins := {} ## coin key -> count (old-coin payments)
var change_due := 0

var _drag: ItemNode
var _drag_zone := ""


func _ready() -> void:
	manager.customer_at_counter.connect(_on_customer_at_counter)


# --- Station mode -------------------------------------------------------------

func enter() -> void:
	if active:
		return
	active = true
	player.enter_station(Store.CASHIER_POINT, -90.0)
	ui.open()
	_refresh_ui()


func exit() -> void:
	if not active:
		return
	active = false
	_drag = null
	player.exit_station()
	ui.close()


# --- Customers ------------------------------------------------------------------

func _on_customer_at_counter(c: Customer) -> void:
	if current != null:
		return
	current = c
	c.state = Customer.S.AT_COUNTER
	phase = "scanning"
	placed.clear()
	last_scan_in_order = true
	lines.clear()
	total = 0
	var n := c.basket.size()
	for i in n:
		var it := ItemNode.new()
		it.setup(c.basket[i])
		# Two columns filling from the scanner end, so items stay clear of the register panel.
		# Some customers (the counting man) set things down single file, nearest first.
		var single: bool = c.def.get("single_file", false)
		var row := i if single else i / 2
		var z := minf(Store.BELT_Z.x + 0.2 + row * (0.24 if single else 0.3), Store.BELT_Z.y - 0.12)
		var x := (Store.COUNTER_X.x + 0.3 if i % 2 == 0 else Store.COUNTER_X.y - 0.3) + randf_range(-0.05, 0.05)
		if single:
			x = (Store.COUNTER_X.x + Store.COUNTER_X.y) / 2.0
		it.order = i
		it.position = Vector3(x, Store.COUNTER_TOP, z)
		it.rotation.y = randf_range(-0.4, 0.4)
		add_child(it)
		items.append(it)
		placed.append(it)
	if n == 0:
		EventBus.show_message.emit("MSG_NOTHING_TO_BUY")
	_refresh_ui()


# --- Dragging (called by TouchControls in station mode) ----------------------

func touch_down(screen_pos: Vector2) -> bool:
	if phase != "scanning":
		return false
	var cam := player.camera
	var from := cam.project_ray_origin(screen_pos)
	var to := from + cam.project_ray_normal(screen_pos) * 4.0
	var q := PhysicsRayQueryParameters3D.create(from, to, ITEM_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider is ItemNode:
		return false
	_drag = hit.collider
	if _drag.bagged:
		_drag = null
		return false
	_drag_zone = Store.counter_zone(_drag.global_position)
	return true


func touch_drag(screen_pos: Vector2) -> void:
	if _drag == null:
		return
	var cam := player.camera
	var o := cam.project_ray_origin(screen_pos)
	var n := cam.project_ray_normal(screen_pos)
	var plane := Plane(Vector3.UP, Store.COUNTER_TOP + 0.12)
	var hitp: Variant = plane.intersects_ray(o, n)
	if hitp == null:
		return
	drag_to(hitp)


## Move the held item to a world point on the counter (scans on entering the glass).
func drag_to(world: Vector3) -> void:
	if _drag == null:
		return
	var p := world
	p.x = clampf(p.x, Store.COUNTER_X.x + 0.08, Store.COUNTER_X.y - 0.08)
	p.z = clampf(p.z, Store.BAG_Z.x + 0.05, Store.BELT_Z.y)
	_drag.global_position = Vector3(p.x, Store.COUNTER_TOP + 0.04, p.z)
	var z := Store.counter_zone(_drag.global_position)
	if z == "scanner" and _drag_zone != "scanner":
		_scan(_drag)
	_drag_zone = z


## Tests/debug: hold a specific item as if touched.
func grab(it: ItemNode) -> void:
	_drag = it
	_drag_zone = Store.counter_zone(it.global_position)


func touch_up(_screen_pos: Vector2) -> void:
	if _drag == null:
		return
	var it := _drag
	_drag = null
	it.global_position.y = Store.COUNTER_TOP
	if Store.counter_zone(it.global_position) == "bag":
		_bag(it)


func _scan(it: ItemNode) -> void:
	it.scans += 1
	if it.scans == 1:
		last_scan_in_order = true
		for other in placed:
			if other != it and other.order < it.order and other.scans == 0:
				last_scan_in_order = false
	it.set_scanned_look(true)
	lines.append(it.product)
	total += ProductDB.price(it.product)
	Sfx.play("scan_beep")
	EventBus.item_scanned.emit(it.product, current, it.scans)
	_refresh_ui()


func _bag(it: ItemNode) -> void:
	it.bagged = true
	items.erase(it)
	EventBus.item_bagged.emit(it.product, current, it.scans > 0)
	Sfx.play("bag_rustle")
	var tw := create_tween()
	tw.tween_property(it, "scale", Vector3(0.2, 0.2, 0.2), 0.18)
	tw.tween_callback(it.queue_free)
	_refresh_ui()


# --- Payment ----------------------------------------------------------------------

func press_total() -> void:
	if phase != "scanning" or current == null:
		return
	# Anything still on the belt goes back to the customer unsold.
	for it in items:
		var tw := create_tween()
		tw.tween_property(it, "scale", Vector3.ZERO, 0.2)
		tw.tween_callback(it.queue_free)
	items.clear()
	phase = "paying"
	_make_payment(current.def.get("pay", "cash"))
	Sfx.play("register_open")
	_refresh_ui()


func _make_payment(kind: String) -> void:
	tender_coins.clear()
	match kind:
		"exact":
			tender = total
		"old_coins":
			# Coins until the value covers the total (she always overpays a little).
			tender = 0
			var keys := OLD_COINS.keys()
			while tender < total or tender == 0:
				var k: String = keys.pick_random() if total - tender > 150 else "COIN_1964_QUARTER"
				tender_coins[k] = tender_coins.get(k, 0) + 1
				tender += OLD_COINS[k]
		_:
			var options := [500, 1000, 2000, 5000]
			tender = ceili(total / 100.0) * 100
			for o in options:
				if o >= total and randf() < 0.7:
					tender = o
					break
			if tender < total:
				tender = 5000
	change_due = tender - total


## Player hands over change. Returns true if the customer accepts it.
func give_change(amount: int) -> bool:
	if phase != "paying" or current == null:
		return false
	if amount < change_due:
		EventBus.show_message.emit("MSG_CHANGE_SHORT")
		Sfx.play("error")
		return false
	var over := amount - change_due
	var kept := total - over
	EventBus.sale_completed.emit(current, total, over)
	Sfx.play("register_close")
	var c := current
	current = null
	phase = "idle"
	lines.clear()
	sale_finished.emit(total, kept)
	total = 0
	c.leave()
	_refresh_ui()
	return true


func _refresh_ui() -> void:
	if ui:
		ui.refresh(self)
