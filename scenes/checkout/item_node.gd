class_name ItemNode
extends StaticBody3D
## A product lying on the checkout counter. Dragged by CheckoutStation.
## Scans once each time it ENTERS the scanner zone (edge-triggered), so dragging it back
## across the glass scans it again: that is the faceless customer's trap.

var product := ""
var scans := 0
var order := 0 ## position in which the customer set it down
var bagged := false
var zone := "belt"
var half_height := 0.05
var _mi: MeshInstance3D
var _glow: StandardMaterial3D


func setup(p: String) -> void:
	product = p
	half_height = ProductDB.size_of(p).y * 0.5


func _ready() -> void:
	collision_layer = 1 << 3 # layer 4: checkout items
	collision_mask = 0
	_mi = MeshInstance3D.new()
	_mi.mesh = ProductDB.mesh_for(product)
	add_child(_mi)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	# Generous touch target: small cans are hard to hit with a thumb.
	bs.size = ProductDB.size_of(product) + Vector3(0.1, 0.08, 0.1)
	col.shape = bs
	col.position.y = half_height
	add_child(col)


func set_scanned_look(on: bool) -> void:
	# A faint green rim once scanned.
	if on and _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.albedo_color = Color(0.4, 1.0, 0.5, 0.18)
		_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.grow = true
		_glow.grow_amount = 0.008
		_mi.material_overlay = _glow
