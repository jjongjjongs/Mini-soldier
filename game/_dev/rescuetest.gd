extends SceneTree
## real path: Main.tscn survival (map, waves from args), kill every wave as it spawns, skip prep timers;
## when the last wave is cleared the rescue scene must play (no result yet), then the result must show as a win.
## Frames from the clear on are saved to /tmp/rescue/<tag>_%05d.png (run with --fixed-fps 30, not headless).
## args: map waves view(tp|fp) tag
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var C = root.get_node("Controls"); C.reset(); C.sel_map = a[0] if a.size() > 0 else "ruins"; C.wave_mode = int(a[1]) if a.size() > 1 else 5
	C.view_fp = a.size() > 2 and a[2] == "fp"
	var tag: String = a[3] if a.size() > 3 else C.sel_map
	DirAccess.make_dir_recursive_absolute("/tmp/rescue")
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var wm = null
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: wm = n
	if a.size() > 4: pl.global_position = str_to_var(a[4])     # stand somewhere (e.g. under a roof)
	for f in 40000:
		pl.invuln_t = 99.0; C.hp = 100
		if wm._state == "prep": wm._prep = minf(wm._prep, 0.05)
		for z in sc.get_tree().get_nodes_in_group("zombie"):
			if not z._dead: z.hit(99999, false, pl)
		await physics_frame
		if C.cleared: break
	print("CLEARED wave ", C.wave, " game_over ", C.game_over, " escape ", RescueEscape.active, " player at ", pl.global_position)
	var n := 0
	for f in 1200:
		await process_frame
		if true:
			root.get_viewport().get_texture().get_image().save_png("/tmp/rescue/%s_%05d.png" % [tag, n]); n += 1
		if C.game_over:
			for k in 20: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/rescue/%s_result.png" % tag)
			break
	print("END game_over ", C.game_over, " victory ", C.victory, " frames ", n, " escape still active ", RescueEscape.active)
	quit()
