extends SceneTree
## 작살총 6연발: survival on the bridge, hold fire 3 s at a line of zombies -> rounds fired, harpoons, damage; reload;
## shop card (the upgrade lines)  -> /tmp/nw/ha_*.png
func _initialize() -> void: _run()
func _zs() -> Array: return current_scene.get_tree().get_nodes_in_group("zombie")
func _run() -> void:
	await process_frame
	root.size = Vector2i(1600, 738)
	var C = root.get_node("Controls"); var P = load("res://profile.gd"); P.equip("fin_none"); P.equip("wfx_none")
	load("res://missions.gd").earn(3000); P.buy("zw_harpoon")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var sh = load("res://shop_screen.gd").new(); current_scene.add_child(sh)
	for i in 10: await process_frame
	sh._cat = "zweapon"; sh._sel = "zw_harpoon"; sh._refresh()
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nw/ha_shop.png")
	sh.queue_free()
	C.reset(); C.sel_map = "bridge"; C.wave_mode = 5; C.view_fp = false
	C.set_zmode(true)
	C.loadout = ["harpoon", "pistol", "knife"]
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	for w in sc.find_children("*", "WaveManager", true, false): w.process_mode = Node.PROCESS_MODE_DISABLED
	for u in sc.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	for z in _zs(): z.queue_free()
	await process_frame
	var mgr = sc.find_children("*", "WaveManager", true, false)[0]; mgr._wave = 0
	for k in 5: mgr._spawn_one()
	pl.global_position = Vector3(-2, 0.25, 17); pl.aim_yaw = 0.0; pl.rotation.y = 0.0; pl.aim_pitch = -2.0
	C.loadout[0] = "harpoon"; pl._ammo["harpoon"] = pl._mag_of("harpoon"); pl._equip(0, true)
	for i in 20: await physics_frame
	var fwd := Vector3(0, 0, -1); var i2 := 0
	for z in _zs():
		z.player = null; z._warmup = 99.0; z.hp = 2000.0
		z.global_position = pl.global_position + fwd * (6.0 + 1.3 * i2) + Vector3(randf_range(-0.6, 0.6), 0, 0); i2 += 1
	pl.invuln_t = 999.0
	var a0 := int(pl._ammo["harpoon"])
	C.fire_held = true
	for i in 60: await physics_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nw/ha_tp_auto.png")
	for i in 120: await physics_frame
	C.fire_held = false
	print("HARPOON mag ", a0, " fired in 3 s ", a0 - int(pl._ammo["harpoon"]), " harpoons ", sc.find_children("*", "Harpoon", true, false).size(), " reloading ", pl._reload_t > 0.0)
	print("HARPOON zombie damage ", _zs().map(func(z): return 2000 - int(z.hp)))
	for i in 200: await physics_frame
	print("HARPOON after reload ammo ", pl._ammo["harpoon"])
	C.view_fp = true
	for i in 20: await process_frame
	C.fire_held = true
	for i in 25: await physics_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nw/ha_fp_auto.png")
	C.fire_held = false
	C.view_fp = false
	quit()
