extends SceneTree
## a remade bomb map through the real path: 출격 screen (폭파미션) -> its card -> launch -> third / first person with the HUD.
## -- <map id> <out dir> [bomb | team | dm]
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_cmdline_user_args()[1], n])
func _run() -> void:
	var id: String = OS.get_cmdline_user_args()[0]
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var C = root.get_node("Controls")
	C.bot_diff = "reg"; C.team_size = 5; C.view_fp = false
	var kind: String = OS.get_cmdline_user_args()[2] if OS.get_cmdline_user_args().size() > 2 else "bomb"
	var so := SortieScreen.for_kind(kind)
	current_scene.add_child(so)
	for i in 10: await process_frame
	var card: Dictionary = SortieScreen.maps_for(kind).filter(func(m): return m["id"] == id)[0]
	print("SORTIE card: ", card["name"], " · ", card["size"], " · ", card["tag"], " · plan ", card.get("plan", "-"))
	C.sel_map = id; so._refresh()
	await _shot("r1_sortie")
	so._launch()
	for i in 150: await process_frame
	var sc = current_scene; var pl = sc.player
	print("MATCH map=", C.sel_map, " player at ", pl.global_position.snapped(Vector3.ONE * 0.1), " on floor ", pl.is_on_floor(), " bots ", (sc.get("bots") if sc.get("bots") != null else []).size())
	await _shot("r2_third_person")
	quit()
