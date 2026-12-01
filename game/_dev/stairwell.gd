extends SceneTree
## the phone screenshot's stairs: a narrow switchback stairwell (flight, landing, flight back, the floor above over the
## first flight) and a straight flight, with 0.3 m and 0.5 m risers - walked up by the player with the stick only
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var C = root.get_node("Controls")
	for rs in (["0.3"] if OS.get_environment("ONLY3") != "" else ["0.3", "0.5"]):
		var R := float(rs); var n := 6; var T := 0.35; var y1 := 1.0 + n * T; var H1 := n * R
		var res := ModelLib.load_source(OS.get_environment("MS_IMPORT_DIR") + "/stairs_%s.glb" % rs)
		var raw := ModelLib.aabb(res["node"])
		var mid := ModelLib.add(res, "계단 %s" % rs, {"height": 0.0, "unit": 1.0, "rx": 0, "ry": 0, "col": "shape", "floor": true}, null)
		mid = String(Workshop.get_item(mid)["data"]["mid"])
		var m := MapKit.info(mid); var off: Array = m["off"]
		var ox := -float(off[0]); var oz := -float(off[1])
		var lift := 0.05 - raw.position.y                                 # blender z -> game y
		var W := func(bx: float, by: float, bz: float) -> Vector3: return Vector3(bx + ox, bz + lift, -by + oz)
		var d := {"size": 40, "w": 40, "h": 40, "theme": "city", "as_is": true, "models": {mid: m},
			"objs": [[mid, ox, 0.05, oz, 0.0, 1.0, "", 1], ["sp_ffa", 15, 0.3, 15, 0, 1.0, "", 0], ["sp_ffa", -15, 0.3, 15, 0, 1.0, "", 0]]}
		var id := Workshop.save_item("map", "계단 시험", d)
		C.sel_map = id; C.reset(); C.view_fp = false
		MapEditor.test_bots = 0
		change_scene_to_file("res://Deathmatch.tscn")
		for i in 60: await process_frame
		var pl = current_scene.player
		var walk := func(pts: Array, frames: int) -> float:
			var maxy := -9.0
			for p in pts:
				for f in frames:
					pl.face(Vector3((p as Vector3).x, pl.global_position.y + 1.2, (p as Vector3).z)); C.move = Vector2(0, -1)
					await physics_frame
					maxy = maxf(maxy, pl.global_position.y)
					if Vector2(pl.global_position.x - (p as Vector3).x, pl.global_position.z - (p as Vector3).z).length() < 0.35: break
			C.move = Vector2.ZERO
			return maxy
		# straight flight (x 8): from the ground up to its top
		pl.global_position = W.call(8.0, 0.2, 0.4); pl.velocity = Vector3.ZERO
		for i in 10: await physics_frame
		await walk.call([W.call(8.0, y1 + 1.0, 0.0)], 260)
		print("STRAIGHT %s m risers: y %.2f (top %.2f)" % [rs, pl.global_position.y, (W.call(0, 0, H1) as Vector3).y])
		# stairwell: flight 1 -> landing -> flight 2 (under the floor above)
		pl.global_position = W.call(0.6, 0.3, 0.4); pl.velocity = Vector3.ZERO
		for i in 10: await physics_frame
		await walk.call([W.call(0.6, y1 + 0.5, 0.0), W.call(1.8, y1 + 0.5, 0.0), W.call(1.8, y1 - n * T - 0.6, 0.0)], 260)
		root.get_viewport().get_texture().get_image().save_png("/tmp/stw_%s.png" % rs)
		print("STAIRWELL %s m risers: y %.2f (landing %.2f, top %.2f)" % [rs, pl.global_position.y, (W.call(0, 0, H1) as Vector3).y, (W.call(0, 0, 2 * H1) as Vector3).y])
		Workshop.remove(id)
		change_scene_to_file("res://Menu.tscn")
		for i in 30: await process_frame
	quit()
