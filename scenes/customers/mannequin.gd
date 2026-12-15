class_name Mannequin
extends Node3D
## A customer's body: a rigged MakeHuman model (tools/blender_humans.py) driven by motion-capture
## style clips from Quaternius' Universal Animation Library (CC0), retargeted on import through
## Godot's humanoid profile (assets/animations/*_bone_map.tres).
## On top of the clips, a skeleton modifier adds what makes them wrong: the head follows you a
## beat too smoothly, sits cocked on a neck that's too long, twitches; forearms are too long.

const MODEL := "res://assets/models/customers/%s.glb"
const UAL := "res://assets/third_party/quaternius_ual/UAL1_Standard.glb"
const CLIP_SPEED := 0.97 ## metres per second the Walk clips travel at normal playback
const CLIP_HEIGHT := 1.8 ## height of the figure the clips were made for

## Per look: walk/idle clips and the oddities layered on top.
## hesitate: stands still for that many seconds every `loops` walk cycles (2 steps each).
## jerky: stop-motion playback. glide: no walk clip, it drifts. hunch/lean: extra curl and
## forward lean (rad). neck/hands: bone length factors. push: arms held out to a handle.
const STYLES := {
	"default": {"walk": "Walk", "idle": "Idle", "talk": "Idle_Talking", "hesitate": 0.0, "loops": 2,
		"jerky": false, "glide": false, "hunch": 0.0, "lean": 0.0, "neck": 1.0, "hands": 1.0, "push": false},
	"pale_man": {"neck": 1.35, "hands": 1.2, "talk": "Idle"},
	"ghost": {"glide": true, "talk": "Idle"},
	"vampire": {"walk": "Walk_Formal", "neck": 1.5, "hands": 1.25, "talk": "Idle"},
	"skeleton": {"jerky": true, "neck": 1.25, "hands": 1.15},
	"faceless": {"talk": "Idle"},
	"halloway": {"walk": "Walk_Formal", "hunch": 0.35, "lean": 0.12, "neck": 1.15},
	"bride": {"walk": "Walk_Formal", "hesitate": 0.9, "loops": 1, "talk": "Idle"},
	"mother": {"push": true, "lean": 0.08},
	"counting_man": {"walk": "Walk_Formal", "hesitate": 0.5, "loops": 2},
	"drowned": {"hunch": 0.2, "lean": 0.1, "talk": "Idle"},
	"mail_carrier": {},
}

## Eye treatment per look: [albedo, emission, emission energy].
const EYES := {
	"pale_man": [Color(0.01, 0.01, 0.01), Color.BLACK, 0.0],
	"skeleton": [Color(0.0, 0.0, 0.0), Color.BLACK, 0.0],
	"ghost": [Color(0.85, 0.88, 0.9), Color(0.7, 0.8, 0.9), 0.8],
	"vampire": [Color(0.25, 0.0, 0.0), Color(0.9, 0.05, 0.02), 1.4],
	"halloway": [Color(0.8, 0.88, 0.95), Color(0.5, 0.65, 0.8), 0.5],
	"bride": [Color(0.02, 0.02, 0.02), Color.BLACK, 0.0],
	"mother": [Color(0.75, 0.75, 0.72), Color(0.3, 0.3, 0.28), 0.3],
	"drowned": [Color(0.7, 0.8, 0.82), Color(0.35, 0.5, 0.55), 0.4],
	"counting_man": [Color(0.05, 0.05, 0.05), Color.BLACK, 0.0],
}

static var _library: AnimationLibrary

var look := "pale_man"
var height := 1.75
var walking := false
var speed := 1.1 ## metres per second while walking (set by Customer)
var move_factor := 1.0 ## the Customer scales its speed by this, so pauses don't slide
var pram: Node3D ## the mother's pram
var head: Node3D ## proxy: rotation.x / .y / .z add to the head (used by the death sequence)

var _style := {}
var _root: Node3D
var _sk: Skeleton3D
var _anim: AnimationPlayer
var _creep: CreepModifier
var _mats: Array[StandardMaterial3D] = []
var _t := randf() * 10.0
var _hold := 0.0
var _talk := 0.0
var _jerk_acc := 0.0
var _last_pos := 0.0
var _loops := 0
var _clip := ""


