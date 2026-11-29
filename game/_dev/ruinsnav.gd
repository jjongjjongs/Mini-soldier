extends SceneTree
## 폐허 도심 navmesh: start -> every zone's spawns, before and after each zone opens; 2F of the mall reachable?
func _initialize() -> void: _run()
func _reach(map: RID, a: Vector3, b: Vector3) -> String:
	var p := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, a), b, true)
	var end: Vector3 = p[p.size() - 1] if p.size() else a
	var L := 0.0
	for i in range(1, p.size()): L += p[i - 1].distance_to(p[i])
	return "%s (gap %.1f, len %.0f)" % ["OK " if end.distance_to(b) < 1.5 else "NO ", end.distance_to(b), L]
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "ruins"; C.wave_mode = 5
	change_scene_to_file("res://Main.tscn")
	for i in 90: await process_frame
	var sc = current_scene
	var zg = sc.find_children("*", "ZoneGates", true, false)[0]
	var map: RID = sc.get_tree().root.get_world_3d().navigation_map
	var start: Vector3 = sc.player.global_position
	for i in 30: await physics_frame
	for w in [1, 2, 3, 4]:
		if w > 1:
			zg.open_for_wave(w)
			for i in 240: await physics_frame
		print("== opened zones 0..%d" % zg.opened)
		for zi in zg.zones.size():
			for s in zg.zones[zi]["spawns"]:
				var t := Vector3(s[0], s[1] - 0.8, s[2])
				print("  zone %d %s -> %s" % [zi, t, _reach(map, start, t)])
	# mall upper floor: sample points across the mall and report heights the navmesh has there
	var hs := {}
	for x in range(-34, -6, 2):
		for z in range(-26, -2, 2):
			var q := NavigationServer3D.map_get_closest_point(map, Vector3(x, 6, z))
			if Vector2(q.x - x, q.z - z).length() < 1.0: hs[snappedf(q.y, 0.5)] = hs.get(snappedf(q.y, 0.5), 0) + 1
	print("MALL nav heights ", hs)
	var up := NavigationServer3D.map_get_closest_point(map, Vector3(-19.5, 6, -10))
	print("MALL 2F point ", up, " from start: ", _reach(map, start, up))
	quit()
