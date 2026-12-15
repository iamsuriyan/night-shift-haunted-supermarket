class_name Mannequin
extends Node3D
## A customer's body: a rigged MakeHuman model (tools/blender_humans.py) animated procedurally.
## Looks: pale_man, ghost, vampire, skeleton, faceless, halloway.
## Nothing here moves quite like a person: the walk is stiff, the head turns to follow you
## a beat too smoothly, and the neck is a little longer than it should be.

const MODEL := "res://assets/models/customers/%s.glb"
const ARM_DROP := 52.0 ## degrees from the exported A-pose down to the sides

var look := "pale_man"
var height := 1.75
var walking := false
var head: Node3D ## proxy node: rotation.x / .y / .z add to the head bone (kept for old callers)

var _sk: Skeleton3D
var _b := {}
var _t := randf() * 10.0
var _head_yaw := 0.0
var _neck_stretch := 1.0
var _tilt := 0.0
var _mats: Array[StandardMaterial3D] = []
var _root: Node3D
var _stretch := {} ## bone -> length factor (forearms, fingers: a little too long)
var _twitch := 0.0 ## current jerk angle
var _twitch_t := randf_range(3.0, 7.0)

## Eye treatment per look: [albedo, emission, emission energy].
const EYES := {
	"pale_man": [Color(0.01, 0.01, 0.01), Color.BLACK, 0.0],
	"skeleton": [Color(0.0, 0.0, 0.0), Color.BLACK, 0.0],
	"ghost": [Color(0.85, 0.88, 0.9), Color(0.7, 0.8, 0.9), 0.8],
	"vampire": [Color(0.25, 0.0, 0.0), Color(0.9, 0.05, 0.02), 1.4],
	"halloway": [Color(0.8, 0.88, 0.95), Color(0.5, 0.65, 0.8), 0.5],
}


func build(look_id: String) -> void:
	look = look_id
	var path := MODEL % look
	if not ResourceLoader.exists(path):
		path = MODEL % "pale_man"
	_root = (load(path) as PackedScene).instantiate()
	add_child(_root)
	_sk = _root.find_children("*", "Skeleton3D", true, false)[0]
	for n in ["pelvis", "spine_01", "spine_03", "neck_01", "head", "upperarm_l", "upperarm_r",
			"lowerarm_l", "lowerarm_r", "thigh_l", "thigh_r", "calf_l", "calf_r"]:
		_b[n] = _sk.find_bone(n)
	head = Node3D.new()
	add_child(head)
	match look:
		"pale_man":
			_neck_stretch = 1.35
			_stretch = {"hand_l": 1.2, "hand_r": 1.2, "lowerarm_l": 1.08, "lowerarm_r": 1.08}
		"vampire":
			_neck_stretch = 1.5
			_stretch = {"hand_l": 1.25, "hand_r": 1.25}
		"skeleton":
			_neck_stretch = 1.25
			_stretch = {"hand_l": 1.15, "hand_r": 1.15}
		"halloway":
			_neck_stretch = 1.15
	# hand_* origins sit at the end of the forearm: stretching them lengthens the forearm.
	for bone in ["hand_l", "hand_r"]:
		_b[bone] = _sk.find_bone(bone)
	_tilt = randf_range(0.1, 0.22) * (1.0 if randf() < 0.5 else -1.0)
	if look == "faceless":
		_tilt *= 0.4
	_pose(0.0)
	height = _sk.get_bone_global_pose(_b.head).origin.y + 0.14
	# Every surface gets its own material copy so ghosts can fade.
	for mi in _root.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in m3.mesh.get_surface_count():
			var src := m3.get_active_material(s)
			if src is StandardMaterial3D:
				var m := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				m.roughness = maxf(m.roughness, 0.6)
				# Cut-out instead of blended alpha: no sorting artefacts, cheaper on mobile.
				if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					m.alpha_scissor_threshold = 0.45
					m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m3.set_surface_override_material(s, m)
				_mats.append(m)
	_dress_eyes()
	if look == "ghost":
		set_alpha(0.55)
		for m in _mats:
			m.emission_enabled = true
			m.emission = Color(0.12, 0.16, 0.22)


