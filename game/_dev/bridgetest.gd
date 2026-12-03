extends SceneTree
## 무너진 다리, real path: Main.tscn survival on "bridge". Checks the zones (a zombie in each locked zone has no path to
## the player until its wave opens the gate; then it has one), then walks the player round the map for third /
## first person screenshots (/tmp/bridge/<tag>.png). args: tp|fp
func _initialize() -> void: _run()
func _yaw_to(from: Vector3, to: Vector3) -> float:
	var d := to - from; return rad_to_deg(atan2(-d.x, -d.z))
func _run() -> void:
	await process_frame
	root.size = Vector2i(2000, 923)
	var a := OS.get_cmdline_user_args()
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "bridge"; C.wave_mode = 5
	C.view_fp = a.size() > 0 and a[0] == "fp"
	var tag := "fp" if C.view_fp else "tp"
	DirAccess.make_dir_recursive_absolute("/tmp/bridge")
	change_scene_to_file("res://Main.tscn")
	for i in 90: await process_frame
	var sc = current_scene; var pl = sc.player
	var wm = null; var zg = null
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: wm = n
		if n is ZoneGates: zg = n
	print("MAP ", C.sel_map, " player ", pl.global_position, " zones ", zg != null)
	if wm: wm.set_process(false); wm.set_physics_process(false)
	C.prep_left = -1.0
	for z in sc.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	var nav_map: RID = sc.get_world_3d().navigation_map
	var target: Vector3 = pl.global_position
	var check := func(label: String) -> void:
		for zi in zg.zones.size():
			var ok := 0; var n := 0
			for s in zg.zones[zi]["spawns"]:
				var from := NavigationServer3D.map_get_closest_point(nav_map, Vector3(s[0], s[1], s[2]))
				var path := NavigationServer3D.map_get_path(nav_map, from, target, true)
				n += 1
				if path.size() > 0 and path[path.size() - 1].distance_to(target) < 1.6: ok += 1
				else: print("    no path from ", s, " (nearest nav ", from, ") ends ", path[path.size() - 1] if path.size() > 0 else Vector3.INF)
			print("  %s zone %d %s: %d/%d spawns reach the player" % [label, zi, zg.zones[zi]["name"], ok, n])
	if OS.has_environment("PROBE"):
		var prev := Vector3.INF
		for k in 25:
			var q := Vector3(float(OS.get_environment("PROBE")), 0.3, -12.0 + k)
			var cp := NavigationServer3D.map_get_closest_point(nav_map, q)
			var e := Vector3.INF
			if prev != Vector3.INF:
				var path := NavigationServer3D.map_get_path(nav_map, prev, cp, true); e = path[path.size() - 1] if path.size() > 0 else Vector3.INF
			print("  probe ", q, " -> ", cp, " link ends ", e); prev = cp
		quit(); return
	if zg:
		check.call("start")
		for w in [2, 3, 4]:
			zg.open_for_wave(w)
			for i in 90: await physics_frame
			for i in 10: await process_frame
			check.call("after wave %d" % w)
	var pts := [Vector3(-10, 2.3, 0), Vector3(-11.4, 2.3, -5)]
	for k in 12: pts.append(Vector3(-11.4, 2.3 + 3.7 * (k + 1) / 11.0, -6.0 - (k + 1)))
	pts += [Vector3(-11.4, 6, -18.4), Vector3(-13.5, 6, -18.4), Vector3(-15, 6, -18.4), Vector3(-20, 6, -18), Vector3(-30, 6, -8), Vector3(-30, 6, 0)]
	for i in pts.size():
		var cp := NavigationServer3D.map_get_closest_point(nav_map, pts[i])
		var line := "  pt %d %s -> closest %s" % [i, pts[i], cp]
		if i > 0:
			var path := NavigationServer3D.map_get_path(nav_map, NavigationServer3D.map_get_closest_point(nav_map, pts[i - 1]), cp, true)
			line += "  link from prev ends %s" % (path[path.size() - 1] if path.size() > 0 else Vector3.INF)
		print(line)
	if OS.has_environment("NAVONLY"): quit(); return
	# a walk round the map: [name, position, look at]
	var shots := [["1_start", Vector3(0.5, 0.2, -8), Vector3(-8, 1, -16)],
		["2_floor_south", Vector3(-2, 0.2, 22), Vector3(-4, 3, 0)],
		["3_span", Vector3(3.5, 0.3, 1), Vector3(-10, 3, 0)],
		["4_cap", Vector3(-8, 2.5, 3), Vector3(-11.4, 5, -12)],
		["5_stair_top", Vector3(-11.4, 6.2, -16), Vector3(-30, 7, -20)],
		["6_checkpoint", Vector3(-24, 6.2, -14), Vector3(-40, 7, -16)],
		["7_deck", Vector3(-40, 6.2, 1), Vector3(-12, 6.5, 0)],
		["8_helipad", Vector3(-15, 6.2, 2), Vector3(5, 2, -14)]]
	for s in shots:
		pl.global_position = s[1]; pl.velocity = Vector3.ZERO
		pl.aim_yaw = _yaw_to(s[1], s[2]); pl.aim_pitch = 0.0
		for i in 45:
			pl.invuln_t = 99.05; C.prep_left = -1.0
			await process_frame
		var cam := root.get_viewport().get_camera_3d()
		print("SHOT ", s[0], " at ", pl.global_position, " cam ", cam.global_position, " dist ", cam.global_position.distance_to(pl.global_position), " soldier vis ", pl._soldier.is_visible_in_tree(), " ", pl._soldier.global_position, " lens ", pl._soldier.get_meta("lens_hid", false))
		root.get_viewport().get_texture().get_image().save_png("/tmp/bridge/%s_%s.png" % [tag, s[0]])
	quit()
