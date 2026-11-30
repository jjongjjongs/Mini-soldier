extends SceneTree
## real wave flow (5-wave survival on 폐허 도심): kill everything as it spawns, skip the prep timers;
## the boss must arrive on wave 5 (and only then), killing it must clear the run and pay +100
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "ruins"; C.wave_mode = int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 5
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var wm = null
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: wm = n
	var seen := {}
	var pts_before := 0
	for f in 40000:
		pl.invuln_t = 99.0; C.hp = 100
		if wm._state == "prep": wm._prep = minf(wm._prep, 0.05)
		for z in sc.get_tree().get_nodes_in_group("zombie"):
			if z.is_in_group("boss"):
				var key := "%d:%d" % [C.wave, z.get_instance_id()]
				if not seen.has(key): seen[key] = true; print("BOSS on wave ", C.wave, " ", z.title, " hp ", int(z.hp)); pts_before = C.points
				if f % 20 == 0: z.hit(500, false, null)
			elif not z._dead: z.hit(9999, false, pl)
		await physics_frame
		if C.cleared or wm._state == "done" or C.wave > 21: break
	print("END wave ", C.wave, " cleared ", C.cleared, " boss waves ", seen.keys(), " points gained after boss ", C.points - pts_before)
	quit()
