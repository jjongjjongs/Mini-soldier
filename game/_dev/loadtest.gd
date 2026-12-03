extends SceneTree
func _initialize() -> void:
	_run()
func _snap(n: String, f := 15) -> void:
	for i in f: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/lt_%s.png" % n)
func _panel(sc) -> Node:
	for n in sc.find_children("*", "Control", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with("prep_loadout.gd"): return n
	return null
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "range"; C.reset(); C.loadout = ["m4", "pistol", "knife"]
	change_scene_to_file("res://Training.tscn")
	for i in 90: await process_frame
	var sc = current_scene; var p = _panel(sc)
	p.toggle(); await _snap("train_open")
	p._pick("ak", 0)
	print("train weapon=", C.weapon_id, " ammo=", C.ammo, " open=", C.shop_open)
	p.toggle(); for i in 5: await process_frame
	print("train closed shop_open=", C.shop_open)
	C.sel_map = "bazaar"; C.reset(); C.loadout = ["m4", "pistol", "knife"]
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 90: await process_frame
	sc = current_scene; p = _panel(sc)
	for b in sc._bots: b.set_physics_process(false)
	sc.player.invuln_t = 0.0; sc.player.hit(999, false, sc._bots[4])
	await _snap("tdm_dead", 20)
	print("dead: open=", C.shop_open, " lbl=", sc._respawn_lbl.visible)
	p._pick("sniper", 0)
	while not sc.player.alive: await process_frame
	for i in 5: await process_frame
	print("respawned weapon=", C.weapon_id, " ammo=", C.ammo, " open=", C.shop_open)
	C.loadout = ["m4", "pistol", "knife"]; C.save_settings()
	quit()
