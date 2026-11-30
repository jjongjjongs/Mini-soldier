extends SceneTree
## raised decks + stairs, the real way: the terrace from the mockup built in the editor (stacked with the 높이 control),
## 점검 with spawns on each level, the player walks ground -> 1.6 -> 3.2, bots
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"w": 60, "h": 50, "size": 60, "shape": "rect", "floor": "asph", "theme": "city", "objs": []}; me._rebuild()
	# Godot axes: x, z (Blender y -> -z). decks at (0,0) (4,0) (0,-4); stairs to the left of (0,0) rising +x to x = -2
	var add := func(id: String, x: float, y: float, z: float, yaw := 0.0) -> void:
		me._target = Vector3(x, 0, z); me.add_obj(id)
		if y != 0.0: me._setv(2, y)
		if yaw != 0.0: me._setv(4, yaw)
	add.call("deck_16", 0, 0, 0); add.call("deck_16", 4, 0, 0); add.call("deck_16", 0, 0, -4)
	add.call("steps_16", -2, 0, 0)
	add.call("deck_16", 4, 1.6, 0)                                    # stacked: 3.2
	add.call("steps_16", 2, 1.6, 0.8)                                  # 1.6 -> 3.2, on top of the first deck, ends at x = 2
	add.call("deck_04", -2, 0, 6); add.call("steps_04", -4, 0, 6)
	add.call("deck_10", 4, 0, 6); add.call("steps_10", 2, 0, 6)
	add.call("deck_32", -14, 0, -12); add.call("steps_32", -16, 0, -12)
	add.call("sp_ffa", -10, 0, 10); me._setv(2, 0.0)
	add.call("sp_ffa", 4.5, 3.2, -0.5)
	add.call("sp_ffa", 0, 1.6, -4)
	add.call("sp_ffa", -14, 3.2, -12)
	add.call("sp_ffa", 4, 1.0, 6)
	me._sel = -1; me._update_sel()
	print("CHECK ", me.check())
	me._view("3d"); me._target = Vector3(-2, 1, 0); me._yaw = -0.7; me._pitch = -0.5; me._dist = 30; me._place_cam()
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ft_editor.png")
	var id := me._save()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	var walk := func(a, b: Vector3, frames: int) -> Vector3:
		if a != null: pl.global_position = a; pl.velocity = Vector3.ZERO
		for f in frames:
			pl.face(Vector3(b.x, pl.global_position.y + 1.4, b.z)); C.move = Vector2(0, -1)
			await physics_frame
			if Vector2(pl.global_position.x - b.x, pl.global_position.z - b.z).length() < 0.5: break
		C.move = Vector2.ZERO
		return pl.global_position
	var e: Vector3 = await walk.call(Vector3(-7, 1, 0), Vector3(-1.2, 1, 0), 200)
	print("UP to 1.6: y=%.2f at x %.2f" % [e.y, e.x])
	e = await walk.call(null, Vector3(-1.2, 1, 0.8), 60)
	e = await walk.call(null, Vector3(4.0, 1, 0.8), 260)
	print("UP to 3.2: y=%.2f at (%.1f, %.1f)" % [e.y, e.x, e.z])
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ft_top.png")
	e = await walk.call(Vector3(-20, 1, -12), Vector3(-13, 1, -12), 220)
	C.move = Vector2(0, -1); await physics_frame
	print("steps 3.2 alone: y=%.2f at x %.2f" % [e.y, e.x])
	for i in pl.get_slide_collision_count():
		var c = pl.get_slide_collision(i)
		print("   hit ", c.get_collider(), " ", (c.get_collider() as Node).get_parent().name if c.get_collider() is Node else "", " at ", c.get_position(), " n ", c.get_normal())
	e = await walk.call(Vector3(-7, 1, 6), Vector3(-1, 1, 6), 120)
	print("steps 0.4: y=%.2f at x %.2f" % [e.y, e.x])
	e = await walk.call(Vector3(-1, 1, 6.5), Vector3(5, 1, 6.5), 140)
	print("steps 1.0: y=%.2f" % e.y)
	MapEditor.test_bots = -1
	C.sel_map = id; C.reset()
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 30: await process_frame
	var sc = current_scene; sc.player.global_position = Vector3(20, 30, 20)
	var lv := {}
	for f in 1800:
		await physics_frame
		if f % 30 == 0:
			for b in sc.find_children("*", "BotPlayer", true, false):
				var y: float = (b as Node3D).global_position.y
				if y > 1.3: lv["1.6+"] = lv.get("1.6+", 0) + 1
				if y > 2.9: lv["3.2"] = lv.get("3.2", 0) + 1
	print("BOTS samples up high ", lv)
	quit()
