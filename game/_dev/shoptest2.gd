extends SceneTree
func _initialize() -> void:
	_run()
func _snap(n: String, f := 25) -> void:
	for i in f: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/st2_%s.png" % n)
func _run() -> void:
	await process_frame; await process_frame
	Missions._load(); Missions._data["coins"] = 300; Missions._save()
	var C = root.get_node("Controls")
	for i in 55: C.weapon_id = "ak"; Missions.add("kill")
	for i in 20: C.weapon_id = "m4"; Missions.add("kill")
	change_scene_to_file("res://Menu.tscn")
	for i in 10: await process_frame
	var sh := ShopScreen.new(); current_scene.add_child(sh)
	await _snap("today")
	print("offers=", Profile.offers(), " gift_ready=", Profile.gift_ready())
	var off: String = Profile.offers()[0]
	print("price ", off, " full=", Profile.item(off)["price"], " today=", Profile.price_today(off))
	Profile.claim_gift(); sh._refresh()
	print("after gift coins=", Missions.coins(), " ready=", Profile.gift_ready())
	await _snap("today2")
	sh._cat = "finish"; sh._sel = "fin_neon"; sh._refresh()
	await _snap("finish_neon")
	sh._sel = "gold:ak"; sh._refresh(); sh._on_btn()
	print("gold ak on=", Profile.gold_on("ak"), " mastered m4=", Profile.mastered("m4"))
	await _snap("finish_gold")
	sh._sel = "fin_damascus"; sh._refresh()
	await _snap("damascus")
	# first person: gold AK
	sh.queue_free()
	C.view_fp = true; C.sel_map = "range"; C.reset(); C.loadout = ["ak", "pistol", "knife"]
	change_scene_to_file("res://Training.tscn")
	for i in 90: await process_frame
	await _snap("fp")
	C.view_fp = false; C.loadout = ["m4", "pistol", "knife"]; C.save_settings()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://profile.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://missions.json"))
	quit()
