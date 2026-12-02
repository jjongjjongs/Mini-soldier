extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var C = root.get_node("Controls"); C.sel_map = "school"; C.reset()
	change_scene_to_file("res://Main.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 120: await physics_frame
	var map: RID = current_scene.get_world_3d().navigation_map
	for t in [Vector3(24, 3.3, -16), Vector3(20, 3.3, -12), Vector3(14, 1.6, -12)]:
		var cp := NavigationServer3D.map_get_closest_point(map, t)
		var path := NavigationServer3D.map_get_path(map, Vector3(-10, 0, -12), t, true)
		print("NAV to %s: closest navmesh point %s | path ends %s (%d pts)" % [t, cp.snapped(Vector3.ONE * 0.1), path[path.size() - 1].snapped(Vector3.ONE * 0.1) if path.size() else "-", path.size()])
	var sp: PhysicsDirectSpaceState3D = current_scene.get_world_3d().direct_space_state
	for x in [10.0, 12.0, 14.0, 16.0, 18.0, 20.0]:
		var h: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 10, -12), Vector3(x, -5, -12)))
		print("ground at x %.0f z -12: %s" % [x, (h["position"] as Vector3).snapped(Vector3.ONE * 0.01) if h else "none"])
	quit()
