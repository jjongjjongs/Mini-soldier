extends SceneTree
func _initialize() -> void:
	_run()
func _shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/tr_%s.png" % n)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.reset(); C.view_fp = false; C.loadout[0] = "m4"; C.save_settings()
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	pl.face(Vector3(0, 1.2, -20))
	await _shot("spawn")
	# armory: stand in front of the AK
	var ak: Dictionary = {}
	for a in sc._info["armory"]: if a["id"] == "ak": ak = a
	pl.global_position = ak["pos"] + Vector3(0, 0.5, 0); pl.face(ak["pad"])
	for i in 20: await physics_frame
	await _shot("armory")
	print("SWAP visible ", sc._swap_btn.visible, " text ", sc._swap_btn.text.replace("\n", " / "), " loadout before ", C.loadout)
	sc._do_swap()
	print("loadout after ", C.loadout, " weapon ", C.weapon_id)
	# dummies take damage
	var ds := sc.find_children("*", "TrainingDummy", true, false)
	for d in ds: d.hit(34, false); d.hit(87, true)
	pl.global_position = Vector3(1.5, 0.5, 16); pl.face(Vector3(0, 1.5, 8))
	for i in 10: await physics_frame
	await _shot("dummies")
	# kill house run
	pl.global_position = sc._info["kh_start"] + Vector3(0, 0.5, 0)
	for i in 10: await physics_frame
	for t in sc._kh: t.hit(200, false)
	for i in 10: await process_frame
	print("KH best ", sc._kh_best, " label ", sc._timer_lbl.text)
	# course
	pl.global_position = sc._info["course_start"] + Vector3(0, 0.5, 0)
	for i in 10: await physics_frame
	pl.global_position = sc._info["course_end"] + Vector3(0, 0.6, 0)
	for i in 30: await physics_frame
	print("COURSE best ", sc._co_best, " y ", pl.global_position.y)
	pl.global_position = Vector3(-3, 0.5, -1.5); pl.face(Vector3(-3, 1.2, -20))
	for i in 10: await physics_frame
	await _shot("range")
	pl.global_position = Vector3(-14, 0.5, 8); pl.face(Vector3(-22, 1.2, -6))
	for i in 10: await physics_frame
	await _shot("killhouse")
	quit()
