extends SceneTree
## 구역 바리케이드, real path: a yard split by a wall with one gap, a barricade (wave 3, '창고') in the gap, a 좀비 출현 behind
## it. Editor check: the 출현 set to wave 1 is flagged, set to 3 passes. Play: wave 1-2 nothing comes through, the gate
## drops before wave 3 with the notice, zombies from the back then reach the player.
var me: Control
var C
func _initialize() -> void: _run()
func shot(n: String, w := 8) -> void:
	for i in w: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/zg/%s.png" % n)
func wall(x: float, z: float, len: float) -> void:
	me._target = Vector3(x, 0, z); me.add_obj("wall_brick")
	var o: Array = me._d["objs"][me._sel]
	while o.size() < 17: o.append(1.0 if o.size() >= 14 else (false if o.size() == 13 else 0.0))
	o[14] = len / 4.1; o[1] = x; o[3] = z; me._refresh_obj(me._sel, true)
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
	# the map is 60 x 60: a wall all the way across at z = -6 with a 4 m gap at x = 0
	wall(-16.0, -6.0, 28.0); wall(16.0, -6.0, 28.0)
	var gi: int = me._cat_ids.find("게임"); me._cat_box.picked.emit(gi)
	for i in 4: await process_frame
	print("CARDS ", me._card_ids)
	me._target = Vector3(0, 0, -6); me.add_obj("zone_gate"); var g: int = me._sel
	me._d["objs"][g][1] = 0.0; me._d["objs"][g][3] = -6.0; me._refresh_obj(g)
	me._right_open = true; me._layout(); me._panel_right()
	me._setv(8, 3, true); me._setv(9, "창고", true)
	print("GATE o[8..9] ", me._d["objs"][g].slice(8, 10))
	await shot("t1gate")
	me._target = Vector3(0, 0, -22); me.add_obj("sp_zombie"); var zi: int = me._sel
	me._target = Vector3(0, 0, 12); me.add_obj("sp_survivor")
	me._target = Vector3(20, 0, 20); me.add_obj("sp_zombie")         # one in front, from wave 1
	var r: Dictionary = me.check()
	print("CHECK (back 출현 from wave 1) ok ", r["ok"], " -> ", r["bad"])
	me._sel = zi; me._update_sel(); me._setv(12, 3, true)
	r = me.check()
	print("CHECK (back 출현 from wave 3) ok ", r["ok"], " -> ", r["bad"])
	var wid: String = me._save()
	# play
	C.reset(); C.sel_map = wid; C.view_fp = false; C.wave_mode = 5
	change_scene_to_file("res://Main.tscn")
	for i in 120: await process_frame
	var sc: Node = current_scene; var pl: CharacterBody3D = sc.player
	pl.invuln_t = 99999.0
	var wm: Node = null
	for n in sc.get_children(): if n is WaveManager: wm = n
	print("PLAY gates ", (sc._map.get("gates", []) as Array).size(), " zones made ", wm.zones.made if wm and wm.zones else null)
	Engine.time_scale = 3.0
	var behind_max := 0; var opened_at := -1; var toast := ""
	for t in 9000:
		await physics_frame
		pl.global_position = Vector3(0, 0.1, 10); pl.velocity = Vector3.ZERO; C.hp = C.hp_max
		var wave: int = wm._wave + 1
		var behind := 0
		for z in get_nodes_in_group("zombie"):
			if is_instance_valid(z) and not z.get("_dead") and (z as Node3D).global_position.z > -5.0 and absf((z as Node3D).global_position.x) < 10.0 and (z as Node3D).global_position.z < 0: behind += 1
		if opened_at < 0 and (wm.zones._made as Array).is_empty(): opened_at = wave; toast = wm.zones._toast.text; await shot("t2open", 1)
		# kill everything that reaches the player so waves move on
		for z in get_nodes_in_group("zombie"):
			if is_instance_valid(z) and not z.get("_dead") and (z as Node3D).global_position.distance_to(pl.global_position) < 2.5: z.hit(9999)
		if t % 900 == 0: print("  t %d wave %d state %s zombies %d gate left %d" % [t, wave, wm._state, get_nodes_in_group("zombie").size(), (wm.zones._made as Array).size()])
		if opened_at > 0: break
	print("OPEN at wave ", opened_at, " toast '", toast, "'")
	# after opening: does a zombie from the back spawn come through the gap?
	var came := false
	for t in 900:
		await physics_frame
		pl.global_position = Vector3(0, 0.1, 10); pl.velocity = Vector3.ZERO; C.hp = C.hp_max
		for z in get_nodes_in_group("zombie"):
			if is_instance_valid(z) and not z.get("_dead") and absf((z as Node3D).global_position.z + 6.0) < 1.0 and absf((z as Node3D).global_position.x) < 2.5: came = true
		if came: break
	print("THROUGH the gap after opening: ", came)
	quit()
