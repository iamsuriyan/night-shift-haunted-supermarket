class_name BonePickup
extends Interactable
## A bone the skeleton lost in the aisles. Pick it up, then use it on him to give it back.

var owner_customer: Customer


func _ready() -> void:
	label_key = "OBJ_BONE"
	var mi := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = 0.03
	c.height = 0.32
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.88, 0.85, 0.76)
	c.material = m
	mi.mesh = c
	mi.rotation_degrees = Vector3(0, randf() * 180.0, 90)
	mi.position.y = 0.03
	add_child(mi)
	var col := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.4, 0.12, 0.4)
	col.shape = s
	col.position.y = 0.05
	add_child(col)


func interact(by: Player) -> void:
	if by.carrying != "":
		return
	by.carrying = "bone"
	EventBus.show_message.emit("MSG_BONE_PICKED")
	queue_free()
