extends SceneTree
## quarter remake through the real path: 출격 screen (폭파미션) -> the 구도심 card -> launch -> third / first person with the HUD.
## -- <out dir>
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_cmdline_user_args()[0], n])
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var C = root.get_node("Controls")
	C.bot_diff = "reg"; C.team_size = 5; C.view_fp = false
	var so := SortieScreen.new().setup("폭파미션", "", "res://BombMode.tscn", "bomb")
	current_scene.add_child(so)
	for i in 10: await process_frame
	var card: Dictionary = SortieScreen.maps_for("bomb").filter(func(m): return m["id"] == "quarter")[0]
	print("SORTIE card: ", card["name"], " · ", card["size"], " · ", card["tag"], " · plan ", card["plan"])
	C.sel_map = "quarter"; so._refresh()
	await _shot("r1_sortie")
	so._launch()
	for i in 150: await process_frame
	var sc = current_scene; var pl = sc.player
	print("MATCH map=", C.sel_map, " player at ", pl.global_position.snapped(Vector3.ONE * 0.1), " on floor ", pl.is_on_floor(), " bots ", sc.bots.size())
	await _shot("r2_third_person")
	C.view_fp = true
	if pl.has_method("set_view"): pl.set_view(true)
	for i in 30: await process_frame
	await _shot("r3_first_person")
	quit()
