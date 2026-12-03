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
	for y in [0.5, 1.8, 2.7, 3.5]:
		for x in [-7.5, -6.5, -5.5]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, y, -11), Vector3(x, y, 0))
			var h := sp.intersect_ray(q)
			print("WALL x ", x, " y ", y, " -> ", h.get("position", "none"), " ", h.get("collider", null))
	quit()
