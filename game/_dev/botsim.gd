extends SceneTree
## bot-only team deathmatch: the player is taken out, 3 v 3 bots. Logs kill positions per lane.
## args: map  red_diff  blue_diff  seconds  [old]
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var a := OS.get_cmdline_user_args()
	var mp: String = a[0] if a.size() > 0 else "downtown"
	var rd: String = a[1] if a.size() > 1 else "reg"
	var bd: String = a[2] if a.size() > 2 else "reg"
	var secs := float(a[3]) if a.size() > 3 else 120.0
	var C = root.get_node("Controls")
	C.sel_map = mp; C.bot_diff = "reg"; C.reset()
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 20: await process_frame
	var sc = current_scene
	var pl = sc.player
	pl.remove_from_group("combatant"); pl.global_position = Vector3(0, -50, 0); pl.set_physics_process(false); pl.visible = false

	while sc._bots.size() < 5: await process_frame
	sc._make_bot(0, "아군 3", Color(0.86, 0.40, 0.33))
	for b in sc._bots:
		if "diff" in b: b.diff = rd if b.team == 0 else bd
	var kills := [0, 0]; var lanes := {"base": 0, "N": 0, "M": 0, "S": 0}; var pts := []
	for b in sc._bots:
		b.died.connect(func(att) -> void:
			if att != null and "team" in att and att.team != b.team:
				kills[att.team] += 1
				var z: float = (b as Node3D).global_position.z
				var x: float = (b as Node3D).global_position.x
				lanes["base" if absf(x) > 24.0 else ("N" if z < -9.0 else ("S" if z > 9.0 else "M"))] += 1
				pts.append(Vector2((b as Node3D).global_position.x, z)))
	Engine.time_scale = 3.0
	var t0 := Time.get_ticks_msec()
	var frames := int(secs * 60.0 / 3.0)
	for f in frames:
		await physics_frame
		sc._score = [0, 0]
	for b in sc._bots:
		print("BOT ", b.team, " ", b.diff, " alive ", b.alive, " pos ", (b as Node3D).global_position.snapped(Vector3.ONE), " tgt ", b._target != null, " mem ", b._mem.size(), " goal ", b._goal.snapped(Vector3.ONE) if b._goal != Vector3.INF else "none", " lane ", b.lane, " wid ", b.wid, " reload ", snappedf(b._reload_t, 0.1))
	print("SIM ", mp, " ", rd, " vs ", bd, " kills red ", kills[0], " blue ", kills[1], " lanes ", lanes, " wall ", (Time.get_ticks_msec() - t0) / 1000.0)
	var s := ""
	for p in pts: s += "%d,%d;" % [int(p.x), int(p.y)]
	print("PTS ", mp, " ", s)
	quit()