## Black, milky or glowing eyes, depending on what the customer is.
func _dress_eyes() -> void:
	if not EYES.has(look):
		return
	var e: Array = EYES[look]
	for mi in _root.find_children("*low-poly*", "MeshInstance3D", true, false):
		var m := StandardMaterial3D.new()
		m.albedo_color = e[0]
		m.roughness = 0.08 # wet
		m.metallic_specular = 0.9
		if e[2] > 0.0:
			m.emission_enabled = true
			m.emission = e[1]
			m.emission_energy_multiplier = e[2]
		(mi as MeshInstance3D).material_override = m


## Turn the head toward a world point (eerie tracking), limited to +-75 degrees.
func look_at_point(p: Vector3, weight := 1.0) -> void:
	var local := to_local(p)
	var yaw := clampf(atan2(local.x, local.z), deg_to_rad(-75), deg_to_rad(75))
	_head_yaw = lerp_angle(_head_yaw, yaw * weight, 0.12)


func set_alpha(a: float) -> void:
	for m in _mats:
		if a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		m.albedo_color.a = a


func _process(delta: float) -> void:
	_t += delta
	# Every few seconds the head jerks sideways and settles, like a bad frame of film.
	_twitch_t -= delta
	if _twitch_t <= 0.0:
		_twitch_t = randf_range(3.0, 9.0)
		_twitch = randf_range(0.18, 0.35) * (1.0 if randf() < 0.5 else -1.0)
	_twitch = move_toward(_twitch, 0.0, delta * 1.2)
	if _sk:
		_pose(_t)
	if look == "ghost" and _root:
		_root.position.y = 0.1 + sin(_t * 1.3) * 0.04


## Rotate a bone about a skeleton-space axis, on top of whatever its parent is doing.
func _rot(bone: String, axis: Vector3, angle: float) -> void:
	var i: int = _b.get(bone, -1)
	if i < 0:
		return
	var parent := _sk.get_bone_parent(i)
	var pg := _sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
	var cur := pg * Basis(_sk.get_bone_pose_rotation(i))
	var want := Basis(axis.normalized(), angle) * cur
	_sk.set_bone_pose_rotation(i, (pg.inverse() * want).get_rotation_quaternion())


func _pose(t: float) -> void:
	_sk.reset_bone_poses()
	var swing := sin(t * 5.2) * 0.45 if walking else 0.0
	# Breathing that's slightly too slow; an idle sway like something remembering how to stand.
	_rot("spine_01", Vector3.RIGHT, sin(t * 0.9) * 0.02 + (0.05 if walking else 0.0))
	_rot("spine_01", Vector3.BACK, sin(t * 0.6) * 0.015)
	# Arms down from the A-pose, swinging stiffly opposite the legs.
	_rot("upperarm_l", Vector3.BACK, -deg_to_rad(ARM_DROP))
	_rot("upperarm_r", Vector3.BACK, deg_to_rad(ARM_DROP))
	_rot("upperarm_l", Vector3.RIGHT, -swing * 0.5 + 0.05)
	_rot("upperarm_r", Vector3.RIGHT, swing * 0.5 + 0.05)
	_rot("lowerarm_l", Vector3.RIGHT, -0.12)
	_rot("lowerarm_r", Vector3.RIGHT, -0.12)
	_rot("thigh_l", Vector3.RIGHT, swing)
	_rot("thigh_r", Vector3.RIGHT, -swing)
	_rot("calf_l", Vector3.RIGHT, -maxf(0.0, -swing) * 0.9)
	_rot("calf_r", Vector3.RIGHT, -maxf(0.0, swing) * 0.9)
	# The neck: longer than it should be, the head cocked, turning to follow you.
	var h: int = _b.get("head", -1)
	if h >= 0:
		_sk.set_bone_pose_position(h, _sk.get_bone_rest(h).origin * _neck_stretch)
		for bone in _stretch:
			var bi: int = _b.get(bone, -1)
			if bi >= 0:
				_sk.set_bone_pose_position(bi, _sk.get_bone_rest(bi).origin * _stretch[bone])
		_rot("neck_01", Vector3.UP, _head_yaw * 0.4 + head.rotation.y)
		_rot("head", Vector3.UP, _head_yaw * 0.6)
		_rot("head", Vector3.BACK, _tilt + _twitch + sin(t * 0.37) * 0.03 + head.rotation.z)
		_rot("head", Vector3.RIGHT, 0.08 - head.rotation.x)
