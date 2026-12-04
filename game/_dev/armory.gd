extends SceneTree
## 훈련장 무기 보관대: every PvP weapon on the shelf; walk up to one -> the centre button -> it is in hand
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	root.size = Vector2i(1600, 738)
	var C = root.get_node("Controls"); load("res://profile.gd").equip("fin_none")
	C.reset(); C.view_fp = false
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 60
	cam.global_position = Vector3(0, 2.6, 19.0); cam.look_at(Vector3(0, 1.1, 25.1)); cam.current = true
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nw/armory_wide.png")
	cam.global_position = Vector3(-6.5, 1.9, 22.6); cam.look_at(Vector3(-6.5, 1.1, 25.1))
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nw/armory_close.png")
	cam.current = false; cam.queue_free()
	for a in sc._info["armory"]:
		pl.global_position = a["pos"] + Vector3(0, 0.3, 0)
		for i in 8: await physics_frame
		var got: String = sc._swap_id
		if got != "": sc._do_swap()
		for i in 4: await process_frame
		print("ARMORY ", a["id"], " offered ", got, " holding ", C.weapon_id)
	pl.global_position = sc._info["armory"][2]["pos"] + Vector3(0, 0.3, 0); C.loadout[0] = "m4"; pl._equip(0, true)
	pl.face(Vector3(sc._info["armory"][2]["pos"].x, 1.1, 25.1))
	for i in 20: await physics_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nw/armory_button.png")
	C.loadout = ["m4", "pistol", "knife"]; C.save_settings()
	quit()
