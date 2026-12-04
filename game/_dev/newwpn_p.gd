extends SceneTree
## real path, PvP side: team deathmatch sortie -> loadout picks the new guns + 섬광/연막 -> match:
## one pull of BR-3 = 3 rounds, flash blinds a bot (and whites the screen), smoke hides player <-> bot,
## every new gun + machete in 3rd / 1st person  -> /tmp/nw/p_*.png
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nw/p_%s.png" % n)
func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/nw")
	root.size = Vector2i(1600, 738)
	var C = root.get_node("Controls"); var FX = root.get_node("Fx")
	var P = load("res://profile.gd"); P.equip("fin_none"); P.equip("wfx_none")      # plain guns for the review
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var so = load("res://sortie.gd").new().setup("팀 데스매치", "최대 6 vs 6 · 봇", "res://TeamDeathmatch.tscn", "team")
	current_scene.add_child(so)
	for i in 10: await process_frame
	var lo = load("res://loadout.gd").new(); so.add_child(lo)
	for i in 10: await process_frame
	lo._tab = 0; lo._pick = "burst"; lo._refresh(); lo._equip_btn.pressed.emit()
	await _shot("loadout_burst")
	lo._tab = 1; lo._pick = "hpistol"; lo._refresh(); lo._equip_btn.pressed.emit()
	lo._tab = 2; lo._pick = "machete"; lo._refresh(); lo._equip_btn.pressed.emit()
	await _shot("loadout_machete")
	lo._tab = 3; lo._pick = "nade:flash"; lo._refresh(); lo._equip_btn.pressed.emit()
	await _shot("loadout_toss")
	print("PVP loadout ", C.loadout, " nade ", C.nade_kind())
	lo.queue_free(); C.view_fp = false
	so._launch()
	for i in 90: await process_frame
	var sc = current_scene; var pl = sc.player
	pl.invuln_t = 999.0
	var bots: Array = sc.get_tree().get_nodes_in_group("bots").filter(func(b): return b.team != pl.team)
	print("BOTS enemy ", bots.size(), " holding ", C.weapon_id)
	# burst: one tap
	var a0 := int(pl._ammo.get("burst", 0))
	C.fire_held = true; await physics_frame; await physics_frame; C.fire_held = false
	for k in 40: await physics_frame
	print("BURST one tap fired ", a0 - int(pl._ammo.get("burst", 0)))
	await _shot("tp_burst")
	# a bot 7 m ahead, looking at us
	var b = bots[0]
	for o in bots: if o != b: o.global_position += Vector3(0, -200, 0); o.set_physics_process(false)
	var fwd: Vector3 = -pl.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
	b.global_position = pl.global_position + fwd * 7.0
	b.look_at(pl.global_position, Vector3.UP); b.rotation.x = 0; b.rotation.z = 0
	for k in 20: await physics_frame
	print("BOT sees player before ", b._sees(pl))
	# flash: thrown the real way at the bot's feet direction
	C.grenades = 2; C.request_throw()
	for k in 40: await physics_frame
	var g := sc.find_children("*", "Grenade", true, false)
	print("FLASH in air ", g.size(), " kind ", g[0].kind if g.size() else "-")
	for k in 70: await physics_frame
	print("FLASH bot blind ", snappedf(b._blind_t, 0.01), " sees ", b._sees(pl), " screen white ", snappedf(FX._flash.color.a, 0.01))
	await _shot("flash_white")
	for k in 200: await physics_frame
	print("FLASH after 3.5 s blind ", snappedf(b._blind_t, 0.01), " sees ", b._sees(pl))
	# smoke between us
	C.pnade = "smoke"; C.grenades = 2; C.request_throw()
	for k in 240: await physics_frame
	print("SMOKE clouds ", Grenade.smokes.size(), " bot sees player ", b._sees(pl), " blocks ", Grenade.smoke_blocks(pl.global_position + Vector3(0, 1, 0), b.global_position + Vector3(0, 1, 0)))
	await _shot("smoke_tp")
	C.view_fp = true
	for k in 20: await process_frame
	await _shot("smoke_fp")
	for s in Grenade.smokes: s[2] = 0.0
	b.global_position += Vector3(0, -200, 0)
	for k in 30: await process_frame
	# every new gun, 1st and 3rd person
	for id in ["burst", "smg", "dmr", "mpistol", "hpistol", "machete"]:
		var slot := int(Weapons.get_w(id)["slot"])
		C.loadout[slot] = id; pl._ammo[id] = pl._mag_of(id); pl._equip(slot, true)
		for v in [true, false]:
			C.view_fp = v
			for k in 30: await process_frame
			await _shot("%s_%s" % [id, "fp" if v else "tp"])
	# machete swing frames, 3rd person
	C.view_fp = false
	for k in 10: await process_frame
	C.fire_held = true; await physics_frame; C.fire_held = false
	for k in 6:
		for j in 3: await process_frame
		await _shot("machete_swing_%d" % k)
	C.loadout = ["m4", "pistol", "knife"]; C.pnade = "frag"; C.save_settings()
	print("NEWWPN_P done")
	quit()
