extends SceneTree
## theme sets, the real way: 제작 -> editor (night, ladder by length, mound, water, barn with a loft, lights) -> 점검 ->
## a match: climb a 3.2 m ladder onto a deck and back down, wade, walk over the mound, into the barn and up its loft
## ladder; a bot sent onto the deck; night screenshots
const OBJS := [["deck_32", 10, 0, 0, 0], ["mound", -14, 0, 12, 0], ["water", -14, 0, -12, 0], ["barn", 14, 0, -20, 0],
	["lamp_lit", 2, 0, 6, 0], ["barrel_fire", -2, 0, 5, 0], ["neon", 0, 0, 12, 180], ["floodtower", -6, 0, -2, 0], ["smoke", 6, 0, 10, 0],
	["crane", -22, 0, -24, 0], ["tank", 22, 0, 14, 0], ["bunker", -24, 0, 2, 90]]
const SPOTS := [["sp_ffa", 0, 0, 0], ["sp_ffa", 10, 3.2, 0], ["sp_ffa", -20, 0, 20], ["sp_ffa", 20, 0, -8]]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var objs := []
	for o in OBJS: objs.append([o[0], o[1], o[2], o[3], o[4], 1.0, "", MapKit.default_mode(o[0])])
	objs.append(["ladder", 10.0, 0.0, 2.0, 0.0, 1.0, "", 1, 0.0, 0.0, 0.0, 0.0, 3.2])          # against the deck's +z side
	for s in SPOTS: objs.append([s[0], s[1], s[2], s[3], 0.0, 1.0, "", 0])
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"size": 70, "w": 70, "h": 70, "theme": "night", "objs": objs}; me._rebuild(); me._name.text = "테마 시험"
	print("CHECK ", me.check())
	var map := me._objs_root.get_navigation_map()
	for i in 3: await physics_frame
	var path := NavigationServer3D.map_get_path(map, Vector3(0, 0, 0), Vector3(10, 3.2, 0), true)
	print("NAV ground -> deck top end ", path[path.size() - 1] if path.size() else "none", " via ladder ", path.size())
	me._sel = objs.size() - SPOTS.size() - 1; me._update_sel()
	me._view("3d"); me._target = Vector3(4, 0, 2); me._dist = 34.0; me._place_cam()
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/th_editor.png")
	me._cat = "군사기지"; me._catalog(); me._sel = -1; me._update_sel()
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/th_editor2.png")
	if OS.get_environment("ED_ONLY") != "": quit(); return
	var id := me._save()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	print("LADDERS ", Ladder.all.size(), " WATERS ", MapKit.waters.size(), " lights ", MapKit._lights)
	var walk := func(a, b: Vector3, frames: int, shot := "", back := false) -> Array:
		if a != null: pl.global_position = a; pl.velocity = Vector3.ZERO
		var maxy := -9.0; var t := 0
		for f in frames:
			pl.face(Vector3(b.x, pl.global_position.y + 1.4, b.z)); C.move = Vector2(0, 1 if back else -1)
			if back: pl.aim_yaw += 180.0; pl.face(Vector3(2 * pl.global_position.x - b.x, pl.global_position.y + 1.4, 2 * pl.global_position.z - b.z))
			await physics_frame
			t = f
			maxy = maxf(maxy, pl.global_position.y)
			if shot != "" and f == frames / 3: root.get_viewport().get_texture().get_image().save_png("/tmp/th_%s.png" % shot)
			if Vector2(pl.global_position.x - b.x, pl.global_position.z - b.z).length() < 0.5: break
		C.move = Vector2.ZERO
		return [pl.global_position, maxy, t]
	if OS.get_environment("SMOKE_ONLY") != "":
		pl.global_position = Vector3(0, 0.1, -3); pl.velocity = Vector3.ZERO; pl.face(Vector3(0, 1.4, 10))
		for i in 40: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/th_night.png")
		pl.global_position = Vector3(-4, 0.1, 18); pl.face(Vector3(6, 4, 10))
		for i in 90: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/th_smoke.png"); quit(); return
	# 1. up the 3.2 m ladder onto the deck
	var r1: Array = await walk.call(Vector3(10, 0.1, 4.0), Vector3(10, 0, -0.5), 360, "ladder")
	print("LADDER UP -> (%.1f, %.2f, %.1f) max %.2f in %d frames" % [r1[0].x, r1[0].y, r1[0].z, r1[1], r1[2]])
	# 2. back down: walk off the edge backwards over the ladder
	var vmin := 0.0
	pl.global_position = Vector3(10, 3.3, 1.2); pl.velocity = Vector3.ZERO
	for f in 200:
		pl.face(Vector3(10, pl.global_position.y + 1.4, -5)); C.move = Vector2(0, 1)       # facing the deck, pulling back
		await physics_frame
		vmin = minf(vmin, pl.velocity.y)
		if pl.is_on_floor() and pl.global_position.y < 0.3: break
	C.move = Vector2.ZERO
	print("LADDER DOWN -> y %.2f fastest fall %.1f m/s" % [pl.global_position.y, vmin])
	# 3. wading: the same 90 frames on dry ground and in the water
	var p0 := Vector3(-24, 0.1, -12)
	var rd: Array = await walk.call(Vector3(-4, 0.1, -20), Vector3(20, 0, -20), 90)
	var dry: float = Vector2(rd[0].x + 4, rd[0].z + 20).length()
	var rw: Array = await walk.call(Vector3(-17.5, 0.2, -12), Vector3(0, 0, -12), 90, "water")
	var wet: float = minf(Vector2(rw[0].x + 17.5, 0).length(), 999.0)
	print("WADE dry %.1f m  water %.1f m  (in water at the start: %s)" % [dry, wet, MapKit.in_water(Vector3(-17.5, 0.1, -12))])
	# 4. over the mound
	var rm: Array = await walk.call(Vector3(-24, 0.2, 12), Vector3(-4, 0, 12), 400, "mound")
	print("MOUND -> x %.1f max y %.2f" % [rm[0].x, rm[1]])
	# 5. in through the big door (front at z -15) and up the loft ladder (local -3.2, 0, 0 -> world 10.8, 0, -20) onto the loft (z < -20)
	var rb: Array = await walk.call(Vector3(14, 0.1, -10), Vector3(14, 0, -19), 260, "barn")
	print("BARN door -> (%.1f, %.1f)" % [rb[0].x, rb[0].z])
	var rl: Array = await walk.call(Vector3(12.8, 0.1, -16.5), Vector3(12.8, 0, -22.5), 360, "loft")
	print("BARN LOFT -> (%.1f, %.2f, %.1f) max %.2f" % [rl[0].x, rl[0].y, rl[0].z, rl[1]])
	# night screenshots, third person near the lights
	pl.global_position = Vector3(0, 0.1, -3); pl.velocity = Vector3.ZERO; pl.face(Vector3(0, 1.4, 10))
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/th_night.png")
	pl.global_position = Vector3(-4, 0.1, 18); pl.face(Vector3(6, 4, 10))
	for i in 90: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/th_smoke.png")
	if OS.get_environment("SMOKE_ONLY") != "": quit(); return
	# 6. a bot sent onto the deck (path over the ladder)
	MapEditor.test_bots = 3
	C.sel_map = id; C.reset()
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 40: await process_frame
	sc = current_scene; sc.player.global_position = Vector3(-30, 0.2, -30)
	var bots: Array = sc.find_children("*", "BotPlayer", true, false)
	for b in bots: b.global_position = Vector3(6 + randf(), 0.2, 6); b.objective = Vector3(10, 3.2, -0.5); b.frozen = false
	var best := 0.0; var up := 0
	for f in 900:
		await physics_frame
		for b in bots:
			if not is_instance_valid(b) or not b.alive: continue
			b._target = null
			best = maxf(best, (b as Node3D).global_position.y)
		if f % 60 == 59:
			up = 0
			for b in bots: if is_instance_valid(b) and b.alive and (b as Node3D).global_position.y > 3.0: up += 1
	print("BOTS on the deck: %d / %d  (highest %.2f)" % [up, bots.size(), best])
	quit()
