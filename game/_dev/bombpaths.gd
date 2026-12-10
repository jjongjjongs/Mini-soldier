extends SceneTree
## bomb mode: how far each side walks from its start to the two sites (navmesh path lengths). -- <map>
func _initialize() -> void: _run()
func _len(m: RID, a: Vector3, b: Vector3) -> float:
	var p := NavigationServer3D.map_get_path(m, a, b, true)
	var L := 0.0
	for i in range(1, p.size()): L += p[i - 1].distance_to(p[i])
	return L if p.size() > 1 and p[p.size() - 1].distance_to(b) < 3.0 else -1.0
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = OS.get_cmdline_user_args()[0]; C.team_size = 5
	change_scene_to_file("res://BombMode.tscn")
	for i in 240: await physics_frame
	var sc = current_scene
	var m: RID = sc.get_world_3d().navigation_map
	for side in ["att", "def"]:
		var s: Vector3 = sc._spawn_k(sc.info[side], 0)
		for site in ["A", "B"]:
			var c: Vector3 = sc._site_center(site)
			print(C.sel_map, " ", side, " start ", s.snapped(Vector3.ONE), " -> ", site, " ", c.snapped(Vector3.ONE), ": straight ", snappedf(s.distance_to(c), 1.0), " m, walk ", snappedf(_len(m, s, c), 1.0), " m")
	quit()
