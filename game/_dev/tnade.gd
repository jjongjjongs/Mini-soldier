extends SceneTree
## 훈련장 투척 탁자: walk up to each throwable -> centre button -> throw it at the practice zombies;
## the 2 come back 3 s later; leaving the range keeps the 장비 pick
func _initialize() -> void: _run()
func _snap(n: String) -> void:
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nw/tn_%s.png" % n)
func _zs() -> Array: return current_scene.get_tree().get_nodes_in_group("zombie")
func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/nw")
	root.size = Vector2i(1600, 738)
	var C = root.get_node("Controls"); load("res://profile.gd").equip("fin_none")
	C.reset(); C.view_fp = false; C.pnade = "frag"; C.save_settings()
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	pl.invuln_t = 999.0
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 60
	cam.global_position = Vector3(22.4, 2.4, 20.0); cam.look_at(Vector3(22.4, 1.0, 25.5)); cam.current = true
	await _snap("table")
	cam.current = false
	for a in sc._info["armory"]:
		if not String(a["id"]).begins_with("nade:"): continue
		var k := String(a["id"]).substr(5)
		pl.global_position = a["pos"] + Vector3(0, 0.3, 0)
		for i in 8: await physics_frame
		var got: String = sc._swap_id
		var btn: String = sc._swap_btn.text.replace("\n", " / ")
		if got != "": sc._do_swap()
		pl.face(Vector3(20.3, 0.0, 17.5))
		for i in 15: await physics_frame
		for z in _zs(): z.hp = 300.0
		var hp0: Array = _zs().map(func(z): return int(z.hp))
		C.request_throw()
		for i in 15: await physics_frame
		var left: int = C.grenades
		var shot_at := {"molotov": 100, "decoy": 150, "turret": 150, "claymore": 100, "smoke": 160, "cryonade": 105, "shocknade": 105, "flash": 100, "frag": 150}
		for i in int(shot_at.get(k, 120)): await physics_frame
		if k in ["molotov", "decoy", "turret", "smoke", "cryonade", "shocknade", "claymore"]:
			cam.global_position = Vector3(24.5, 4.0, 25.0); cam.look_at(Vector3(20.3, 0.5, 17.5)); cam.current = true
			await _snap("throw_" + k); cam.current = false
		for i in 200: await physics_frame
		var hp1: Array = _zs().map(func(z): return int(z.hp))
		print("TNADE %s offered %s [%s] kind %s left after throw %d now %d zombies %s -> %s" % [k, got, btn, C.nade_kind(), left, C.grenades, hp0, hp1])
		for d in sc.find_children("*", "Deployable", true, false): d.queue_free()
	print("FP check")
	C.view_fp = true
	pl.global_position = Vector3(24.0, 0.3, 21.0); pl.face(Vector3(20.3, 1.0, 17.5))
	C.nade_aiming = true
	for i in 30: await process_frame
	await _snap("fp_aim")
	C.nade_aiming = false; C.view_fp = false
	change_scene_to_file("res://Menu.tscn")
	for i in 20: await process_frame
	print("AFTER train_nade '", C.train_nade, "' nade_kind ", C.nade_kind(), " pnade ", C.pnade)
	C.save_settings()
	quit()
