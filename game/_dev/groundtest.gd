extends SceneTree
## ground size / shape / floor: each shape -> editor 점검, a deathmatch with bots (nobody outside the shape or fallen),
## the player walking into the edge, radar + sortie card; an old square map (only "size") still loads
const SETS := [["rect", "asph", 100, 40], ["L", "grass", 80, 80], ["U", "sand", 80, 60], ["cross", "snow", 70, 70], ["round", "dirt", 80, 80]]
func _initialize() -> void: _run()
func _spots(d: Dictionary) -> Array:
	var D := MapGround.dims(d); var pts := []
	var cands := []
	for j in range(-D.y / 2 + 4, D.y / 2 - 3, 4):
		for i in range(-D.x / 2 + 4, D.x / 2 - 3, 4):
			if MapGround.inside(d, i, j) and MapGround.inside(d, i + 3, j) and MapGround.inside(d, i - 3, j) and MapGround.inside(d, i, j + 3) and MapGround.inside(d, i, j - 3): cands.append(Vector2(i, j))
	pts.append(cands[0])
	while pts.size() < 4:
		var best: Vector2 = cands[0]; var bd := -1.0
		for c in cands:
			var dm := 1e9
			for p in pts: dm = minf(dm, (c as Vector2).distance_to(p))
			if dm > bd: bd = dm; best = c
		pts.append(best)
	return pts
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls")
	for s in SETS:
		change_scene_to_file("res://Menu.tscn")
		for i in 20: await process_frame
		var d := {"w": s[2], "h": s[3], "size": maxi(s[2], s[3]), "shape": s[0], "floor": s[1], "theme": "city", "objs": []}
		var sp := _spots(d)
		d["objs"] = [["sp_red", sp[0].x, 0, sp[0].y, 0, 1.0, "", 0], ["sp_red", sp[1].x, 0, sp[1].y, 0, 1.0, "", 0], ["sp_blue", sp[2].x, 0, sp[2].y, 0, 1.0, "", 0], ["sp_blue", sp[3].x, 0, sp[3].y, 0, 1.0, "", 0],
			["container", (sp[0].x + sp[2].x) / 2, 0, (sp[0].y + sp[2].y) / 2, 30, 1.0, "", 1], ["sandbags", (sp[1].x + sp[3].x) / 2, 0, (sp[1].y + sp[3].y) / 2, 0, 1.0, "", 1]]
		var me := MapEditor.new(); current_scene.add_child(me)
		for i in 10: await process_frame
		me._d = d; me._rebuild(); me._name.text = "바닥 시험 " + s[0]
		var ck := me.check()
		var mp := me._objs_root.get_navigation_map()
		for q in sp: print("  spot ", q, " -> mesh ", NavigationServer3D.map_get_closest_point(mp, Vector3(q.x, 0, q.y)))
		var id := me._save()
		C.sel_map = id; C.reset(); C.view_fp = false
		change_scene_to_file("res://Deathmatch.tscn")
		for i in 30: await process_frame
		var sc = current_scene
		var bots := sc.find_children("*", "BotPlayer", true, false)
		var p0 := bots.map(func(b): return (b as Node3D).global_position)
		var outside := 0; var fell := 0
		for f in 600:
			await physics_frame
			if f % 30 == 0:
				for b in bots:
					if not is_instance_valid(b): continue
					var p: Vector3 = (b as Node3D).global_position
					if not MapGround.inside(d, p.x, p.z): outside += 1
					if p.y < -1.0: fell += 1
		var moved := 0
		for k in bots.size(): if is_instance_valid(bots[k]) and (bots[k] as Node3D).global_position.distance_to(p0[k]) > 3.0: moved += 1
		var spawns_in := 0
		for q in sc._spawns: if MapGround.inside(d, q.x, q.z): spawns_in += 1
		# the player walks straight at the far edge
		var pl = sc.player; pl.alive = true; C.hp = 100
		pl.global_position = Vector3(sp[0].x, 1, sp[0].y); pl.velocity = Vector3.ZERO
		var dir := Vector3(sp[0].x, 0, sp[0].y).normalized() if Vector2(sp[0].x, sp[0].y).length() > 1 else Vector3(1, 0, 0)
		for f in 360:
			pl.face(pl.global_position + dir * 10 + Vector3(0, 1.4, 0)); C.move = Vector2(0, -1)
			await physics_frame
		C.move = Vector2.ZERO
		var pp: Vector3 = pl.global_position
		print("SHAPE %s %dx%d %s | check %s %s | spawns %d/%d inside | bots %d moved %d | out-of-shape samples %d fell %d | player at edge inside %s y %.1f" % [s[0], s[2], s[3], s[1], ck["ok"], ck["bad"].slice(0, 2), spawns_in, sc._spawns.size(), bots.size(), moved, outside, fell, MapGround.inside(d, pp.x, pp.z), pp.y])
		root.get_viewport().get_texture().get_image().save_png("/tmp/gt_%s.png" % s[0])
	# an old map saved before (only "size": a square)
	var old := {"size": 40, "theme": "city", "objs": [["sp_ffa", -10, 0, -10, 0, 1.0, "", false], ["sp_ffa", 10, 0, 10, 0, 1.0, "", false], ["crate", 0, 0, 0, 0, 1.0, "", true]]}
	var oid := Workshop.save_item("map", "옛 맵", old)
	print("OLD dims ", MapGround.dims(old), " shape ", old.get("shape", "rect"))
	C.sel_map = oid; C.reset()
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	print("OLD map loads, player y ", current_scene.player.global_position.y)
	var ss := SortieScreen.new(); ss.kind = "dm"; root.add_child(ss)
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/gt_sortie.png")
	quit()
