extends SceneTree
## current sortie screen per mode + the co-op room as host (for lobby redesign mockups)
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 50: await process_frame
	var ms := [["웨이브 서바이벌", "PvE · 좀비 방어 · 혼자", "res://Main.tscn", "survival"], ["데스매치", "개인전 · 최대 12명", "res://Deathmatch.tscn", "dm"],
		["팀 데스매치", "최대 6 vs 6 · 봇", "res://TeamDeathmatch.tscn", "team"], ["폭파미션", "최대 6 vs 6 · 폭탄 설치/해체", "res://BombMode.tscn", "bomb"],
		["훈련", "훈련장 · 표적 사격", "res://Training.tscn", "training"], ["미니게임", "점프맵 · 기록 도전", "res://JumpMap.tscn", "minigame"]]
	for m in ms:
		var s = load("res://sortie.gd").new().setup(m[0], m[1], m[2], m[3]); current_scene.add_child(s)
		for i in 25: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/sortie_%s.png" % m[3])
		s.queue_free(); await process_frame
	var cs = load("res://coop_screen.gd").new(); current_scene.add_child(cs)
	for i in 10: await process_frame
	root.get_node("Net").host_room(); cs._show_room()
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/room_coop.png")
	root.get_node("Net").set_opt("mode", "tdm")
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/room_tdm.png")
	root.get_node("Net").leave()
	quit()
