extends SceneTree
## 메디 펄스 real path (solo): buy in the shop -> survival sortie -> loadout 보조 = medic -> match (third person):
## hurt, zombies close -> press fire -> healed, charge used, zombies shoved; recharge; first person; Lv4 / Lv5 looks.
## usage: godot ... -s _dev/medic.gd -- <outdir>
var out := "/tmp/med"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
func _zs() -> Array: return current_scene.get_tree().get_nodes_in_group("zombie")
func _press(C) -> void:
	C.fire_held = true
	for k in 3: await physics_frame
	C.fire_held = false
func _run() -> void:
	if OS.get_cmdline_user_args().size() > 0: out = OS.get_cmdline_user_args()[0]
	await process_frame
	DirAccess.make_dir_recursive_absolute(out)
	var C = root.get_node("Controls"); var M = load("res://missions.gd"); var P = load("res://profile.gd")
	M.earn(20000)
	print("BUY zw_medic ", P.buy("zw_medic") or P.owns("zw_medic"))
	for lv in 5: print("UPG L%d->%d %s" % [lv, lv + 1, Weapons.upg_lines("medic", lv)])
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var sh = load("res://shop_screen.gd").new(); current_scene.add_child(sh)
	for i in 10: await process_frame
	sh._cat = "zweapon"; sh._sel = "zw_medic"; sh._refresh()
	await _shot("shop_medic")
	sh.queue_free()
	var so = load("res://sortie.gd").new().setup("웨이브 서바이벌", "PvE · 좀비 방어", "res://Main.tscn", "survival")
	current_scene.add_child(so)
	for i in 10: await process_frame
	var lo = load("res://loadout.gd").new(); so.add_child(lo)
	for i in 10: await process_frame
	lo._tab = 1; lo._pick = "medic"; lo._refresh(); lo._equip_btn.pressed.emit()
	await _shot("loadout_medic")
	print("LOADOUT ", C.loadout)
	lo.queue_free(); C.sel_map = "reststop"; C.view_fp = "fp" in OS.get_cmdline_user_args()
	so._launch()
	for i in 60: await process_frame
	var pl = current_scene.player
	for w in current_scene.find_children("*", "WaveManager", true, false): w.process_mode = Node.PROCESS_MODE_DISABLED
	C.prep_left = -1.0
	for u in current_scene.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	C.shop_open = false
	for z in _zs(): z.queue_free()
	await process_frame
	var mgr = current_scene.find_children("*", "WaveManager", true, false)[0]
	mgr._wave = 0
	for k in 3: mgr._spawn_one()
	await process_frame
	pl._equip(1, true)                               # 보조 = 메디 펄스 (as the slot chip would)
	for k in 20: await physics_frame
	print("HOLDING ", C.weapon_id, " ammo ", C.ammo, "/", C.ammo_max)
	var fwd: Vector3 = -pl.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized(); var rt := fwd.cross(Vector3.UP)
	var i := 0
	for z in _zs():                                   # three zombies close in front
		z.player = null; z._warmup = 99.0; z.hp = 400.0
		z.global_position = pl.global_position + fwd * 2.2 + rt * (i - 1) * 1.3; i += 1
	for k in 3: await physics_frame
	var zp0 := _zs().map(func(z): return snappedf(z.global_position.distance_to(pl.global_position), 0.01))
	C.hp = 40; pl.invuln_t = 0.0
	await _shot("before")
	Engine.time_scale = 0.15                         # (software GL here draws ~10 fps: slow time so the shots catch the pulse)
	await _press(C)
	for k in 10: await process_frame
	var F = root.get_node("Fx"); print("FX heal_t ", snappedf(F._heal_t, 0.01), " label ", F._heal_lbl.visible, " ", F._heal_lbl.text, " pulses ", current_scene.find_children("*", "MediPulse", true, false).size())
	await _shot("pulse")
	Engine.time_scale = 1.0
	for k in 30: await physics_frame
	var zp1 := _zs().map(func(z): return snappedf(z.global_position.distance_to(pl.global_position), 0.01))
	print("HEAL hp ", C.hp, " (40 + 35 = 75)  charges ", C.ammo, "/", C.ammo_max, "  medic_left ", snappedf(C.medic_left, 0.1))
	print("PUSH zombie dist before ", zp0, " after ", zp1)
	print("ZOMBIE hp ", _zs().map(func(z): return z.hp))
	await _shot("after")
	await _press(C); for k in 60: await physics_frame
	await _press(C); for k in 60: await physics_frame
	print("3 used: charges ", C.ammo, " fire again with 0 ->")
	await _press(C); for k in 30: await physics_frame
	print("   charges ", C.ammo, " reloading ", C.reloading, " hp ", C.hp)
	await _shot("empty")
	pl._med_t = 14.9
	for k in 20: await physics_frame
	print("RECHARGE after 15 s: charges ", C.ammo)
	# guard (Lv3): 20% less damage just after a heal
	P._d["wlv"]["medic"] = 3; Weapons._lv_cache.clear()
	C.hp = 50; pl.invuln_t = 0.0
	await _press(C); for k in 5: await physics_frame
	var h0: int = C.hp; pl.hit(20); print("GUARD Lv3: hp ", h0, " - 20 hit -> ", C.hp, " (expect -16)")
	# looks: Lv4 (4 capsules), Lv5 (gold)
	for lv in [4, 5]:
		P._d["wlv"]["medic"] = lv; Weapons._lv_cache.clear()
		pl._equip(0, true); for k in 3: await physics_frame
		pl._equip(1, true); for k in 20: await physics_frame
		pl._ammo["medic"] = 3; pl._sync_hud()
		var cam := Camera3D.new(); current_scene.add_child(cam)
		var g: Node3D = pl._soldier._wmodel
		var gp := g.global_position
		cam.global_position = gp + pl.global_transform.basis.x * 0.55 + Vector3(0, 0.12, 0) - pl.global_transform.basis.z * 0.1; cam.look_at(gp); cam.current = true; cam.fov = 40
		await _shot("model_lv%d" % lv)
		cam.queue_free()
		print("Lv%d mag %d" % [lv, int(Weapons.get_w("medic")["mag"])])
	await _shot("hud_lv5")
	print("MEDIC done")
	quit()
