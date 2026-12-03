extends SceneTree
## Real path for the new zombie weapons: coins -> shop buy + upgrade -> 장비 (zombie loadout) -> bridge survival;
## each weapon fires (fire button held) into a pack of zombies. Prints kills / frozen counts, shots in /tmp/zw/.
## args: [tp|fp]
func _initialize() -> void: _run()
var sc; var pl; var nav: RID; var zs: Array = []
func C(): return root.get_node("Controls")
func _shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/zw/%s.png" % n); print("SHOT ", n)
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
## aim the crosshair at the middle of the living pack's chests (what a player does)
func _aim_pack() -> void:
	var c := Vector3.ZERO; var n := 0
	for z in zs:
		if is_instance_valid(z) and not z._dead: c += z.global_position + Vector3(0, 0.8, 0); n += 1
	if n == 0: return
	c /= n
	var cam := root.get_viewport().get_camera_3d()
	var d: Vector3 = c - cam.global_position
	pl.aim_yaw = rad_to_deg(atan2(-d.x, -d.z)); pl.aim_pitch = rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
func _dead() -> int:
	var k := 0
	for z in zs: if not is_instance_valid(z) or z._dead: k += 1
	return k
func _run() -> void:
	await process_frame
	root.size = Vector2i(2000, 923)
	DirAccess.make_dir_recursive_absolute("/tmp/zw")
	var fp := OS.get_cmdline_user_args().has("fp")
	# --- shop: earn, buy, upgrade (the shop's own calls)
	Missions.earn(30000)
	for id in ["chainsaw", "minigun", "cryo", "glauncher"]:
		if not Profile.owns("zw_" + id): print("buy ", id, " ", Profile.buy("zw_" + id))
	for i in 3: Profile.upgrade("minigun")
	for i in 5: Profile.upgrade("cryo")
	print("levels ", Profile.wlevel("minigun"), " ", Profile.wlevel("cryo"), " ", Profile.wlevel("chainsaw"), " cost next minigun ", Profile.upgrade_cost("minigun"))
	print("minigun lv3 ", Weapons.get_w("minigun")["dmg"], " spin ", Weapons.get_w("minigun")["spin"])
	print("cryo lv5 ", Weapons.get_w("cryo")["dmg"], " mult ", Weapons.get_w("cryo").get("frozen_mult"), " freeze ", Weapons.get_w("cryo")["freeze"])
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	if not fp:
		var shop = load("res://shop_screen.gd").new(); current_scene.add_child(shop)
		for i in 10: await process_frame
		shop._cat = "zweapon"; shop._sel = "zw_minigun"; shop._refresh()
		for i in 15: await process_frame
		await _shot("shop_minigun")
		shop._on_btn()                                  # one more level through the button
		for i in 10: await process_frame
		print("after button minigun lv ", Profile.wlevel("minigun"))
		await _shot("shop_minigun_after")
		shop.queue_free()
	# --- loadout (zombie): pick the new weapons as the 장비 screen does
	C().set_zmode(true)
	C().set_loadout(0, "minigun"); C().set_loadout(2, "chainsaw")
	var lo = LoadoutScreen.new(); current_scene.add_child(lo)
	for i in 15: await process_frame
	if not fp: await _shot("loadout")
	lo.queue_free()
	C().reset(); C().sel_map = "bridge"; C().wave_mode = 5; C().view_fp = fp
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	sc = current_scene; pl = sc.player; nav = sc.get_world_3d().navigation_map
	print("loadout in match ", C().loadout)
	for n in sc.find_children("*", "WaveManager", true, false): n.process_mode = Node.PROCESS_MODE_DISABLED
	for u in sc.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	for z in sc.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	pl.global_position = Vector3(-2, 0.25, 11); pl.aim_yaw = 0.0; pl.aim_pitch = -4.0
	await _frames(20)
	var tag := "fp" if fp else "tp"
	var only := OS.get_environment("ONLY")
	for t in [["minigun", 0, 7.0, 90, -4.0], ["chainsaw", 2, 1.6, 60, -4.0], ["cryo", 0, 5.0, 120, -6.0], ["glauncher", 0, 9.0, 80, -3.0]]:
		var id: String = t[0]
		if only != "" and only != id: continue
		C().set_loadout(int(t[1]), id); pl._ammo[id] = pl._mag_of(id); pl._equip(int(t[1]), true)
		await _frames(20)
		_pack(5, float(t[2]), 3.0 if id == "cryo" else 1.0)
		for z in zs: z.set_physics_process(id != "chainsaw" or true)
		await _frames(10)
		pl.aim_yaw = 0.0; pl.aim_pitch = float(t[4])
		var shot_at := int(t[3]) / 2 if id != "glauncher" else 34
		var frozen_max := [0]
		await _frames(int(t[3]), func(i):
			_aim_pack()
			if id == "glauncher": C().fire_held = i % 30 < 5
			else: C().fire_held = true
			var fz := 0
			for z in zs: if is_instance_valid(z) and z._frozen_t > 0.0: fz += 1
			frozen_max[0] = maxi(frozen_max[0], fz)
			if id == "cryo" and i % 20 == 0: print("  cryo chill ", zs.map(func(z): return snappedf(z._chill, 0.01) if is_instance_valid(z) else -1.0), " ammo ", pl._ammo.get(id))
			if id == "glauncher" and i % 10 == 0: print("  gl ammo ", pl._ammo.get(id), " cd ", pl._fire_cd, " held ", C().fire_held)
			if i == shot_at: _shot("%s_%s" % [id, tag]))
		C().fire_held = false
		print("SAWSND ", pl._saw_snd.playing if pl._saw_snd else "none", " thr ", snappedf(pl._saw_thr, 0.01), " pitch ", snappedf(pl._saw_snd.pitch_scale, 0.01) if pl._saw_snd else 0, " idle playing ", pl._saw_idle.playing if pl._saw_idle else "none"); print("RESULT ", id, " lv", Profile.wlevel(id), ": dead ", _dead(), "/5, frozen max ", frozen_max[0], ", ammo ", pl._ammo.get(id, "-"), " spin ", pl._spin)
		await _frames(40)
	quit()
