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
	var a := Vector3(-30, 0, -26); var b := Vector3(0, 0, 14)
	var path := NavigationServer3D.map_get_path(map, a, b, true)
	print("NAV regions ", NavigationServer3D.map_get_regions(map).size(), " path pts ", path.size())
	quit()
