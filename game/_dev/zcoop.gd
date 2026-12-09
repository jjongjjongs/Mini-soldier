extends SceneTree
## Zombie / boss sounds in co-op. Two instances: `-- host <out>` and `-- client <out>`.
## The host spawns a few zombies and then each boss near both players; both print which 3D sounds started
## (the client hears its mirrored NetZombies: groans / feet / attacks / deaths locally, boss attacks sent by the host).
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
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = false; C.zloadout = ["m4", "medic", "knife"]; C.loadout = ["m4", "medic", "knife"]
	if role == "host":
		Net.host_room(); Net.set_opt("mode", "coop"); Net.set_opt("map", "reststop"); Net.set_opt("waves", 5)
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
	var S = root.get_node("Sfx"); S.log_on = true
	for k in 30:
		pl.invuln_t = 1.0; C.hp = 100
		await _wait(1)
	var mgrs = sc.find_children("*", "WaveManager", true, false)
	var mgr = mgrs[0] if mgrs.size() else null
	var base: Vector3 = pl.global_position
	S.heard.clear()
	if role == "host":
		mgr._wave = 0
		for k in 6: mgr._spawn_one()
		await _wait(2)
		var i := 0
		for z in sc.get_tree().get_nodes_in_group("zombie"):
			z.global_position = base + Vector3(10.0 + i, 0.3, 6.0 - i * 2.0); i += 1
	for k in 60 * 10:
		pl.invuln_t = 1.0; C.hp = 100
		await _wait(1)
	if role == "host":
		for z in sc.get_tree().get_nodes_in_group("zombie"): if not z._dead: z.hit(9999, false, pl)
	await _wait(90)
	print(role.to_upper(), " ZOMBIES: ", _counts(S.heard))
	for id in ["brute", "fire", "armor", "scream"]:
		S.heard.clear()
		if role == "host":
			mgr._bag = [id]; mgr._wave = 4; mgr._spawn_boss()
			var b = sc.get_tree().get_nodes_in_group("boss")[0]
			b.global_position = base + Vector3(8.0, 0.3, 0.0)
		for k in 60 * 14:
			pl.invuln_t = 1.0; C.hp = 100
			await _wait(1)
		if role == "host":
			for b in sc.get_tree().get_nodes_in_group("boss"): b.hit(9999999, false, pl)
			for z in sc.get_tree().get_nodes_in_group("zombie"): if not z._dead: z.hit(9999, false, pl)
		await _wait(150)
		print(role.to_upper(), " BOSS ", id, ": ", _counts(S.heard))
	print(role.to_upper(), " ZCOOP done")
	quit()
func _counts(a: Array) -> String:
	var c := {}
	for n in a: c[n] = int(c.get(n, 0)) + 1
	var ks := c.keys(); ks.sort()
	return ", ".join(ks.map(func(k): return "%s x%d" % [k, c[k]]))
