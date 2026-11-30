extends SceneTree
## real wave flow (5-wave survival on 폐허 도심): kill everything as it spawns, skip the prep timers;
## the boss must arrive on wave 5 (and only then), killing it must clear the run and pay +100
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "ruins"; C.wave_mode = 5
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var wm = null
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: wm = n
	var seen := {}
	var pts_before := 0
	for f in 9000:
		pl.invuln_t = 99.0; C.hp = 100
		if wm._state == "prep": wm._prep = minf(wm._prep, 0.05)
		for z in sc.get_tree().get_nodes_in_group("zombie"):
			if z.is_in_group("boss"):
				if not seen.has(C.wave): seen[C.wave] = true; print("BOSS on wave ", C.wave, " hp ", z.hp); pts_before = C.points
				if z.global_position.distance_to(pl.global_position) < 40.0 and f % 30 == 0: z.hit(400, false, pl)
			elif not z._dead: z.hit(9999, false, pl)
		await physics_frame
		if C.cleared or wm._state == "done": break
	print("END wave ", C.wave, " cleared ", C.cleared, " boss waves ", seen.keys(), " points gained after boss ", C.points - pts_before)
	quit()
