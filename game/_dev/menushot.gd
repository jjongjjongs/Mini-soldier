extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	Missions.add("kill", 4); Missions.add("headshot", 3); Missions.add("match", 1)
	Missions.record("팀 데스매치", "다운타운", "승리 30 : 24 · 처치 9")
	var t0 := Time.get_ticks_msec()
	change_scene_to_file("res://Menu.tscn")
	await process_frame
	await process_frame
	print("menu load ms=", Time.get_ticks_msec() - t0)
	for i in 60: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/menu_real.png")
	print("missions=", Missions.today(), " coins=", Missions.coins())
	quit()
