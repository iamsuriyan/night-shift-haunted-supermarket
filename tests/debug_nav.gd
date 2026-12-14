extends Node
## Debug: report navmesh size and a customer's progress.

func _ready() -> void:
	await get_tree().process_frame
	var s := NightScene.new()
	s.night = 0
	s.auto_pause = false
	get_tree().root.add_child(s)
	for i in 5: await get_tree().physics_frame
	var nm := s.store.nav_region.navigation_mesh
	print("nav polys=", nm.get_polygon_count(), " verts=", nm.get_vertices().size())
	var c := s.customers.spawn("regular")
	print("wants=", c.wants)
	for t in 20:
		for i in 30: await get_tree().physics_frame
		print("t=%.1f pos=%s state=%d finished=%s next=%s target=%s basket=%s" % [t * 0.5, c.global_position.snapped(Vector3(0.01,0.01,0.01)), c.state,
			c.agent.is_navigation_finished(), c.agent.get_next_path_position().snapped(Vector3(0.01,0.01,0.01)), c.agent.target_position, c.basket])
	get_tree().quit()
