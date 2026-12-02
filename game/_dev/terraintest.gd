extends SceneTree
## the new pieces, the real way: 제작 · 맵 editor -> 지형 cards (added like any piece) and the 점프맵 cards (picked, then
## tapped onto the map again and again, a platform on top of a pillar) -> save -> a deathmatch: the player walks up
## every walkable hill / ramp with the stick, jumps along a line of platforms with the jump button; a bot walks up the
## dune and the dirt ramp. Screenshots of the editor and the match.
func _initialize() -> void: _run()
func shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/tr_%s.png" % n)
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"w": 120, "h": 60, "size": 120, "shape": "rect", "floor": "sand", "theme": "desert", "objs": []}
	me._rebuild()
	var T := {"sand_dune": Vector3(-44, 0, -16), "grass_hill": Vector3(-20, 0, -16), "snow_drift": Vector3(4, 0, -16), "dirt_ramp": Vector3(26, 0, -16),
		"sandstone": Vector3(46, 0, -16), "cliff": Vector3(45, 0, 6), "boulders": Vector3(-44, 0, 6), "log": Vector3(-34, 0, 6), "stone_wall": Vector3(-24, 0, 6),
		"cactus": Vector3(-16, 0, 6), "pine_snow": Vector3(-10, 0, 6), "snow_rocks": Vector3(-3, 0, 6), "sand_wall": Vector3(5, 0, 6), "sand_wall_low": Vector3(11, 0, 6)}
	for id in T:
		me._target = T[id]; me.add_obj(id)
	# 점프맵: pick the card, tap the map 5 times along a line, then a pillar and a platform tapped onto its top
	me._cat = "점프맵"; me._catalog()
	for i in 4: await process_frame
	var card := func(id: String) -> Button:
		for b in me._cards.get_children():
			if b is Button:
				for l in b.get_children():
					if l is Label and (l as Label).text == String(MapKit.info(id)["name"]): return b
		return null
	me._view("3d"); me._target = Vector3(30, 0, 20); me._dist = 40.0; me._yaw = 0.3; me._pitch = -1.2; me._place_cam()
	for i in 6: await process_frame
	var tap := func(w: Vector3) -> void:
		var sp: Vector2 = me._cam.unproject_position(w) * me.size / Vector2(me._vp.size)
		me._press(sp, true); me._press(sp, false)
	(card.call("jp_sq_20") as Button).pressed.emit()
	print("ARMED ", me._arm)
	var n0: int = me._d["objs"].size()
	for k in 5: tap.call(Vector3(20 + k * 3.0, 0, 20))
	print("TAPPED 5 -> added %d, still armed %s" % [me._d["objs"].size() - n0, me._arm])
	(card.call("jp_sq_20") as Button).pressed.emit()                    # same card again: stop
	(card.call("jp_pil_30") as Button).pressed.emit(); tap.call(Vector3(40, 0, 20)); (card.call("jp_pil_30") as Button).pressed.emit()
	(card.call("jp_sq_14") as Button).pressed.emit(); tap.call(Vector3(40, 3.1, 20)); (card.call("jp_sq_14") as Button).pressed.emit()
	var last: Array = me._d["objs"][-1]
	print("PLATFORM tapped onto the 3 m pillar top -> y %.2f" % float(last[2]))
	# raise the 5 platforms into a climbing line (0.0, 0.5, 1.0, 1.5, 2.0 m) with the height control
	for k in 5:
		me._sel = n0 + k; me._update_sel(); me._setv(2, 0.3 + k * 0.5, true)
	me._sel = -1; me._update_sel()
	me._target = Vector3(-55, 0, -26); me.add_obj("sp_ffa"); me._target = Vector3(55, 0, 26); me.add_obj("sp_ffa")
	me._target = Vector3(0, 0, 0); me._dist = 90.0; me._yaw = 0.0; me._pitch = -0.7; me._place_cam()
	await shot("editor")
	me._cat = "지형"; me._catalog(); await shot("cards_terrain")
	me._cat = "점프맵"; me._catalog(); await shot("cards_jump")
	var id := me._save(); me.queue_free()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 1
	change_scene_to_file("res://Deathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 240: await physics_frame
	var sc = current_scene; var pl = sc.player
	var bot: BotPlayer = sc.find_children("*", "BotPlayer", true, false)[0]
	bot.frozen = true; bot.global_position = Vector3(-55, 0.3, 26)
	pl.invuln_t = 999.0
	var walk := func(a: Vector3, b: Vector3, frames: int, jump_every := 0) -> Array:
		pl.global_position = a; pl.velocity = Vector3.ZERO
		var top := -9.0; var air := 0; var floors := []
		for f in frames:
			pl.face(Vector3(b.x, pl.global_position.y + 1.4, b.z)); C.move = Vector2(0, -1)
			if jump_every > 0 and f % jump_every == 0 and pl.is_on_floor(): C.request_jump()
			await physics_frame
			top = maxf(top, pl.global_position.y)
			if pl.is_on_floor():
				var fy := snappedf(pl.global_position.y, 0.1)
				if floors.is_empty() or absf(floors[-1] - fy) > 0.25: floors.append(fy)
			if Vector2(pl.global_position.x - b.x, pl.global_position.z - b.z).length() < 0.8: break
		C.move = Vector2.ZERO
		return [top, pl.global_position, floors]
	for h in [["sand_dune", Vector3(-54, 0.3, -16), Vector3(-44, 0, -16)], ["grass_hill", Vector3(-31, 0.3, -16), Vector3(-20, 0, -16)],
			["snow_drift", Vector3(-6, 0.3, -16), Vector3(4, 0, -16)], ["dirt_ramp", Vector3(19, 0.3, -16), Vector3(30.5, 0, -16)]]:
		var r: Array = await walk.call(h[1], h[2], 400)
		var gtop: float = float(MapKit.info(h[0])["size"][1])
		print("WALK up %-10s: highest %.2f m of %.2f | ended %s" % [h[0], r[0], gtop, (r[1] as Vector3).snapped(Vector3.ONE * 0.1)])
		if h[0] == "dirt_ramp": await shot("ramp_top")
		if h[0] == "sand_dune":
			pl.face(Vector3(0, 2.0, -16)); await shot("dune_top")
	var r2: Array = await walk.call(Vector3(17, 0.3, 20), Vector3(32, 0, 20), 420, 34)
	print("JUMP along 5 platforms (tops 0.6 .. 2.6 m): stood on %s | highest %.2f" % [r2[2], r2[0]])
	pl.global_position = Vector3(17, 0.3, 24); pl.velocity = Vector3.ZERO; pl.face(Vector3(30, 1.5, 20))
	for i in 20: await physics_frame
	await shot("platforms")
	# a bot walks up the dune and the dirt ramp
	pl.global_position = Vector3(0, 60, 0); pl.set_physics_process(false); pl.remove_from_group("combatant")
	bot.frozen = false
	for h in [["sand_dune", Vector3(-54, 0.3, -16), Vector3(-44, 0, -16)], ["dirt_ramp", Vector3(19, 0.3, -16), Vector3(30.5, 2.0, -16)]]:
		bot.global_position = h[1]; bot.velocity = Vector3.ZERO; bot.objective = h[2]
		var top := -9.0
		for f in 600:
			await physics_frame
			top = maxf(top, bot.global_position.y)
			if Vector2(bot.global_position.x - h[2].x, bot.global_position.z - h[2].z).length() < 1.5: break
		print("BOT up %-10s: highest %.2f | at %s" % [h[0], top, bot.global_position.snapped(Vector3.ONE * 0.1)])
	Workshop.remove(id)
	quit()
