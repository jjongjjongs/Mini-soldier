extends SceneTree
func _initialize() -> void: _run()
func P(x: float, y: float, z: float) -> Vector3: return Vector3(x - 56.0, z, y - 50.0)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "quarter"; C.team_size = 5
	change_scene_to_file("res://BombMode.tscn")
	for i in 240: await physics_frame
	var sc = current_scene
	var m: RID = sc.get_world_3d().navigation_map
	for a in OS.get_cmdline_user_args():
		var v := a.split(",")
		var t := P(float(v[0]), float(v[1]), float(v[2]))
		var cp := NavigationServer3D.map_get_closest_point(m, t)
		var p := NavigationServer3D.map_get_path(m, P(58, 92, 0), t, true, 3)
		var e: Vector3 = p[p.size() - 1] if p.size() > 0 else Vector3.ZERO
		print(a, " closest nav (plan) ", Vector3(cp.x + 56, cp.z + 50, cp.y).snapped(Vector3.ONE * 0.1), "  path end ", Vector3(e.x + 56, e.z + 50, e.y).snapped(Vector3.ONE * 0.1))
	quit()
