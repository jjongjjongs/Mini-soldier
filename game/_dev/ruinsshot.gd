extends SceneTree
## real path: survival on 폐허 도심 -> screenshots (3rd person at the start, aerial), tris / calls, zones
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ru_%s.png" % n)
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "ruins"; C.view_fp = "fp" in OS.get_cmdline_user_args(); C.wave_mode = 5
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	print("MAP ", C.sel_map, " player ", pl.global_position, " on floor ", pl.is_on_floor())
	var zg = sc.find_children("*", "ZoneGates", true, false)
	print("ZONES ", zg.size(), " gates ", zg[0]._gates.size() if zg.size() else -1, " spawns ", zg[0].spawns() if zg.size() else [])
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	await _shot("start")
	print("RENDER tris %d calls %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 55; cam.far = 400
	for v in [["aerial", Vector3(30, 55, 45), Vector3(-2, 0, 0)], ["plaza", Vector3(-35, 2.0, 18), Vector3(-10, 1.5, 25)], ["crossing", Vector3(0, 6, 4), Vector3(28, 0, 22)], ["fire", Vector3(20, 2.0, 16), Vector3(29.4, 1.5, 22.8)],
			["mall", Vector3(-19.6, 1.7, 1.5), Vector3(-19.6, 2.5, -20)], ["mall2f", Vector3(-28, 6.5, -21.3), Vector3(-10, 3, -12)], ["check", Vector3(19, 2.2, -4), Vector3(15, 1, -20)]]:
		cam.global_position = v[1]; cam.look_at(v[2], Vector3.UP); cam.current = true
		await _shot(v[0])
	quit()
