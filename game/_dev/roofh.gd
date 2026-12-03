extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.reset()
	change_scene_to_file("res://Main.tscn")
	for i in 40: await process_frame
	var sp := root.get_world_3d().direct_space_state
	var rows := []
	for cz in range(0, 28):
		var line := ""
		for cx in range(0, 32):
			var p := Vector3(cx * 2 + 1 - 32, 30, cz * 2 + 1 - 28)
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -40, 0)))
			var y: float = h["position"].y if h else -9.0
			line += "%2d " % int(round(y * 2.0))   # half-metres
		rows.append(line)
	for r in rows: print("R ", r)
	var names := []
	var s := Soldier.new(); root.add_child(s); s.setup(Color.RED)
	print("ANIMS ", s._ap.get_animation_list())
	quit()
