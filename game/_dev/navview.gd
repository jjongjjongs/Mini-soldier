extends SceneTree
## 제작 · 맵 길 보기 on an imported map: 모델 불러오기 -> 맵으로 쓰기 -> spawns -> 점검 · 봇 길찾기 -> the colours on the map
## env SHOTDIR (screenshots), args: [unit]
func _initialize() -> void: _run()
func shot(n: String) -> void:
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTDIR").path_join("navview_%s.png" % n))
func _run() -> void:
	var unit := float(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 1.0
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("model", "")
	for i in 10: await process_frame
	var scr: ModelImportScreen = hub.get_child(hub.get_child_count() - 1)
	await scr._open(ModelLib.scan()[0])
	scr._set["unit"] = unit; scr._apply(); scr._panel(); scr._frame()
	for i in 6: await process_frame
	await scr._as_map()
	for i in 10: await process_frame
	var me: MapEditor = null
	for n in current_scene.find_children("*", "MapEditor", true, false): me = n
	for sp in [[-38.2, 2.5, -18.9], [-61.4, 2.5, 3.2], [25.2, 2.5, -14.9], [16.8, 2.5, 22.5]]:
		me._d["objs"].append(["sp_red" if sp[0] < 0 else "sp_blue", sp[0], sp[1], sp[2], 0.0, 1.0, "", 0])
	me._rebuild(); me._sel = -1; me._update_sel()
	for i in 10: await process_frame
	await me._full_check()
	print("NAVVIEW floor area %.0f m2 joined %.0f (%d%%)  shown %s" % [me.nav_area, me.nav_joined, roundi(100.0 * me.nav_joined / maxf(me.nav_area, 1.0)), is_instance_valid(me._nav_view)])
	print("LABEL ", me._check_lbl.text)
	me._view("top"); await shot("top")
	me._target = Vector3(-10, 2, 0); me._pitch = -0.9; me._yaw = 0.4; me._dist = 30.0; me._place_cam(); await shot("3d")
	me._target = Vector3(10, 2, -5); me._pitch = -0.55; me._yaw = 2.2; me._dist = 18.0; me._place_cam(); await shot("close")
	me._set_cap(13.2 + 1.2); me._view("top"); await shot("top_upper")
	print("NAVVIEW up to 13.2 m: area %.0f joined %.0f" % [me.nav_area, me.nav_joined])
	me._set_cap(INF)
	me._push_undo()
	print("after edit shown ", is_instance_valid(me._nav_view) and not me._nav_view.is_queued_for_deletion())
	quit()
