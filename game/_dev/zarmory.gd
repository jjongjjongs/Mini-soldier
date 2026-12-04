extends SceneTree
## 훈련장 좀비 무기 보관대: walk up to each slot -> centre button -> it is in hand; fire at the practice zombies;
## a practice kill gives no mission progress / points; leaving the range puts the PvP loadout back
func _initialize() -> void: _run()
func _snap(n: String) -> void:
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nw/za_%s.png" % n)
func _zs() -> Array: return current_scene.get_tree().get_nodes_in_group("zombie")
func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/nw")
	root.size = Vector2i(1600, 738)
	var C = root.get_node("Controls"); var P = load("res://profile.gd"); P.equip("fin_none"); P.equip("wfx_none")
	C.reset(); C.view_fp = false; C.loadout = ["m4", "pistol", "knife"]; C.save_settings()
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	pl.invuln_t = 999.0
	print("PRACTICE zombies ", _zs().size())
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 62
	cam.global_position = Vector3(16.5, 3.2, 18.5); cam.look_at(Vector3(30.5, 1.0, 18.5)); cam.current = true
	await _snap("wide")
	cam.global_position = Vector3(28.2, 1.9, 15.0); cam.look_at(Vector3(30.9, 1.0, 15.0))
	await _snap("close")
	cam.current = false; cam.queue_free()
	var m0 := JSON.stringify(load("res://missions.gd").get("_d")) if load("res://missions.gd").get("_d") != null else ""
	var p0: int = C.points
	for a in sc._info["armory"]:
		if not Weapons.is_zombie(a["id"]): continue
		pl.global_position = a["pos"] + Vector3(0, 0.3, 0)
		for i in 8: await physics_frame
		var got: String = sc._swap_id
		var btn: String = sc._swap_btn.text.replace("\n", " / ")
		if got != "": sc._do_swap()
		for i in 4: await process_frame
		# turn to the practice zombies and fire for a moment
		pl.face(Vector3(20.5, 1.2, a["pos"].z))
		for i in 25: await physics_frame
		var hp0: Array = _zs().map(func(z): return int(z.hp))
		C.fire_held = true
		for i in 90: await physics_frame
		C.fire_held = false
		for i in 30: await physics_frame
		var hp1: Array = _zs().map(func(z): return int(z.hp))
		print("ZARM ", a["id"], " offered ", got, " [", btn, "] holding ", C.weapon_id, " zombies ", hp0, " -> ", hp1)
		if a["id"] in ["flamer", "tesla", "cryo", "harpoon", "glauncher", "chainsaw"]: await _snap("fire_" + a["id"])
	C.view_fp = true
	for i in 20: await process_frame
	await _snap("fp_last")
	print("POINTS gained ", C.points - p0, " kills ", C.kills)
	print("LOADOUT in range ", C.loadout)
	change_scene_to_file("res://Menu.tscn")
	for i in 20: await process_frame
	print("LOADOUT after leaving ", C.loadout)
	C.view_fp = false; C.save_settings()
	quit()
