class_name Customer
extends AnimatableBody3D
## A customer: walks in, takes items off real shelf stock, queues, checks out, leaves.
## Movement uses the store's baked navigation mesh. Special behaviour comes from its def.

signal at_counter(c: Customer)
signal departed(c: Customer)

enum S { ENTER, BROWSE, TO_QUEUE, QUEUED, AT_COUNTER, PAYING, LEAVING, GONE }

var id := ""
var def: Dictionary = {}
var state := S.ENTER
var body: Mannequin
var agent: NavigationAgent3D
var manager: CustomerManager
var stock: StoreStock

var wants: Array[String] = []
var basket: Array[String] = []
var missing := 0
var queue_index := -1
var patience := 120.0
var waited := 0.0 ## seconds spent queued or at the counter
var lost_bone := false ## skeleton: a bone is lying somewhere in the aisles
var bone_returned := false

var _route: Array = [] ## remaining waypoints for the current leg
var _arrive_cb: Callable
var _wait := 0.0
var _browse_queue: Array = []
var _speed := 1.1
var _bone_dropped_at := -1


func setup(customer_id: String, d: Dictionary, mgr: CustomerManager) -> void:
	id = customer_id
	def = d
	manager = mgr
	stock = mgr.store.stock
	_speed = float(d.get("speed", 1.1))
	patience = float(d.get("patience", 120))


func _ready() -> void:
	add_to_group("customers")
	sync_to_physics = false
	body = Mannequin.new()
	add_child(body)
	body.build(def.get("look", "pale_man"))
	body.speed = _speed
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = body.height
	col.shape = cap
	col.position.y = body.height / 2
	add_child(col)
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.45
	agent.target_desired_distance = 0.45
	agent.path_height_offset = 0.0
	agent.radius = 0.3
	add_child(agent)
	_pick_wants()
	# Walk in through the doors, then shop.
	_go(Store.ENTRANCE_IN, _start_browsing)


func _pick_wants() -> void:
	var pool: Array = def.get("pool", []).duplicate()
	pool.shuffle()
	var r: Array = def.get("items", [1, 2])
	var n := randi_range(int(r[0]), int(r[1]))
	for i in mini(n, pool.size()):
		wants.append(pool[i])
	# Some customers bring something they shouldn't be sold (e.g. the vampire's liver).
	for t in def.get("trap", []):
		if randf() < 0.6:
			wants.append(t)
	if int(def.get("drops_bones", 0)) > 0 and wants.size() > 0:
		_bone_dropped_at = randi_range(0, wants.size() - 1)


func _start_browsing() -> void:
	state = S.BROWSE
	_browse_queue = wants.duplicate()
	_next_item()


func _next_item() -> void:
	if _browse_queue.is_empty():
		state = S.TO_QUEUE
		manager.join_queue(self)
		return
	var product: String = _browse_queue.pop_front()
	var secs := stock.find_sections(product)
	if secs.is_empty():
		missing += 1
		_wait = 0.6
		_go(global_position, _next_item)
		return
	var s: Dictionary = secs.pick_random()
	_go(s.front, func():
		_face(Vector3(s.x_face, 0, (s.z0 + s.z1) / 2))
		_wait = randf_range(1.2, 2.6)
		_after_wait(func():
			if stock.take(s.index):
				basket.append(product)
			else:
				missing += 1
			if basket.size() - 1 == _bone_dropped_at and not lost_bone:
				_drop_bone()
			_next_item()))


func _drop_bone() -> void:
	lost_bone = true
	manager.spawn_bone(self, global_position + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)))


## Debug/tests: skip shopping and walk straight to the counter with this basket.
func debug_checkout(items: Array) -> void:
	wants.assign(items)
	basket.assign(items)
	_browse_queue.clear()
	_bone_dropped_at = -1
	global_position = Store.QUEUE[0] + Vector3(0.8, 0, 0.8)
	state = S.TO_QUEUE
	manager.join_queue(self)


## Called by the manager when the queue moves.
func set_queue_slot(i: int) -> void:
	queue_index = i
	_go(Store.QUEUE[i], func():
		_face(global_position + Vector3(-1, 0, 0))
		if queue_index == 0 and state != S.AT_COUNTER and state != S.PAYING:
			state = S.AT_COUNTER
			at_counter.emit(self))
	if i > 0:
		state = S.QUEUED


func leave() -> void:
	state = S.LEAVING
	manager.leave_queue(self)
	_go(Store.ENTRANCE_IN, func(): _go(Store.ENTRANCE_OUT, func():
		state = S.GONE
		departed.emit(self)
		queue_free()))


## Player interaction: returning a bone, etc.
func interact(by: Player) -> void:
	if lost_bone and by.carrying == "bone":
		by.carrying = ""
		lost_bone = false
		bone_returned = true
		EventBus.show_message.emit("MSG_BONE_RETURNED")
		return
	EventBus.show_message.emit(def.get("line", "CUST_REGULAR"))
	body.talk(4.0)


var label_key: String:
	get: return "CUST_NAME_" + id.to_upper()


# --- Movement ---------------------------------------------------------------

func _go(target: Vector3, cb: Callable) -> void:
	agent.target_position = target
	_arrive_cb = cb
	_route = [target]


func _after_wait(cb: Callable) -> void:
	_arrive_cb = cb
	_route = []


func _face(p: Vector3) -> void:
	var d := p - global_position
	if d.length() > 0.01:
		rotation.y = atan2(d.x, d.z)


func _physics_process(delta: float) -> void:
	if state == S.GONE:
		return
	if state in [S.QUEUED, S.AT_COUNTER, S.PAYING]:
		body.look_at_point(manager.player_head_position(), 1.0 if state != S.QUEUED else 0.5)
		patience -= delta
		waited += delta
	if _wait > 0.0:
		_wait -= delta
		body.walking = false
		if _wait <= 0.0 and _route.is_empty() and _arrive_cb.is_valid():
			var cb := _arrive_cb
			_arrive_cb = Callable()
			cb.call()
		return
	if _route.is_empty():
		body.walking = false
		return
	# Arrival is judged on the floor plane: navmesh heights are voxel-rounded (~0.1-0.2 m).
	var tgt := agent.target_position
	var flat := Vector2(tgt.x - global_position.x, tgt.z - global_position.z).length()
	if agent.is_navigation_finished() or flat < 0.2:
		_route.clear()
		body.walking = false
		if _arrive_cb.is_valid():
			var cb := _arrive_cb
			_arrive_cb = Callable()
			cb.call()
		return
	var next := agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0
	if dir.length() > 0.01:
		dir = dir.normalized()
		global_position += dir * _speed * body.move_factor * delta
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 0.2)
		body.walking = true
