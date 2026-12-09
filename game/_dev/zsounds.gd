extends SceneTree
## Zombie / boss sounds real path: sortie -> survival match (third person) -> a few ordinary zombies chase and hit
## the (invulnerable) player, then each boss in turn fights for a while and is killed by rifle fire.
## Prints every 3D sound that started (Sfx.heard) per phase, and the most zombie voices playing at once.
## usage: godot ... -s _dev/zsounds.gd -- <outdir>
var out := "/tmp/zs"
func _initialize() -> void: _run()
func _counts(a: Array) -> String:
	var c := {}
	for n in a: c[n] = int(c.get(n, 0)) + 1
	var ks := c.keys(); ks.sort()
	return ", ".join(ks.map(func(k): return "%s x%d" % [k, c[k]]))
func _run() -> void:
	if OS.get_cmdline_user_args().size() > 0: out = OS.get_cmdline_user_args()[0]
	await process_frame
	DirAccess.make_dir_recursive_absolute(out)
	var C = root.get_node("Controls"); var S = root.get_node("Sfx")
	print("LOADED ", S.FILES.filter(func(n): return S._bank.has(n)).size(), "/", S.FILES.size(), "  flame loop ", S._bank["fi_flame"].loop_mode)
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var so = load("res://sortie.gd").new().setup("웨이브 서바이벌", "PvE · 좀비 방어", "res://Main.tscn", "survival")
	current_scene.add_child(so)
	for i in 10: await process_frame
	C.sel_map = "reststop"; C.view_fp = false
	so._launch()
	for i in 60: await process_frame
	var pl = current_scene.player
	var mgr = current_scene.find_children("*", "WaveManager", true, false)[0]
	mgr.process_mode = Node.PROCESS_MODE_DISABLED
	for u in current_scene.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	C.prep_left = -1.0; C.shop_open = false
	for z in current_scene.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	await process_frame
	S.log_on = true
	# --- ordinary zombies: 12 come at the player from ~25 m
	mgr._wave = 0
	for k in 12: mgr._spawn_one()
	var fwd: Vector3 = -pl.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
	var i := 0
	for z in current_scene.get_tree().get_nodes_in_group("zombie"):
		z.global_position = pl.global_position + fwd.rotated(Vector3.UP, (i - 6) * 0.12) * (18.0 + i % 3 * 3.0) + Vector3(0, 0.3, 0); i += 1
	var most := 0
	for f in 60 * 14:
		pl.invuln_t = 1.0; C.hp = 100
		var live: int = (S._slot.get("voice", []) as Array).filter(func(q): return is_instance_valid(q)).size()
		most = maxi(most, live)
		if f == 60 * 8: root.get_viewport().get_texture().get_image().save_png(out + "/horde.png")
		await physics_frame
	print("ZOMBIES: ", _counts(S.heard)); print("   most zombie voices at once: ", most)
	# kill them with gunfire -> hurt + die
	S.heard.clear()
	for z in current_scene.get_tree().get_nodes_in_group("zombie"):
		for k in 4: if is_instance_valid(z) and not z._dead: z.hit(20, false, pl)
		await physics_frame
	for f in 30: await physics_frame
	print("ZOMBIES shot: ", _counts(S.heard))
	# --- bosses
	for id in ["brute", "fire", "armor", "scream"]:
		for z in current_scene.get_tree().get_nodes_in_group("zombie"): z.queue_free()
		await physics_frame
		S.heard.clear()
		mgr._bag = [id]; mgr._wave = 4; mgr._spawn_boss()
		var b = current_scene.get_tree().get_nodes_in_group("boss")[0]
		b.global_position = pl.global_position + fwd * 9.0 + Vector3(0, 0.3, 0)
		for f in 60 * 22:
			pl.invuln_t = 1.0; C.hp = 100
			if f == 60 * 6 and id == "brute": pl.global_position += Vector3(0, 0, 0)
			if id == "fire" and f % 300 == 299: b.hit(400, false, pl)     # (from the front: no tanks) ...
			await physics_frame
		if id == "fire": b._blow_tanks()
		for f in 30: await physics_frame
		b.hit(999999, false, pl)
		for f in 120: await physics_frame
		print("BOSS %-6s: %s" % [id, _counts(S.heard)])
	quit()
