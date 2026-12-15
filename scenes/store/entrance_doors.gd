class_name EntranceDoors
extends Node3D
## Automatic sliding glass doors at the front of the store. They open for the player and anyone in the
## "customers" group who comes within SENSE metres, and for whatever `open_for()` is told
## about (the doors that open for nobody at 3 a.m.).

const FIXTURES := "res://assets/models/fixtures/%s.glb"
const SENSE := 2.6
const SLIDE := 1.42 ## how far each leaf travels into its wall pocket

var _leaves: Array[Node3D] = []
var _open := 0.0 ## 0 closed .. 1 open
var _hold := 0.0 ## seconds of forced opening left
var _was_open := false


func _ready() -> void:
	add_child((load(FIXTURES % "entrance_frame") as PackedScene).instantiate())
	for side in [-1, 1]:
		var leaf: Node3D = (load(FIXTURES % ("entrance_leaf_l" if side < 0 else "entrance_leaf_r")) as PackedScene).instantiate()
		leaf.position = Vector3(side * 0.75, 0.01, 0.0)
		add_child(leaf)
		_leaves.append(leaf)
		for mi in leaf.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for s in m3.mesh.get_surface_count():
				var src := m3.get_active_material(s)
				if src and src.resource_name == "glass":
					var g := StandardMaterial3D.new()
					g.albedo_color = Color(0.02, 0.03, 0.035, 0.55)
					g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					g.metallic = 0.4
					g.roughness = 0.04
					g.cull_mode = BaseMaterial3D.CULL_DISABLED
					m3.set_surface_override_material(s, g)


## Open the doors for `seconds`, whether or not anyone is there.
func open_for(seconds: float) -> void:
	_hold = maxf(_hold, seconds)


func _process(delta: float) -> void:
	_hold = maxf(0.0, _hold - delta)
	var want := _hold > 0.0
	if not want:
		for c in get_tree().get_nodes_in_group("customers") + get_tree().get_nodes_in_group("player"):
			if (c as Node3D).global_position.distance_to(global_position) < SENSE:
				want = true
				break
	_open = move_toward(_open, 1.0 if want else 0.0, delta / 0.9)
	var e := _open * _open * (3.0 - 2.0 * _open) # smoothstep: motors ease in and out
	_leaves[0].position.x = -0.75 - e * SLIDE
	_leaves[1].position.x = 0.75 + e * SLIDE
	if want != _was_open:
		_was_open = want
		Sfx.play_at("door_creak", global_position + Vector3(0, 2.4, 0), get_parent(), -16.0, 1.7 if want else 1.5)
