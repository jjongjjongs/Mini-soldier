extends SceneTree
## quick look at the rescue scene: Main.tscn survival, then mark the run cleared (main starts the rescue as it does
## after the last wave). Saves every 3rd frame to /tmp/rescue/<tag>_%05d.png. args: map view(tp|fp) tag [player pos]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var C = root.get_node("Controls"); C.reset(); C.sel_map = a[0]; C.wave_mode = 5
	C.view_fp = a.size() > 1 and a[1] == "fp"
	var tag: String = a[2] if a.size() > 2 else a[0]
	DirAccess.make_dir_recursive_absolute("/tmp/rescue")
	change_scene_to_file("res://Main.tscn")
	for i in 40: await process_frame
	var sc = current_scene; var pl = sc.player
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: n.queue_free()
	if a.size() > 3: pl.global_position = str_to_var(a[3])
	for i in 30: await physics_frame
	for z in get_nodes_in_group("zombie"): z.queue_free()
	C.wave_total = 5; C.cleared = true
	var n := 0
	for f in 900:
		await process_frame
		if f % 3 == 0: root.get_viewport().get_texture().get_image().save_png("/tmp/rescue/%s_%05d.png" % [tag, n]); n += 1
		if C.game_over: break
	print("END game_over ", C.game_over, " victory ", C.victory, " frames ", n)
	quit()