## The skeleton modifier that runs after the animation each frame.
class CreepModifier extends SkeletonModifier3D:
	var body: Mannequin
	var head_yaw := 0.0
	var tilt := 0.0
	var twitch := 0.0
	var _twitch_t := randf_range(3.0, 7.0)

	func _process_modification() -> void:
		var sk := get_skeleton()
		var st: Dictionary = body._style
		var dt := get_process_delta_time()
		_twitch_t -= dt
		if _twitch_t <= 0.0:
			_twitch_t = randf_range(3.0, 9.0)
			twitch = randf_range(0.18, 0.35) * (1.0 if randf() < 0.5 else -1.0)
		twitch = move_toward(twitch, 0.0, dt * 1.2)
		# Too-long neck and forearms.
		_scale_bone(sk, "Head", st.neck)
		_scale_bone(sk, "LeftHand", st.hands)
		_scale_bone(sk, "RightHand", st.hands)
		# Curl and lean.
		_rot(sk, "Spine", Vector3.RIGHT, st.lean)
		_rot(sk, "Chest", Vector3.RIGHT, st.hunch * 0.5)
		_rot(sk, "UpperChest", Vector3.RIGHT, st.hunch * 0.6)
		if st.push:
			# Both hands out to the pram handle.
			for s in ["Left", "Right"]:
				_rot(sk, s + "UpperArm", Vector3.RIGHT, -0.75)
				_rot(sk, s + "LowerArm", Vector3.RIGHT, -0.5)
		# The head: follows you, cocked, with the odd twitch.
		var h: Vector3 = body.head.rotation
		_rot(sk, "Neck", Vector3.UP, head_yaw * 0.4 + h.y)
		_rot(sk, "Head", Vector3.UP, head_yaw * 0.6)
		_rot(sk, "Head", Vector3.BACK, tilt + twitch + h.z)
		_rot(sk, "Head", Vector3.RIGHT, -h.x - st.hunch * 0.5 - st.lean * 0.6)

	func _scale_bone(sk: Skeleton3D, bone: String, f: float) -> void:
		if f == 1.0:
			return
		var i := sk.find_bone(bone)
		if i >= 0:
			sk.set_bone_pose_position(i, sk.get_bone_rest(i).origin * f)

	## Rotate a bone about a skeleton-space axis, on top of its animated pose.
	func _rot(sk: Skeleton3D, bone: String, axis: Vector3, angle: float) -> void:
		if absf(angle) < 0.0001:
			return
		var i := sk.find_bone(bone)
		if i < 0:
			return
		var parent := sk.get_bone_parent(i)
		var pg := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
		var cur := pg * Basis(sk.get_bone_pose_rotation(i))
		var want := Basis(axis, angle) * cur
		sk.set_bone_pose_rotation(i, (pg.inverse() * want).get_rotation_quaternion())


func build(look_id: String) -> void:
	look = look_id
	_style = STYLES.default.duplicate()
	_style.merge(STYLES.get(look, {}), true)
	var path := MODEL % look
	if not ResourceLoader.exists(path):
		path = MODEL % "pale_man"
	_root = (load(path) as PackedScene).instantiate()
	add_child(_root)
	_sk = _root.find_children("*", "Skeleton3D", true, false)[0]
	head = Node3D.new()
	add_child(head)
	# Clips, shared by every customer.
	if _library == null:
		var ual: Node = (load(UAL) as PackedScene).instantiate()
		_library = (ual.get_node("AnimationPlayer") as AnimationPlayer).get_animation_library("")
		ual.free()
	_anim = AnimationPlayer.new()
	_root.add_child(_anim) # root_node ".." = the model, where %GeneralSkeleton lives
	_anim.add_animation_library("", _library)
	if _style.jerky:
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_creep = CreepModifier.new()
	_creep.body = self
	_creep.tilt = randf_range(0.1, 0.22) * (1.0 if randf() < 0.5 else -1.0) * (0.4 if look == "faceless" else 1.0)
	_sk.add_child(_creep)
	_play(_style.idle, 0.0)
	_anim.seek(randf() * 2.0, true)
	height = _sk.get_bone_global_rest(_sk.find_bone("Head")).origin.y + 0.14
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
	if _style.push:
		pram = (load("res://assets/models/fixtures/pram.glb") as PackedScene).instantiate()
		pram.position = Vector3(0, 0, 1.1)
		add_child(pram)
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
	_creep.head_yaw = lerp_angle(_creep.head_yaw, yaw * weight, 0.12)


## Gesture while speaking for a few seconds (if this look talks with its hands).
func talk(seconds: float) -> void:
	_talk = seconds


func set_alpha(a: float) -> void:
	for m in _mats:
		if a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		m.albedo_color.a = a


func _play(clip: String, blend := 0.3) -> void:
	if clip == _clip or not _library.has_animation(clip):
		return
	_clip = clip
	_anim.play(clip, blend)


func _process(delta: float) -> void:
	_t += delta
	_talk = maxf(0.0, _talk - delta)
	move_factor = 1.0
	var moving: bool = walking and not _style.glide
	if _hold > 0.0:
		_hold -= delta
		move_factor = 0.0
		moving = false
	if moving:
		_play(_style.walk, 0.25)
		# Match the clip to the ground actually covered: smaller bodies step faster.
		_anim.speed_scale = speed / (CLIP_SPEED * height / CLIP_HEIGHT)
		if _style.hesitate > 0.0 and _clip == _style.walk:
			# Hesitating gaits stop dead every few cycles: the bride as if the music paused,
			# the counting man to finish counting.
			var pos := _anim.current_animation_position
			if pos < _last_pos:
				_loops += 1
				if _loops % int(_style.loops) == 0:
					_hold = _style.hesitate * randf_range(0.8, 1.3)
			_last_pos = pos
	else:
		_play(_style.talk if _talk > 0.0 else _style.idle, 0.35)
		_anim.speed_scale = 0.8 if look == "ghost" else 1.0
	if _style.jerky:
		# Stop-motion: the pose only updates eight times a second.
		_jerk_acc += delta
		if _jerk_acc >= 0.125:
			_anim.advance(_jerk_acc * _anim.speed_scale)
			_jerk_acc = 0.0
	if look == "ghost" and _root:
		_root.position.y = 0.1 + sin(_t * 1.3) * 0.04
	if pram:
		# Pushed ahead while walking; parked at her side while she waits.
		var front := Vector3(0, 0, 1.1)
		var side := Vector3(-0.75, 0, 0.35)
		pram.position = pram.position.lerp(front if walking else side, minf(1.0, delta * 2.0))
		pram.rotation.y = lerp_angle(pram.rotation.y, 0.0 if walking else 0.35, minf(1.0, delta * 2.0))
