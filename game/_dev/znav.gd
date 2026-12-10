extends SceneTree
## hand-built zombie maps: is a spot on the navmesh and how long is the walk there from each zone's first spawn?
## -- <map id> <x> <y> <z> [more spots ...]   (Godot world coords)
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var C = root.get_node("Controls"); C.reset(); C.sel_map = a[0]; C.wave_mode = 0
	change_scene_to_file("res://Main.tscn")
	for i in 120: await physics_frame
	var sc = current_scene
	for x in sc.find_children("*", "Node", true, false):
		if x is WaveManager and x.zones:
			for wv in range(1, 12): x.zones.open_for_wave(wv)
	for i in 60: await physics_frame
	var map: RID = sc.get_world_3d().navigation_map
	var from: Vector3 = sc.player.global_position
	var i := 1
	while i + 2 < a.size():
		var p := Vector3(float(a[i]), float(a[i + 1]), float(a[i + 2])); i += 3
		var cp := NavigationServer3D.map_get_closest_point(map, p)
		var pth := NavigationServer3D.map_get_path(map, from, p, true, 3)
		if a[0] == "ruins":      # also from the checkpoint zone's spawn (north-east street)
			var p2 := NavigationServer3D.map_get_path(map, Vector3(20.0, 0.3, -24.0), p, true, 3)
			if p2.size() > 0 and p2[p2.size() - 1].distance_to(p) < 1.0: pth = p2
		var ln := 0.0
		for k in range(1, pth.size()): ln += pth[k].distance_to(pth[k - 1])
		var end := pth[pth.size() - 1] if pth.size() > 0 else Vector3.INF
		print("SPOT %s  nearest nav %s (off %.2f)  path %.1f m, ends %.2f m away" % [p, cp, cp.distance_to(p), ln, end.distance_to(p)])
	quit()
