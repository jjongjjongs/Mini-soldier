extends SceneTree
## crouch / stand: in the open the player stands up again; under a low ceiling (a slab put 1.3 m over the floor) it stays crouched
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "cell"; C.team_size = 1
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 120: await physics_frame
	var pl = current_scene.player
	pl.invuln_t = 99.0
	C.request_crouch(); for i in 10: await physics_frame
	var a: bool = pl.crouched
	C.request_crouch(); for i in 10: await physics_frame
	print("OPEN: crouched %s -> stood up %s" % [a, not pl.crouched])
	C.request_crouch(); for i in 10: await physics_frame
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(3, 0.2, 3); cs.shape = bs; sb.add_child(cs)
	current_scene.add_child(sb); sb.global_position = pl.global_position + Vector3(0, 1.4, 0)
	for i in 5: await physics_frame
	C.request_crouch(); for i in 10: await physics_frame
	print("LOW CEILING: stays crouched %s" % pl.crouched)
	C.request_jump(); for i in 10: await physics_frame
	print("LOW CEILING + jump: stays crouched %s" % pl.crouched)
	sb.queue_free(); for i in 5: await physics_frame
	C.request_crouch(); for i in 10: await physics_frame
	print("CEILING GONE: stood up %s" % (not pl.crouched))
	quit()
