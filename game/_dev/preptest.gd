extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "quarter"; C.reset(); C.loadout = ["m4", "pistol", "knife"]
	change_scene_to_file("res://BombMode.tscn")
	for i in 3: await process_frame
	var sc = current_scene
	while sc.state != "prep": await process_frame
	for i in 20: await process_frame
	print("state=", sc.state, " shop_open=", C.shop_open)
	root.get_viewport().get_texture().get_image().save_png("/tmp/prep_open.png")
	var pl := get_first_node_in_group("x")
	for n in sc.find_children("*", "PrepLoadout", true, false):
		n._pick("ak", 0)
		print("loadout=", C.loadout, " weapon=", C.weapon_id, " ammo=", C.ammo)
		n._set_open(false)
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/prep_closed.png")
	while sc.state == "prep": await process_frame
	for i in 5: await process_frame
	print("live: shop_open=", C.shop_open, " weapon=", C.weapon_id)
	C.loadout = ["m4", "pistol", "knife"]; C.save_settings()
	quit()
