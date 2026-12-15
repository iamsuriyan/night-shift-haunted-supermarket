class_name Mannequin
extends Node3D
## A customer's body: a rigged MakeHuman model (tools/blender_humans.py) animated procedurally.
## Looks: pale_man, ghost, vampire, skeleton, faceless, halloway.
## Nothing here moves quite like a person: the walk is stiff, the head turns to follow you
## a beat too smoothly, and the neck is a little longer than it should be.

const MODEL := "res://assets/models/customers/%s.glb"
const ARM_DROP := 52.0 ## degrees from the exported A-pose down to the sides
const ELBOW_REST := 0.766 ## the game_engine rig's rest elbow bend (rad)

var look := "pale_man"
var height := 1.75
var walking := false
var speed := 1.1 ## metres per second while walking (set by Customer): drives the step cycle

## Gait per look. stride: metres per full cycle (two steps). hip/knee/arm/elbow: swing
## amplitudes (rad). bob/sway: body motion. lean: forward lean; hunch: upper-back curl.
## jerky: steps snap between poses (stop-motion). glide: legs barely move. limp: one leg drags.
## stiff_arms: arms hang without swinging.
const GAITS := {
	"default": {"stride": 1.35, "hip": 0.42, "knee": 0.95, "arm": 0.32, "elbow": 0.28, "bob": 0.022,
		"sway": 0.05, "lean": 0.04, "hunch": 0.0, "jerky": 0.0, "glide": 0.0, "limp": 0.0, "stiff_arms": 0.0,
		"hesitate": 0.0, "count": 1.0, "push": 0.0},
	"pale_man": {"arm": 0.12, "stiff_arms": 0.6, "lean": 0.07},
	"ghost": {"glide": 1.0, "bob": 0.0, "sway": 0.02, "arm": 0.0, "stiff_arms": 1.0, "lean": -0.02},
	"vampire": {"stride": 1.7, "hip": 0.38, "knee": 0.7, "arm": 0.0, "stiff_arms": 1.0, "bob": 0.01, "sway": 0.02, "lean": -0.03},
	"skeleton": {"stride": 1.1, "hip": 0.5, "knee": 1.1, "arm": 0.55, "elbow": 0.5, "bob": 0.04, "sway": 0.09, "jerky": 1.0},
	"faceless": {"stride": 0.75, "hip": 0.45, "knee": 1.0, "arm": 0.45, "elbow": 0.3, "bob": 0.02, "sway": 0.06},
	"bride": {"stride": 1.0, "hip": 0.3, "knee": 0.6, "arm": 0.0, "stiff_arms": 1.0, "bob": 0.008, "sway": 0.02,
		"hesitate": 0.9},
	"mother": {"stride": 1.2, "arm": 0.0, "push": 1.0, "lean": 0.1},
	"counting_man": {"stride": 1.2, "arm": 0.25, "elbow": 0.1, "sway": 0.02, "hesitate": 0.5, "count": 4.0},
	"drowned": {"stride": 0.7, "hip": 0.3, "knee": 0.5, "arm": 0.05, "stiff_arms": 0.8, "bob": 0.03, "sway": 0.1,
		"lean": 0.12, "hunch": 0.15, "limp": 0.3},
	"mail_carrier": {"stride": 1.45, "arm": 0.38},
	"halloway": {"stride": 0.8, "hip": 0.26, "knee": 0.7, "arm": 0.1, "elbow": 0.6, "bob": 0.012, "sway": 0.07,
		"lean": 0.16, "hunch": 0.3, "limp": 0.6},
}

var _gait := {}
var _phase := 0.0
var _walk_w := 0.0 ## 0 standing .. 1 walking, eased so starts and stops blend
var _hold := 0.0 ## seconds left in a hesitation (bride, counting man): stands still mid-walk
var _steps := 0
var move_factor := 1.0 ## the Customer scales its speed by this, so pauses don't slide
var pram: Node3D ## the mother's pram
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
	"bride": [Color(0.02, 0.02, 0.02), Color.BLACK, 0.0],
	"mother": [Color(0.75, 0.75, 0.72), Color(0.3, 0.3, 0.28), 0.3],
	"drowned": [Color(0.7, 0.8, 0.82), Color(0.35, 0.5, 0.55), 0.4],
	"counting_man": [Color(0.05, 0.05, 0.05), Color.BLACK, 0.0],
}


