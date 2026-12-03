extends SceneTree
## 제작 · 맵 좀비 서바이벌, real path: place 좀비 출현 / 생존자 시작 with the editor's cards, the check flags a walled-in
## 출현, save, the 웨이브 서바이벌 sortie lists the map, play it: zombies come out of the circles and reach the player,
## also up a ladder onto a container and up onto a 1.2 m crate (auto ledge links)
var me: Control
var C
func _initialize() -> void: _run()
func shot(n: String, w := 8) -> void:
	for i in w: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/zc/%s.png" % n)
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	var hub: Node = load("res://workshop_screen.gd").new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", "")
	for i in 20: await process_frame
	for c in hub.get_children(): if c.has_method("_gz_geo"): me = c
	# a box of 4 walls (closed) round (18, 18): a 좀비 출현 in there cannot get out
	for w in [[18, 15.9, 0], [18, 20.1, 0], [15.9, 18, 90], [20.1, 18, 90]]:
		me._target = Vector3(w[0], 0, w[1]); me.add_obj("wall_brick"); me._d["objs"][me._sel][4] = float(w[2]); me._refresh_obj(me._sel)
	me._target = Vector3(-10, 0, 10); me.add_obj("container")
	me._target = Vector3(-10, 0, 7.9); me.add_obj("ladder"); var li: int = me._sel
	me._setv(12, 2.6, true); me._d["objs"][li][4] = 180.0; me._refresh_obj(li, true)
	me._target = Vector3(6, 0, 8); me.add_obj("crate")
	me._sel = -1; me._update_sel()
	me._target = Vector3(0, 0, 0); me._dist = 46; me._yaw = 0.5; me._pitch = -0.9; me._place_cam()
	var gi: int = me._cat_ids.find("게임"); me._cat_box.picked.emit(gi)
	for i in 6: await process_frame
	print("CARDS 게임 ", me._card_ids)
	var tap := func(w: Vector3) -> void:
		var sp: Vector2 = me._cam.unproject_position(w) * me.size / Vector2(me._vp.size); me._press(sp, true); me._press(sp, false)
	for it in [["sp_zombie", Vector3(-18, 0, -18)], ["sp_zombie", Vector3(18, 0, -18)], ["sp_zombie", Vector3(18, 0, 18)], ["sp_survivor", Vector3(0, 0, 6)]]:
		me._card_pick(me._card_ids.find(it[0])); tap.call(it[1])
		if me._arm != "": me._card_pick(me._card_ids.find(it[0]))
	var zs: Array = (me._d["objs"] as Array).filter(func(o): return String(o[0]) in ["sp_zombie", "sp_survivor"])
	print("PLACED ", zs.map(func(o): return [o[0], Vector3(o[1], o[2], o[3]).snapped(Vector3.ONE)]))
	# second 출현: boss as well, from wave 3, wide
	var z2 := -1
	for i in (me._d["objs"] as Array).size(): if String(me._d["objs"][i][0]) == "sp_zombie" and float(me._d["objs"][i][1]) > 10 and float(me._d["objs"][i][3]) < 0: z2 = i
	me._sel = z2; me._update_sel(); me._right_open = true; me._layout(); me._panel_right()
	me._setv(8, 1, true); me._setv(12, 3, true); me._setv(5, 2.0, true)
	print("Z2 settings what ", me._d["objs"][z2][8], " from wave ", me._d["objs"][z2][12], " scale ", me._d["objs"][z2][5])
	await shot("1settings")
	var r: Dictionary = me.check()
	print("CHECK ok ", r["ok"], " bad ", r["bad"], " label: ", me._check_lbl.text if is_instance_valid(me._check_lbl) else "")
	print("MODES ", me._mode_lines().map(func(m): return [m[0], m[1], m[2]]))
	# remove the walled-in one, check again
	for i in range((me._d["objs"] as Array).size() - 1, -1, -1):
		if String(me._d["objs"][i][0]) == "sp_zombie" and float(me._d["objs"][i][1]) > 10 and float(me._d["objs"][i][3]) > 10: me._sel = i; me._del()
	r = me.check()
	print("CHECK2 ok ", r["ok"], " label: ", me._check_lbl.text if is_instance_valid(me._check_lbl) else "")
	me._sel = -1; me._update_sel()
	await shot("2editor")
	var wid: String = me._save()
	# sortie
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	var so: Node = load("res://sortie.gd").new().setup("웨이브 서바이벌", "PvE", "res://Main.tscn", "survival")
	current_scene.add_child(so)
	for i in 10: await process_frame
	print("SORTIE survival maps ", so._maps().map(func(m): return m["name"]), " has mine ", so._maps().any(func(m): return m["id"] == wid))
	C.sel_map = wid; so._refresh()
	await shot("3sortie")
	# play: on the ground first, then on the container (ladder), then on the crate
	C.reset(); C.sel_map = wid; C.view_fp = false; C.wave_mode = 5
	change_scene_to_file("res://Main.tscn")
	for i in 150: await process_frame
	var sc: Node = current_scene; var pl: CharacterBody3D = sc.player
	print("MAIN map ", C.sel_map, " player at ", pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)), " zspawns ", (sc._map.get("zspawns", []) as Array).size())
	pl.invuln_t = 9999.0
	for spot in [["ground", Vector3(0, 0.2, 6)], ["container roof (ladder)", Vector3(-10, 2.8, 10)], ["crate top (1.2 m)", Vector3(6, 1.4, 8)]]:
		pl.global_position = spot[1]; pl.velocity = Vector3.ZERO
		var near := []
		for t in 8:
			for i in 150:
				await physics_frame
				pl.global_position = spot[1]; pl.velocity = Vector3.ZERO; C.hp = C.hp_max
			var best := 999.0
			for z in get_nodes_in_group("zombie"):
				if is_instance_valid(z) and not z.get("_dead"): best = minf(best, (z as Node3D).global_position.distance_to(pl.global_position))
			near.append(snappedf(best, 0.1))
		var on_top := 0
		for z in get_nodes_in_group("zombie"):
			if is_instance_valid(z) and not z.get("_dead") and (z as Node3D).global_position.y > spot[1].y - 0.6 and (z as Node3D).global_position.distance_to(pl.global_position) < 3.0: on_top += 1
		print("PLAYER on %s: nearest zombie every 2.5 s %s | zombies up there now %d" % [spot[0], near, on_top])
		if spot[0] == "ground": await shot("4ground", 2)
	var spawned := []
	for z in get_nodes_in_group("zombie"): spawned.append((z as Node3D).global_position.snapped(Vector3.ONE))
	print("WAVE ", sc.find_children("*", "", false, false).filter(func(n): return n is WaveManager).map(func(w): return w._wave + 1))
	quit()
