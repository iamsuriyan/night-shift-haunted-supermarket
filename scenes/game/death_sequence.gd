class_name DeathSequence
extends Node
## Plays the death for a broken rule: stinger, the thing appears in front of you, lunges,
## blood, black. `await play(rule_id)` returns when the screen is black.

const WHO := {
	"monitors": "pale_man", # it was you on the tape
	"freezer": "halloway",
	"faceless": "faceless",
	"vampire": "vampire",
	"bones": "skeleton",
	"stroller": "mother",
	"counting": "counting_man",
	"drowned": "drowned",
}

var scene: NightScene


func play(rule_id: String) -> void:
	var cam := scene.player.camera
	var fx := scene.fx
	Sfx.stop_all_loops()
	Sfx.play("stinger", 2.0)
	# Freeze the world except this sequence.
	for c in scene.customers.customers:
		c.set_physics_process(false)

	var m := Mannequin.new()
	scene.add_child(m)
	m.build(WHO.get(rule_id, "pale_man"))
	var fwd := -cam.global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var start := cam.global_position + fwd * 2.6
	m.global_position = Vector3(start.x, cam.global_position.y - m.height * 0.92, start.z)
	m.rotation.y = atan2(-fwd.x, -fwd.z) # face the camera
	if m.head:
		m.head.rotation.x = deg_to_rad(-8)

	# 1) It is simply there. Lights die.
	for l in scene.store.lights:
		l.visible = false
	fx.set_param("vignette", 1.2)
	await scene.get_tree().create_timer(0.55).timeout
	# 2) Lunge into the camera with shake.
	var end := cam.global_position + fwd * 0.28
	var tw := scene.create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(m, "global_position", Vector3(end.x, cam.global_position.y - m.height * 0.9, end.z), 0.22)
	_shake(cam, 0.5)
	await tw.finished
	Sfx.play("thud", 4.0)
	Input.vibrate_handheld(400)
	# 3) Blood, then black.
	var t := 0.0
	while t < 0.5:
		t += scene.get_process_delta_time()
		fx.set_param("blood", clampf(t / 0.25, 0.0, 1.0))
		await scene.get_tree().process_frame
	fx.set_param("blackout", 1.0)
	scene.hud.show_subtitle(tr("DEATH_" + rule_id.to_upper()), 3.0)
	await scene.get_tree().create_timer(1.8).timeout


func _shake(cam: Camera3D, seconds: float) -> void:
	var tw := scene.create_tween()
	var base := cam.position
	var steps := int(seconds / 0.03)
	for i in steps:
		var k := 1.0 - float(i) / steps
		tw.tween_property(cam, "position", base + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.04 * k, 0.03)
	tw.tween_property(cam, "position", base, 0.03)
