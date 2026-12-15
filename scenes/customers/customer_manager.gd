class_name CustomerManager
extends Node3D
## Spawns customers from night events, runs the checkout queue, and spawns dropped bones.

signal customer_at_counter(c: Customer)
signal customer_departed(c: Customer)

var store: Store
var player: Player
var defs: Dictionary = {}
var customers: Array[Customer] = []
var queue: Array[Customer] = []


func _ready() -> void:
	defs = JSON.parse_string(FileAccess.get_file_as_string("res://data/customers.json"))


func spawn(customer_id: String) -> Customer:
	if not defs.has(customer_id):
		push_error("Unknown customer: " + customer_id)
		return null
	var c := Customer.new()
	c.setup(customer_id, defs[customer_id], self)
	c.position = Store.ENTRANCE_OUT + Vector3(randf_range(-0.6, 0.6), 0, 0)
	add_child(c)
	customers.append(c)
	c.at_counter.connect(func(x): customer_at_counter.emit(x))
	c.departed.connect(_on_departed)
	EventBus.customer_entered.emit(c)
	return c


func join_queue(c: Customer) -> void:
	if c in queue:
		return
	queue.append(c)
	c.set_queue_slot(mini(queue.size() - 1, Store.QUEUE.size() - 1))


func leave_queue(c: Customer) -> void:
	var i := queue.find(c)
	if i == -1:
		return
	queue.remove_at(i)
	for j in queue.size():
		queue[j].set_queue_slot(mini(j, Store.QUEUE.size() - 1))


func front() -> Customer:
	return queue[0] if not queue.is_empty() else null


func active_count() -> int:
	return customers.size()


func player_head_position() -> Vector3:
	return player.camera.global_position if player else Vector3.ZERO


func spawn_bone(owner_c: Customer, at: Vector3) -> void:
	var bone := BonePickup.new()
	bone.owner_customer = owner_c
	bone.position = Vector3(at.x, 0.02, at.z)
	add_child(bone)


## Dawn: whoever is still in the store is simply not there any more.
func vanish_all() -> void:
	for c in customers.duplicate():
		leave_queue(c)
		customers.erase(c)
		c.queue_free()
	for b in find_children("*", "BonePickup", false, false):
		b.queue_free()


func _on_departed(c: Customer) -> void:
	customers.erase(c)
	customer_departed.emit(c)
	EventBus.customer_left.emit(c)
