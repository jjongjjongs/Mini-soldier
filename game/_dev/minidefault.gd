extends SceneTree
func _initialize() -> void:
	_run()
func _snap(n: String, f := 25) -> void:
	for i in f: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/md_%s.png" % n)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	Missions._load(); Missions._data["coins"] = 600; Missions._save()
	change_scene_to_file("res://Menu.tscn")
	await _snap("menu", 50)
	var sh := ShopScreen.new(); current_scene.add_child(sh)
	sh._cat = "body"; sh._sel = "body_swat"; sh._refresh()
	await _snap("shop_body")
	sh._cat = "gear"; sh._sel = "gear_beret"; sh._refresh()
	await _snap("shop_gear")
	sh.queue_free()
	C.sel_map = "downtown"; C.reset(); C.view_fp = false; C.loadout = ["ak", "pistol", "knife"]
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player; pl.invuln_t = 0.0
	var k := 0
	for b in sc._bots:
		b.set_physics_process(false)
		b.global_position = Vector3(1 + k * 2.2, 0.1, -1.5 + (k % 2) * 2.5) if k < 4 else Vector3(0, -40, 0)
		b.look_at(Vector3(-8, 0.1, -0.5), Vector3.UP); k += 1
	pl.global_position = Vector3(-8, 1, -0.5); pl.face(Vector3(10, 1.2, 0))
	await _snap("tdm", 40)
	var cam: Camera3D = get_root().get_viewport().get_camera_3d()
	print("soldier vis=", pl._soldier.visible, " scope_k=", pl.scope_k, " fp=", C.view_fp, " cam=", cam.global_position, " pl=", pl.global_position, " alive=", pl.alive, " inv=", pl.invuln_t)
	C.loadout = ["m4", "pistol", "knife"]; C.save_settings()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://profile.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://missions.json"))
	quit()
