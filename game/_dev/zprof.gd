extends SceneTree
## crowd cost: survival on a zombie map, N zombies spawned through WaveManager._spawn_one chasing an invulnerable
## player; prints mean process / physics ms (Performance monitors) and splits: body anim off, zombie logic off.
## args: <map> <n>
func _initialize() -> void: _run()
func _avg(frames: int, C) -> Array:
	var pr := 0.0; var ph := 0.0; var t0 := Time.get_ticks_usec()
	for i in frames:
		C.prep_left = -1.0
		current_scene.player.invuln_t = 99.05
		await process_frame
		pr += Performance.get_monitor(Performance.TIME_PROCESS); ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	return [pr / frames * 1000.0, ph / frames * 1000.0, (Time.get_ticks_usec() - t0) / 1000.0 / frames]
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var C = root.get_node("Controls"); C.reset(); C.sel_map = a[0] if a.size() > 0 else "bridge"; C.wave_mode = 5
	var n := int(a[1]) if a.size() > 1 else 28
	change_scene_to_file("res://Main.tscn")
	for i in 90: await process_frame
	var sc = current_scene; var wm = null
	for x in sc.find_children("*", "Node", true, false):
		if x is WaveManager: wm = x
	wm.set_process(false)
	for z in sc.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	await process_frame
	var r = await _avg(60, C)
	print("empty: process %.2f ms  physics %.2f ms  frame %.2f ms" % r)
	if OS.has_environment("SPAWN1"):
		for j in 6:
			var t0 := Time.get_ticks_usec(); wm._spawn_one(); var t1 := Time.get_ticks_usec()
			var line := "  spawn call %.1f ms, next frames:" % ((t1 - t0) / 1000.0)
			for f in 8:
				var a0 := Time.get_ticks_usec(); await process_frame
				line += " %.1f" % ((Time.get_ticks_usec() - a0) / 1000.0)
			print(line)
			for f in 20: await process_frame
		quit(); return
	for i in n: wm._spawn_one()
	await process_frame
	# a crowd round the player (2-25 m, all sides) like a late wave
	var nav_map: RID = sc.get_world_3d().navigation_map
	var pp: Vector3 = sc.player.global_position
	seed(7)
	for z in sc.get_tree().get_nodes_in_group("zombie"):
		var ang := randf() * TAU; var rr := 2.5 + 23.0 * pow(randf(), 1.5)
		z.global_position = NavigationServer3D.map_get_closest_point(nav_map, pp + Vector3(cos(ang) * rr, 0, sin(ang) * rr)) + Vector3(0, 0.1, 0)
	for i in 30: await process_frame
	if OS.has_environment("NOSIM"):
		for z in sc.get_tree().get_nodes_in_group("zombie"):
			for x in z.find_children("*", "PhysicalBoneSimulator3D", true, false): x.get_parent().remove_child(x); x.free()
	if OS.has_environment("SERIES"):
		for w in 12:
			r = await _avg(50, C)
			var att := 0
			for z in sc.get_tree().get_nodes_in_group("zombie"): if z.global_position.distance_to(sc.player.global_position) < 2.0: att += 1
			print("  win %d: process %.2f  physics %.2f  within 2 m %d" % [w, r[0], r[1], att])
		quit(); return
	r = await _avg(300, C)
	print("%d zombies: process %.2f ms  physics %.2f ms  frame %.2f ms" % ([n] + r))
	var zs: Array = sc.get_tree().get_nodes_in_group("zombie")
	var near := 0
	for z in zs: if z.global_position.distance_to(sc.player.global_position) < 12: near += 1
	print("  alive ", zs.size(), " within 12 m ", near)
	sc.player.set_process(false)
	r = await _avg(150, C)
	print("  player _process off: process %.2f  physics %.2f" % [r[0], r[1]])
	sc.player.set_process(true); sc.player.set_physics_process(false)
	r = await _avg(150, C)
	print("  player _physics off: process %.2f  physics %.2f" % [r[0], r[1]])
	sc.player.set_physics_process(true)
	for z in zs: z.set_physics_process(false)
	r = await _avg(150, C)
	print("  zombie physics off: process %.2f  physics %.2f" % [r[0], r[1]])
	for z in zs: z.set_physics_process(true); z._body.set_process(false)
	r = await _avg(150, C)
	print("  body _process off: process %.2f  physics %.2f" % [r[0], r[1]])
	var dummy := Node3D.new(); sc.add_child(dummy); dummy.global_position = NavigationServer3D.map_get_closest_point(sc.get_world_3d().navigation_map, sc.player.global_position + Vector3(-40, 6, 0))
	for z in zs: z._body.set_process(true); z.player = dummy
	r = await _avg(150, C)
	print("  chasing a far point (no attacks): process %.2f  physics %.2f" % [r[0], r[1]])
	for z in zs: z.player = null
	r = await _avg(150, C)
	print("  zombies idle (no target): process %.2f  physics %.2f" % [r[0], r[1]])
	var cnt := {}
	for x in zs[0].find_children("*", "", true, false): cnt[x.get_class()] = cnt.get(x.get_class(), 0) + 1
	print("  nodes in one zombie: ", cnt)
	quit()
