extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	var C = root.get_node("Controls")
	C.reset()
	change_scene_to_file("res://Main.tscn")
	for i in 30: await physics_frame
	var p = current_scene.player
	C.nade_aiming = true
	for step in 6:
		await physics_frame
		var ov: Array = p._throw_origin_vel()
		var sim = Grenade.simulate(p.get_world_3d().direct_space_state, ov[0], ov[1], [p.get_rid()])
		print("cam pitch=", p.aim_pitch, " throw=", snapped(p.nade_pitch, 0.1), " range=", snapped(Vector2(sim["hit"].x - ov[0].x, sim["hit"].z - ov[0].z).length(), 0.1))
		C.look = Vector2(0, -12)   # drag up
		for k in 2: await physics_frame
	quit()
