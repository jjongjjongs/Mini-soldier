extends SceneTree
## 폐허 도심: surface + navmesh along the two mall escalators (mall centre (-19.5, -14); escalators x ±6.3, Blender y -0.3..6.5)
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "ruins"; C.wave_mode = 5
	change_scene_to_file("res://Main.tscn")
	for i in 90: await process_frame
	var sc = current_scene
	var space = sc.get_world_3d().direct_space_state
	var map: RID = sc.get_world_3d().navigation_map
	for sx in [-6.3, 6.3]:
		var line := ""
		for k in range(-6, 22):
			var by := -1.0 + k * 0.4                     # blender y offset from centre -> godot z = 14 - by ... centre z -14 => z = -14 - by
			var p := Vector3(-19.5 + sx, 9.0, -14.0 - by)
			var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 10)
			var h = space.intersect_ray(q)
			var n := NavigationServer3D.map_get_closest_point(map, Vector3(p.x, h.position.y if h else 0.0, p.z))
			line += "%.1f:%.2f/%s " % [by, h.position.y if h else -1.0, "n" if n.distance_to(Vector3(p.x, h.position.y if h else 0.0, p.z)) < 0.4 else "-"]
		print("ESC ", sx, " ", line)
	quit()
