extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "range"; C.reset(); C.loadout = ["sniper", "pistol", "knife"]; C.sniper_hold = true
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	pl._equip(0, true)
	for i in 10: await process_frame
	C.fire_held = true
	for i in 30: await process_frame
	print("held: scoped=", C.scoped, " scope_k=", snappedf(pl.scope_k, 0.01), " ammo=", C.ammo)
	root.get_viewport().get_texture().get_image().save_png("/tmp/snipe_held.png")
	C.fire_held = false
	for i in 2: await process_frame
	print("released: scoped=", C.scoped, " ammo=", C.ammo)
	for i in 20: await process_frame
	print("after: scope_k=", snappedf(pl.scope_k, 0.01))
	# quick tap
	for i in 80: await process_frame
	C.fire_held = true; await process_frame; await process_frame
	C.fire_held = false; for i in 3: await process_frame
	print("tap: ammo=", C.ammo, " scoped=", C.scoped)
	change_scene_to_file("res://Menu.tscn")
	for i in 10: await process_frame
	root.get_node("Settings").open()
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/snipe_settings.png")
	C.loadout = ["m4", "pistol", "knife"]; C.save_settings()
	quit()
