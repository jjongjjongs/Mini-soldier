extends SceneTree
## real path: survival (5 waves), zombies around, the player dies -> 전멸 scene -> result overlay.
## /tmp/zp/fail_<tp|fp>_<n>.png   args: tp|fp [map]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	root.size = Vector2i(2000, 923)
	var a := OS.get_cmdline_user_args()
	var C = root.get_node("Controls"); C.reset(); C.sel_map = a[1] if a.size() > 1 else "bridge"; C.wave_mode = 5
	C.view_fp = a.size() > 0 and a[0] == "fp"
	var tag := "fp" if C.view_fp else "tp"
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene
	var wm = null
	for x in sc.find_children("*", "Node", true, false):
		if x is WaveManager: wm = x
	wm._prep = 0.05
	for i in 150:                              # let the first wave walk in
		sc.player.invuln_t = 99.05; await process_frame
	for z in sc.get_tree().get_nodes_in_group("zombie"):   # a few right next to the player
		var o := Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		z.global_position = NavigationServer3D.map_get_closest_point(sc.get_world_3d().navigation_map, sc.player.global_position + o)
	for i in 10: sc.player.invuln_t = 99.05; await process_frame
	print("KILL at ", Time.get_ticks_msec())
	sc.player.invuln_t = 0.0; sc.player.visible = true
	C.hp = 5; sc.player.hit(10)
	# run with --fixed-fps 30: the scene's real time is 1/30 s a frame
	var t0 := Time.get_ticks_msec(); var shots := [9, 27, 51, 78, 103]; var f := 0
	while f <= shots[-1]:
		await process_frame; f += 1
		if f % 10 == 0: print("f ", f, " ", Time.get_ticks_msec(), " ds ", DefeatScene.active)
		if f in shots: root.get_viewport().get_texture().get_image().save_png("/tmp/zp/fail_%s_%d.png" % [tag + C.sel_map, shots.find(f)])
	while not C.game_over and f < 200: await process_frame; f += 1
	for i in 20: await process_frame
	print("game_over ", C.game_over, " victory ", C.victory, " paused ", paused, " time_scale ", Engine.time_scale, " after ", Time.get_ticks_msec() - t0, " ms")
	root.get_viewport().get_texture().get_image().save_png("/tmp/zp/fail_%s_result.png" % (tag + C.sel_map))
	quit()
