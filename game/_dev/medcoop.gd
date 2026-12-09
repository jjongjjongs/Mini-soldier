extends SceneTree
## 메디 펄스 in co-op. Two instances: `-- host <out>` and `-- client <out>` (host: + 2 AI mates).
##  1. the client pulses next to the host and an AI -> host's hp and the AI's hp go up (event over the network)
##  2. the host pulses -> the client's own hp goes up on the client
##  3. AI: two hurt mates nearby -> an AI pulses on its own
##  4. Lv5: an AI is downed next to the host -> the host's pulse gets it up
var role := "host"
var out := "/tmp/mc"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, role, n])
func _wait(n: int) -> void:
	for i in n: await physics_frame
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	role = a[0]; if a.size() > 1: out = a[1]
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls"); var P = load("res://profile.gd"); var M = load("res://missions.gd")
	M.earn(5000); P.buy("zw_medic")
	P._d["wlv"] = {"medic": 5 if role == "host" else 0}; Weapons._lv_cache.clear()
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = false; C.zloadout = ["m4", "medic", "knife"]; C.loadout = ["m4", "medic", "knife"]
	if role == "host":
		Net.host_room(); Net.set_opt("mode", "coop"); Net.set_opt("map", "reststop"); Net.set_opt("waves", 5)
		Net.add_bot(0); Net.add_bot(0)
		var t := 0
		while not (Net.lobby.size() >= 2 and Net.all_ready()) and t < 1800: await process_frame; t += 1
		Net.start_match()
	else:
		for i in 60: await process_frame
		Net.join("127.0.0.1")
		var t := 0
		while Net.lobby.size() < 2 and t < 900: await process_frame; t += 1
		Net.set_ready(true)
	var t2 := 0
	while not (current_scene and current_scene.name == "Main") and t2 < 900: await process_frame; t2 += 1
	await _wait(120)
	var sc = current_scene; var pl = sc.player; var G = Net.game
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	C.shop_open = false
	for n in sc.find_children("*", "WaveManager", true, false): n.process_mode = Node.PROCESS_MODE_DISABLED
	for z in sc.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	pl._equip(1, true)
	pl.invuln_t = 0.0
	var base := Vector3(0, 0, 0)
	# everyone to fixed spots near the host's spawn (the host sends its spawn as the first p_state; use own spawn on both)
	if role == "host":
		base = pl.global_position
		var k := 0
		for aid in G.ais:
			var cb: CoopBot = G.ais[aid]; cb.process_mode = Node.PROCESS_MODE_DISABLED
			cb.global_position = base + Vector3(1.5 + k * 1.2, 0, 1.0); k += 1
	await _wait(30)
	# ---- step 1: the client pulses next to the host
	if role == "host":
		C.hp = 40
		for aid in G.ais: G.ais[aid].hp = 30
		print("HOST step1 before: my hp ", C.hp, " ais ", G.ais.values().map(func(c): return c.hp))
	else:
		var hp_rp = G.puppets.get(1)
		if hp_rp: pl.global_position = hp_rp.global_position + Vector3(-1.2, 0, 0)
	await _wait(60)
	if role == "client":
		C.fire_held = true; await _wait(3); C.fire_held = false
		print("CLIENT pulsed, charges ", C.ammo)
	await _wait(20)
	await _shot("step1")
	await _wait(40)
	if role == "host":
		print("HOST step1 after: my hp ", C.hp, " (40 + 35)  ais ", G.ais.values().map(func(c): return c.hp), " (30 + 35)")
	# ---- step 2: the host pulses, the client gets it
	if role == "client": C.hp = 30
	await _wait(60)
	if role == "host":
		var crp = G.puppets.values().filter(func(p): return p.peer > 0)
		print("HOST sees client at dist ", crp[0].global_position.distance_to(pl.global_position) if crp.size() else -1.0)
		C.fire_held = true; await _wait(3); C.fire_held = false
	await _wait(60)
	if role == "client": print("CLIENT step2: my hp ", C.hp, " (30 + 60 at host Lv5)")
	await _shot("step2")
	# ---- step 3: AI pulses on its own (two hurt nearby)
	if role == "host":
		for aid in G.ais:
			var cb: CoopBot = G.ais[aid]; cb.hp = 45; cb.process_mode = Node.PROCESS_MODE_INHERIT
			print("AI ", aid, " medic lv ", cb.med_lv, " charges ", cb.med_n)
		C.hp = 50
		await _wait(90)
		print("HOST step3: ais ", G.ais.values().map(func(c): return [c.hp, c.med_n]), " my hp ", C.hp)
		for aid in G.ais: G.ais[aid].process_mode = Node.PROCESS_MODE_DISABLED
	else:
		await _wait(90)
		print("CLIENT step3: my hp ", C.hp)
	# ---- step 4: Lv5 revive (host)
	if role == "host":
		var cb: CoopBot = G.ais.values()[0]
		cb.global_position = pl.global_position + Vector3(1.0, 0, 1.0)
		cb.process_mode = Node.PROCESS_MODE_INHERIT; cb.take_damage(999); cb.process_mode = Node.PROCESS_MODE_DISABLED
		print("HOST step4: AI downed ", cb.downed)
		pl._ammo["medic"] = 4; pl._sync_hud(); pl._fire_cd = 0.0
		C.fire_held = true; await _wait(3); C.fire_held = false
		await _wait(20)
		await _shot("step4")
		print("HOST step4: AI downed ", cb.downed, " alive ", cb.alive, " hp ", cb.hp)
	else:
		await _wait(25)
	await _wait(60)
	print(role.to_upper(), " MEDCOOP done")
	quit()
