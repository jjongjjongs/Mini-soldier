extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.reset()
	change_scene_to_file("res://Main.tscn")
	for i in 90: await process_frame
	var map := root.get_world_3d().navigation_map
	var roof := Vector3(-8, 3.2, -15)
	print("ROOF closest ", NavigationServer3D.map_get_closest_point(map, roof))
	for a in [Vector3(-8, 0, -10), Vector3(-8, 0, -22), Vector3(14, 0, -15), Vector3(4, 0, -10)]:
		var path := NavigationServer3D.map_get_path(map, a, roof, true)
		print("FROM ", a, " -> end ", path[path.size() - 1] if path.size() > 0 else "none", " n ", path.size(), " ", path)
	quit()
