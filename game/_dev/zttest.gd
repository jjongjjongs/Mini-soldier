extends SceneTree
## Real path for the zombie throwables: coins -> shop (좀비 투척) buy -> 장비 · 투척 tab pick -> bridge survival;
## the player throws each kind (grenade button hold + release) at a pack. Prints kills / frozen / stunned / lured.
## args: [tp|fp]; shots in /tmp/zt/
func _initialize() -> void: _run()
var sc; var pl; var nav: RID; var zs: Array = []
func C(): return root.get_node("Controls")
func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/zt/%s.png" % n); print("SHOT ", n)
func _frames(n: int, each := Callable()) -> void:
	for i in n:
		if pl: pl.invuln_t = 99.0
		C().prep_left = -1.0
		if each.is_valid(): each.call(i)
		await process_frame
func _pack(n: int, dist: float, hps := 1.0) -> void:
	for z in zs: if is_instance_valid(z): z.queue_free()
	zs.clear()
	for i in n:
		var z := Zombie.new(); z.player = pl; z.hp_scale = hps; sc.add_child(z)
		var p: Vector3 = pl.global_position + Vector3(-1.6 + 3.2 * float(i) / maxf(1.0, n - 1), 0, -dist - 0.8 * (i % 2))
		z.global_position = NavigationServer3D.map_get_closest_point(nav, p) + Vector3(0, 0.05, 0)
		zs.append(z)
func _dead() -> int:
	var k := 0
	for z in zs: if not is_instance_valid(z) or z._dead: k += 1
	return k
func _run() -> void:
	await process_frame
	root.size = Vector2i(2000, 923)
	DirAccess.make_dir_recursive_absolute("/tmp/zt")
	var fp := OS.get_cmdline_user_args().has("fp")
	Missions.earn(10000)
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	var shop = load("res://shop_screen.gd").new(); current_scene.add_child(shop)
	for i in 10: await process_frame
	shop._cat = "ztoss"; shop._sel = "zt_molotov"; shop._refresh()
	for i in 15: await process_frame
	if not fp: await _shot("shop_ztoss")
	for k in ["molotov", "decoy", "cryonade", "shocknade"]:
		shop._sel = "zt_" + k; shop._refresh(); await process_frame
		if not Profile.owns("zt_" + k): shop._on_btn()            # the shop's buy button
		print("owned ", k, " ", Profile.owns("zt_" + k), " znade now ", C().znade)
	for i in 10: await process_frame
	if not fp: await _shot("shop_ztoss_owned")
	shop.queue_free()
	C().set_zmode(true)
	var lo = LoadoutScreen.new(); current_scene.add_child(lo)
	for i in 10: await process_frame
	lo._tabs[3].pressed.emit()
	for i in 5: await process_frame
	lo._cards.get_child(3).pressed.emit()     # 냉동 수류탄
	for i in 5: await process_frame
	lo._equip_btn.pressed.emit()
	for i in 15: await process_frame
	print("loadout tab picked ", C().znade, " kind ", C().nade_kind())
	if not fp: await _shot("loadout_toss")
	lo.queue_free()
	var only := OS.get_environment("ONLY")
	var tag := "fp" if fp else "tp"
	for k in ["molotov", "decoy", "cryonade", "shocknade"]:
		if only != "" and only != k: continue
		C().znade = k; C().save_settings()
		C().reset(); C().sel_map = "bridge"; C().wave_mode = 5; C().view_fp = fp
		change_scene_to_file("res://Main.tscn")
		for i in 60: await process_frame
		sc = current_scene; pl = sc.player; nav = sc.get_world_3d().navigation_map
		for n in sc.find_children("*", "WaveManager", true, false): n.process_mode = Node.PROCESS_MODE_DISABLED
		for u in sc.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
		for z in sc.get_tree().get_nodes_in_group("zombie"): z.queue_free()
		pl.global_position = Vector3(-2, 0.25, 11); pl.aim_yaw = 0.0; pl.aim_pitch = -4.0
		await _frames(20)
		_pack(6, 7.0, 3.0 if k != "decoy" else 1.0)
		if k == "decoy":                 # lure test: pack spread to the side, decoy lands away from the player
			for i in zs.size(): zs[i].global_position = NavigationServer3D.map_get_closest_point(nav, pl.global_position + Vector3(-6 + 2.4 * i, 0, -12)) + Vector3(0, 0.05, 0)
		await _frames(5)
		pl.aim_pitch = -10.0
		var g0: int = C().grenades
		C().nade_aiming = true
		await _frames(18, func(i): if i == 14: _shot("%s_aim_%s" % [k, tag]))
		C().nade_aiming = false; C()._nade_throw = true
		var st := {"fz": 0, "stun": 0, "lure": 0, "burn": 0}
		await _frames(150, func(i):
			var fz := 0; var sn := 0; var lu := 0; var bn := 0
			for z in zs:
				if not is_instance_valid(z): continue
				if z._frozen_t > 0.0: fz += 1
				if z._stagger > 0.0: sn += 1
				if z.lure_t > 0.0: lu += 1
				if z._burn > 0.0: bn += 1
			st["fz"] = maxi(st["fz"], fz); st["stun"] = maxi(st["stun"], sn); st["lure"] = maxi(st["lure"], lu); st["burn"] = maxi(st["burn"], bn)
			var gn: Array = sc.find_children("*", "Grenade", true, false)
			if k == "decoy" and i % 15 == 0 and not gn.is_empty(): print("  nade at ", gn[0].global_position, " t ", snappedf(gn[0]._t, 0.1), " inblast ", gn[0]._in_blast(gn[0].global_position + Vector3(0, 0.15, 0), 5.0).size(), " lure ", zs[0].lure_pos)
			if k == "decoy" and i % 15 == 0: print("  decoy hp ", zs.map(func(z): return int(z.hp) if is_instance_valid(z) else -1), " d ", zs.map(func(z): return snappedf(z.global_position.distance_to(pl.global_position), 0.1) if is_instance_valid(z) else -1))
			if i in [40, 75, 110]: _shot("%s_%d_%s" % [k, i, tag]))
		print("RESULT ", k, ": grenades ", g0, "->", C().grenades, " dead ", _dead(), "/6 frozen ", st["fz"], " stunned ", st["stun"], " lured ", st["lure"], " burning ", st["burn"])
	quit()
