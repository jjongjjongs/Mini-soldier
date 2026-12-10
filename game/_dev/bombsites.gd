extends SceneTree
## bomb mode: size of the two plant zones of a map. -- <map>
func _initialize() -> void: _run()
func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size(): a += p[i].x * p[(i + 1) % p.size()].y - p[(i + 1) % p.size()].x * p[i].y
	return absf(a) * 0.5
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = OS.get_cmdline_user_args()[0]; C.team_size = 5
	change_scene_to_file("res://BombMode.tscn")
	for i in 120: await physics_frame
	var sc = current_scene
	for s in ["a", "b"]:
		var r: Rect2 = sc.info["site_" + s]
		var ar: float = _area(sc.info["site_%s_poly" % s]) if sc.info.has("site_a_poly") else r.size.x * r.size.y
		print(C.sel_map, " ", s.to_upper(), " box ", snappedf(r.size.x, 0.1), " x ", snappedf(r.size.y, 0.1), " m, area ", snappedf(ar, 1.0), " m2", " poly" if sc.info.has("site_a_poly") else "")
	quit()
