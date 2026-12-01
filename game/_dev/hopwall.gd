extends SceneTree
## the "on the spot" rule: something low the route does not know (a 1 m box dropped across a corridor after the bake)
## -> the bot jumps onto it and goes on; something 2 m high -> no jump, it goes round. Custom map (제작 · 맵), the real path.
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"w": 40, "h": 30, "size": 40, "shape": "rect", "floor": "conc", "theme": "city", "objs": []}
	me._rebuild()
	for x in [-14.0, -10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0]:              # a corridor along x: walls at z = -2 and z = +2
		me._target = Vector3(x, 0, -2.2); me.add_obj("wall_conc"); me._target = Vector3(x, 0, 2.2); me.add_obj("wall_conc")
	me._target = Vector3(-6, 0, -10); me.add_obj("deck_10"); me._target = Vector3(6, 0, -10); me.add_obj("deck_16")
	me._target = Vector3(-15, 0, -10); me.add_obj("sp_ffa"); me._target = Vector3(15, 0, 10); me.add_obj("sp_ffa")
	var id := me._save(); me.queue_free()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 1
	change_scene_to_file("res://Deathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 60: await physics_frame
	var sc = current_scene
	sc.player.global_position = Vector3(0, 60, 0); sc.player.set_physics_process(false); sc.player.remove_from_group("combatant")
	var bot: BotPlayer = sc.find_children("*", "BotPlayer", true, false)[0]
	for hgt in [1.0, 2.2]:
		var blk := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1.2, hgt, 4.0)
		cs.shape = bx; blk.add_child(cs); sc.add_child(blk); blk.global_position = Vector3(0, hgt * 0.5, 0)
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; blk.add_child(mi)
		bot.global_position = Vector3(-8, 0.3, 0); bot.velocity = Vector3.ZERO; bot.objective = Vector3(8, 0, 0)
		var over := false; var t := -1.0; var maxy := 0.0
		for f in 900:
			await physics_frame
			maxy = maxf(maxy, bot.global_position.y)
			if absf(bot.global_position.x) < 0.5 and absf(bot.global_position.z) < 1.8: over = true
			if bot.global_position.x > 6.0 and t < 0: t = f / 60.0; break
		print("box %.1f m across the corridor: got to the far end %s | went over the box %s | highest %.2f m" % [hgt, ("in %.1f s" % t) if t >= 0 else "NO (at %s)" % bot.global_position.snapped(Vector3.ONE * 0.1), over, maxy])
		blk.queue_free(); await physics_frame
	Workshop.remove(id)
	quit()
