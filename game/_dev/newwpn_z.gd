extends SceneTree
## real path, zombie side: buy harpoon / turret / claymore in the shop -> survival sortie -> loadout (primary + 투척)
## -> match: harpoon pierces a line of zombies, a thrown turret deploys and shoots, a claymore goes off  -> /tmp/nw/z_*.png
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nw/z_%s.png" % n)
func _zs() -> Array: return current_scene.get_tree().get_nodes_in_group("zombie")
func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/nw")
	root.size = Vector2i(1600, 738)
	var C = root.get_node("Controls"); var M = load("res://missions.gd"); var P = load("res://profile.gd")
	M.earn(9000)
	for id in ["zw_harpoon", "zt_turret", "zt_claymore"]: print("BUY ", id, " ", P.buy(id) or P.owns(id))
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var sh = load("res://shop_screen.gd").new(); current_scene.add_child(sh)
	for i in 10: await process_frame
	sh._cat = "ztoss"; sh._sel = "zt_turret"; sh._refresh()
	await _shot("shop_turret")
	sh._cat = "zweapon"; sh._sel = "zw_harpoon"; sh._refresh()
	await _shot("shop_harpoon")
	sh.queue_free()
	var so = load("res://sortie.gd").new().setup("웨이브 서바이벌", "PvE · 좀비 방어", "res://Main.tscn", "survival")
	current_scene.add_child(so)
	for i in 10: await process_frame
	var lo = load("res://loadout.gd").new(); so.add_child(lo)
	for i in 10: await process_frame
	lo._tab = 0; lo._pick = "harpoon"; lo._refresh(); lo._equip_btn.pressed.emit()
	await _shot("loadout_harpoon")
	lo._tab = 3; lo._pick = "nade:turret"; lo._refresh(); lo._equip_btn.pressed.emit()
	await _shot("loadout_toss")
	print("NADE KIND ", C.nade_kind())
	lo.queue_free(); C.sel_map = "bridge"; C.view_fp = false
	so._launch()
	for i in 60: await process_frame
	var pl = current_scene.player
	for w in current_scene.find_children("*", "WaveManager", true, false): w.process_mode = Node.PROCESS_MODE_DISABLED
	C.prep_left = -1.0
	for u in current_scene.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	for z in _zs(): z.queue_free()
	await process_frame
	var mgr = current_scene.find_children("*", "WaveManager", true, false)[0]
	mgr._wave = 0
	for k in 4: mgr._spawn_one()
	await process_frame
	pl.global_position = Vector3(-2, 0.25, 17); pl.aim_yaw = 0.0; pl.rotation.y = 0.0; pl.aim_pitch = 0.0
	for k in 10: await physics_frame
	var fwd: Vector3 = -pl.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
	var i := 0
	for z in _zs():                               # a line of 4 in front
		z.player = null; z._warmup = 99.0; z.hp = 400.0
		z.global_position = pl.global_position + fwd * (5.0 + 1.2 * i); i += 1
	pl.invuln_t = 999.0
	print("HOLDING ", C.weapon_id)
	await _shot("tp_harpoon")
	var hp0 := _zs().map(func(z): return z.hp)
	pl.aim_pitch = -2.0
	pl._shoot(Weapons.get_w("harpoon"))
	for k in 5: await process_frame
	await _shot("tp_harpoon_fly")
	for k in 40: await process_frame
	print("HARPOON hp before ", hp0, " after ", _zs().map(func(z): return z.hp))
	await _shot("tp_harpoon_stuck")
	C.view_fp = true
	for k in 20: await process_frame
	await _shot("fp_harpoon")
	C.view_fp = false
	# turret: thrown the real way (button -> throw)
	for z in _zs(): z.hp = 2000.0; z.global_position = pl.global_position + fwd * 9.0 + fwd.cross(Vector3.UP) * randf_range(-1.5, 1.5)
	C.grenades = 2
	C.request_throw()
	for k in 90: await process_frame
	var dv := current_scene.find_children("*", "Deployable", true, false)
	print("TURRET deployed ", dv.size(), " at ", dv[0].global_position if dv.size() else "", " player ", pl.global_position, " zs ", _zs().map(func(z): return z.global_position))
	for k in 60: await process_frame
	await _shot("turret_fire")
	print("TURRET hp now ", _zs().map(func(z): return z.hp))
	if dv.size() > 0:                             # a close look at it
		var cam := Camera3D.new(); current_scene.add_child(cam)
		var tp: Vector3 = dv[0].global_position
		cam.global_position = tp + Vector3(1.6, 1.0, 1.6); cam.look_at(tp + Vector3(0, 0.4, 0)); cam.current = true
		await _shot("turret_close")
		cam.queue_free()
	for k in 30: await process_frame
	# claymore
	for d in current_scene.find_children("*", "Deployable", true, false): d.queue_free()
	C.znade = "claymore"
	for z in _zs(): z.global_position = pl.global_position + fwd * 30.0; z.hp = 400.0
	C.grenades = 2; C.request_throw()
	for k in 120: await process_frame
	dv = current_scene.find_children("*", "Deployable", true, false)
	print("CLAYMORE planted ", dv.size(), " armed ", dv[0]._armed if dv.size() else "-")
	if dv.size() > 0:
		var cam2 := Camera3D.new(); current_scene.add_child(cam2)
		var cp: Vector3 = dv[0].global_position
		cam2.global_position = cp + Vector3(0.9, 0.6, 0.9); cam2.look_at(cp + Vector3(0, 0.12, 0)); cam2.current = true
		await _shot("claymore_close")
		cam2.queue_free()
		var cf: Vector3 = -dv[0].global_transform.basis.z
		var zl := _zs()
		zl[0].global_position = cp + cf * 2.5
		zl[1].global_position = cp + cf * 4.5
		zl[2].global_position = cp - cf * 3.0          # behind: safe
		for z in zl.slice(0, 3):                        # stand them on the real floor
			var rq := PhysicsRayQueryParameters3D.create(z.global_position + Vector3(0, 3, 0), z.global_position + Vector3(0, -3, 0)); rq.exclude = [z.get_rid()]
			var hh = z.get_world_3d().direct_space_state.intersect_ray(rq)
			if hh: z.global_position = hh["position"]
		for k in 3: await physics_frame
		print("CLAY at ", cp, " zs ", zl.map(func(z): return z.global_position), " gone ", dv[0]._gone if is_instance_valid(dv[0]) else "freed")
		await _shot("claymore_boom")
		for k in 10: await process_frame
		print("CLAYMORE hp (front 2.5m, front 4.5m, behind) ", zl[0].hp, " ", zl[1].hp, " ", zl[2].hp)
	print("NEWWPN_Z done")
	quit()