func build(look_id: String) -> void:
	look = look_id
	_gait = GAITS.default.duplicate()
	_gait.merge(GAITS.get(look, {}), true)
	var path := MODEL % look
	if not ResourceLoader.exists(path):
		path = MODEL % "pale_man"
	_root = (load(path) as PackedScene).instantiate()
	add_child(_root)
	_sk = _root.find_children("*", "Skeleton3D", true, false)[0]
	for n in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "upperarm_l", "upperarm_r",
			"lowerarm_l", "lowerarm_r", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r",
			"clavicle_l", "clavicle_r"]:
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
	if look == "mother":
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
	_walk_w = move_toward(_walk_w, 1.0 if walking else 0.0, delta * 3.0)
	move_factor = 1.0
	if _hold > 0.0:
		_hold -= delta
		move_factor = 0.0
	elif walking:
		# The step cycle follows distance covered, so feet plant instead of skating.
		var before := int(_phase / PI)
		_phase = fmod(_phase + speed * delta / _gait.stride * TAU, TAU)
		if int(_phase / PI) != before:
			_steps += 1
			# Hesitating gaits stop after every `count` steps: the bride as if the music
			# paused, the counting man to finish counting.
			if _gait.hesitate > 0.0 and _steps % int(_gait.count) == 0:
				_hold = _gait.hesitate * randf_range(0.8, 1.3)
	if pram:
		# Pushed ahead while walking; parked at her side while she waits.
		var front := Vector3(0, 0, 1.1)
		var side := Vector3(-0.75, 0, 0.35)
		pram.position = pram.position.lerp(front if walking else side, minf(1.0, delta * 2.0))
		pram.rotation.y = lerp_angle(pram.rotation.y, 0.0 if walking else 0.35, minf(1.0, delta * 2.0))
	if _sk:
		_pose(_t)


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
	var g := _gait
	var w := _walk_w
	var ph := _phase
	if g.jerky > 0.0:
		# Stop-motion: hold each of 8 poses per cycle, then snap to the next.
		ph = floor(ph / TAU * 8.0) / 8.0 * TAU
	var legs: float = w * (1.0 - g.glide)
	var sl := sin(ph)            # left leg: +1 = fully forward
	var sr := sin(ph + PI)
	# --- Body: bob twice per cycle, sway over the planted foot, twist with the hips.
	var bob: float = -g.bob * w * cos(2.0 * ph)
	var float_y := 0.1 + sin(t * 1.3) * 0.04 if look == "ghost" else 0.0
	_root.position.y = bob + float_y - (0.03 * g.hunch)
	_rot("pelvis", Vector3.BACK, g.sway * legs * sl)
	_rot("pelvis", Vector3.UP, 0.09 * legs * sl)
	# Breathing that's slightly too slow, and an idle weight shift like something
	# remembering how to stand.
	var idle := 1.0 - w
	_rot("spine_01", Vector3.BACK, idle * sin(t * 0.45) * 0.03)
	_rot("spine_01", Vector3.RIGHT, g.lean * (0.5 + 0.5 * w) + sin(t * 0.9) * 0.015)
	_rot("spine_02", Vector3.RIGHT, g.hunch * 0.5)
	_rot("spine_03", Vector3.RIGHT, g.hunch * 0.6)
	_rot("spine_03", Vector3.UP, -0.12 * legs * sl) # shoulders counter the hips
	# --- Legs. Rotating about +X swings a hanging limb backward, so forward is negative.
	var limp_r: float = 1.0 - g.limp * 0.5
	for side in [["l", sl, 1.0], ["r", sr, limp_r]]:
		var s: float = side[1]
		var amp: float = side[2]
		var thigh: float = -g.hip * amp * s * legs
		# Knee folds while the leg swings through (s rising), nearly straight at heel strike.
		var swing_phase := sin(ph + (0.0 if side[0] == "l" else PI) + PI * 0.55)
		var knee: float = (0.06 + g.knee * amp * maxf(0.0, swing_phase) * 0.55) * legs + g.hunch * 0.25
		_rot("thigh_" + side[0], Vector3.RIGHT, thigh - g.hunch * 0.15)
		_rot("calf_" + side[0], Vector3.RIGHT, knee)
		# Foot stays level-ish: undo thigh and knee, plus a toe-off flick.
		_rot("foot_" + side[0], Vector3.RIGHT, -(thigh + knee) * 0.75 + 0.25 * legs * maxf(0.0, -s))
	# --- Arms: down from the A-pose, swinging opposite the legs, elbows bending forward.
	for side in [["l", sl, -1.0], ["r", sr, 1.0]]:
		var s: float = side[1]
		var mirror: float = side[2]
		_rot("upperarm_" + side[0], Vector3.BACK, mirror * deg_to_rad(ARM_DROP))
		var arm: float = g.arm * w * s * (1.0 - g.stiff_arms * 0.7)
		# Pushing (the pram): both arms reach forward to the handle.
		arm -= g.push * w * 0.75
		_rot("upperarm_" + side[0], Vector3.RIGHT, arm + 0.04)
		# The rig's rest pose already bends the elbow ~44 deg: straighten to a natural hang
		# (+X swings the forearm back), keeping a slight bend that deepens on the back-swing.
		var bend: float = 0.12 + g.elbow * w * (0.3 + 0.7 * maxf(0.0, s))
		_rot("lowerarm_" + side[0], Vector3.RIGHT, ELBOW_REST - bend)
	# --- Neck and head: longer than they should be, cocked, turning to follow you, and
	# held level while the body bobs (the way a bird's head stays still).
	var h: int = _b.get("head", -1)
	if h >= 0:
		_sk.set_bone_pose_position(h, _sk.get_bone_rest(h).origin * _neck_stretch)
		for bone in _stretch:
			var bi: int = _b.get(bone, -1)
			if bi >= 0:
				_sk.set_bone_pose_position(bi, _sk.get_bone_rest(bi).origin * _stretch[bone])
		_rot("neck_01", Vector3.UP, _head_yaw * 0.4 + head.rotation.y + 0.12 * legs * sl)
		_rot("head", Vector3.UP, _head_yaw * 0.6)
		_rot("head", Vector3.BACK, _tilt + _twitch + sin(t * 0.37) * 0.03 + head.rotation.z - g.sway * legs * sl)
		_rot("head", Vector3.RIGHT, 0.08 - head.rotation.x - g.hunch * 0.5 - g.lean * 0.6)
