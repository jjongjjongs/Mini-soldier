extends SceneTree
func _initialize() -> void:
	_run()
func _snap(n: String, f := 20) -> void:
	for i in f: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/st_%s.png" % n)
func _run() -> void:
	await process_frame; await process_frame
	# fake progress: missions coins + a few matches
	Missions._load(); Missions._data["coins"] = 520; Missions._save()
	var C = root.get_node("Controls")
	for i in 30: C.weapon_id = ["ak", "m4", "sniper", "knife"][i % 4]; Missions.add("kill")
	Missions.add("headshot", 9)
	for i in 40: Profile.bump("hits")
	Profile.bump("deaths", 18); Profile.bump("time", 5400)
	Missions.record("팀 데스매치", "다운타운", "30 : 24 · 처치 9", true)
	Missions.record("폭파미션", "구도심", "5 : 7 · 처치 14", false)
	Missions.record("데스매치", "사막 시장", "처치 20", true, "1위")
	change_scene_to_file("res://Menu.tscn")
	for i in 10: await process_frame
	var sh := ShopScreen.new(); current_scene.add_child(sh)
	await _snap("shop1")
	sh._sel = "suit_wood"; sh._refresh()
	sh._on_btn()            # buy + equip
	print("coins after suit=", Missions.coins(), " equip=", Profile.equipped("suit"))
	sh._cat = "finish"; sh._sel = "fin_gold"; sh._refresh(); sh._on_btn()
	print("coins after gold=", Missions.coins(), " finish=", Profile.equipped("finish"))
	await _snap("shop2")
	sh._cat = "title"; sh._sel = "tt_sniper"; sh._refresh(); sh._on_btn()
	await _snap("shop3")
	sh.queue_free()
	for i in 10: await process_frame
	change_scene_to_file("res://Menu.tscn")
	await _snap("menu", 50)
	current_scene.add_child(RecordsScreen.new())
	await _snap("records")
	# in game: first person gold gun
	C.view_fp = true; C.sel_map = "range"; C.reset(); C.loadout = ["ak", "pistol", "knife"]
	change_scene_to_file("res://Training.tscn")
	for i in 90: await process_frame
	await _snap("fp_gold")
	C.view_fp = false; C.loadout = ["m4", "pistol", "knife"]; C.save_settings()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://profile.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://missions.json"))
	quit()
