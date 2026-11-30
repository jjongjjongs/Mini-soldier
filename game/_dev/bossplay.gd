extends SceneTree
## boss wave on the real survival path: wave 5 of a 10-wave run on 폐허 도심 -> the brute arrives (banner, bar);
## logs his states and every hit on the player; screenshots 3rd person.
## args: [map] [mode]   mode: watch (default) | cover | jump | roof
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/boss_%s.png" % n)
func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var C = root.get_node("Controls"); C.reset(); C.sel_map = args[0] if args.size() > 0 else "ruins"; C.wave_mode = 10; C.view_fp = "fp" in args
	var mode: String = args[1] if args.size() > 1 else "watch"
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	var wm = null
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: wm = n
	wm._wave = 3; wm._prep = 0.2                    # next wave = 5 -> boss wave
	var forced: String = args[2] if args.size() > 2 else "brute"
	wm._bag = [forced]
	for i in 30: await physics_frame
	for z in sc.get_tree().get_nodes_in_group("zombie"):
		if not z.is_in_group("boss"): z.queue_free()
	wm._to_spawn = 0
	var boss = null
	for i in 400:
		await physics_frame
		var bs = sc.get_tree().get_nodes_in_group("boss")
		if bs.size(): boss = bs[0]; break
	if boss == null: print("NO BOSS"); quit(); return
	print("KIND ", boss.title)
	# weak point: the same 100-damage hit from the front and from behind
	var fwd: Vector3 = -boss.global_transform.basis.z
	var keep: Vector3 = pl.global_position
	var h0: float = boss.hp
	pl.global_position = boss.global_position + fwd * 4.0; boss.hit(100, false, pl)
	var h1: float = boss.hp
	pl.global_position = boss.global_position - fwd * 4.0; boss.hit(100, false, pl)
	print("WEAK front -%d back -%d" % [h0 - h1, h1 - boss.hp])
	pl.global_position = keep
	print("BOSS spawned at ", boss.global_position, " hp ", boss.hp, " player ", pl.global_position)
	await _shot("banner")
	var last_hp: int = C.hp; var last_state := ""
	var hits := []; var crash_put := false
	for f in 2400:
		pl.invuln_t = 0.0
		if C.hp < 60: C.hp = 100; last_hp = 100
		# stop the other zombies from crowding the test
		if forced != "scream":
			for z in sc.get_tree().get_nodes_in_group("zombie"):
				if not z.is_in_group("boss"): z.queue_free()
		wm._to_spawn = 0
		if mode == "open": pl.global_position = Vector3(-22, 0.3, 17); pl.velocity = Vector3.ZERO
		if mode == "charge":
			pl.global_position = Vector3(-20, 0.3, 25.5); pl.velocity = Vector3.ZERO
			if f == 0: boss.global_position = Vector3(-32, 0.4, 25.5); boss.cd["charge"] = 0.0
		if mode == "roof": pl.global_position = Vector3(-26.5, 1.3, 21.5); pl.velocity = Vector3.ZERO
		if mode == "jump" and boss.state == "slam_wind" and boss._t < 0.25 and pl.is_on_floor(): C.request_jump()
		if mode == "crash" and boss.state == "charge" and not crash_put:   # a wall drops in front of the charge: he must crash
			crash_put = true
			var w := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(3, 3, 0.5); cs.shape = bs; w.add_child(cs)
			sc.add_child(w); w.global_position = boss.global_position + boss._charge_dir * 2.2 + Vector3(0, 1.5, 0); w.look_at(w.global_position + boss._charge_dir, Vector3.UP)
		await physics_frame
		if boss.state != last_state:
			print("t=%.1f state %s dist %.1f" % [f / 60.0, boss.state, boss.global_position.distance_to(pl.global_position)]); last_state = boss.state
		if C.hp < last_hp:
			hits.append([f / 60.0, boss.state, last_hp - C.hp]); print("  HIT player -%d during %s" % [last_hp - C.hp, boss.state])
		last_hp = C.hp
		if f in [40, 140, 300, 700]: await _shot(forced + "_" + ("fp_" if C.view_fp else "") + "near%d" % f)
		if f % 120 == 0: print("   pos %s vel %s next %s fin %s floor %s" % [boss.global_position.snapped(Vector3.ONE * 0.1), boss.velocity.snapped(Vector3.ONE * 0.1), boss._agent.get_next_path_position().snapped(Vector3.ONE * 0.1), boss._agent.is_navigation_finished(), boss.is_on_floor()])
	var nz := 0; var hz := 0
	for z in sc.get_tree().get_nodes_in_group("zombie"):
		if not z.is_in_group("boss"):
			nz += 1
			if z.haste > 0.0: hz += 1
	print("HITS ", hits.size(), " total dmg ", hits.reduce(func(a, h): return a + h[2], 0), " boss hp ", boss.hp, " zombies alive ", nz, " hasted ", hz)
	quit()
