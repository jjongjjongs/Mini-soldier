extends SceneTree
func _initialize() -> void:
	_run()
func _snap(n: String, f := 12) -> void:
	for i in f: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/fpt_%s.png" % n)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.view_fp = true
	change_scene_to_file("res://Menu.tscn")
	for i in 10: await process_frame
	current_scene.add_child(SortieScreen.new().setup("팀 데스매치", "3 vs 3 · 봇", "res://TeamDeathmatch.tscn", "team"))
	await _snap("sortie")
	C.sel_map = "downtown"; C.reset()
	C.loadout = ["m4", "pistol", "knife"]
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 90: await process_frame
	var sc = current_scene; var pl = sc.player
	pl.invuln_t = 9999.0
	var k := 0
	for b in sc._bots:
		b.set_physics_process(false)
		b.global_position = Vector3(4 + k * 4, 0.1, -0.5 + (k % 2) * 3.5) if k < 3 else Vector3(0, -40, 0)
		k += 1
	pl.global_position = Vector3(-17, 1, -0.5); pl.face(Vector3(12, 1.2, -0.5))
	await _snap("rifle", 30)
	C.fire_held = true
	await _snap("rifle_fire", 4)
	C.fire_held = false
	C.request_reload()
	await _snap("reload", 20)
	for i in 120: await process_frame
	C.request_swap(1)
	await _snap("pistol", 50)
	C.request_swap(2)
	await _snap("knife", 50)
	C.fire_held = true
	await _snap("knife_stab", 6)
	C.fire_held = false
	# walk into a wall: pull back
	C.request_swap(0)
	for i in 40: await process_frame
	pl.global_position = Vector3(-17, 1, 3.5); pl.face(Vector3(-17, 1.4, 8))
	await _snap("wall", 30)
	print("done fp test")
	quit()
