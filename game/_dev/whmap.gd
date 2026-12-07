extends SceneTree
## an imported game map (.fbx): 모델 불러오기 -> 투명 벽 / 겹친 복제 정리 -> 맵으로 쓰기 -> a match; the player walks
## 8 ways from points on the map's floors and every bump is listed by what it hit (hidden wall or a mesh)
## args: [unit] (e.g. 0.5)
func _initialize() -> void: _run()
func shot(n: String) -> void: root.get_viewport().get_texture().get_image().save_png("/tmp/whm_%s.png" % n)
func _run() -> void:
	var unit := float(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 1.0
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("model", "")
	for i in 10: await process_frame
	var scr: ModelImportScreen = hub.get_child(hub.get_child_count() - 1)
	var f: Dictionary = ModelLib.scan()[0]
	await scr._open(f)
	print("LOAD tris %d tex %d dups dropped %d hidden walls %d" % [scr._res["tris"], scr._res["tex"], scr._res.get("dups", 0), scr._res.get("clips", 0)])
	if OS.get_cmdline_user_args().size() > 1: scr._set["clip"] = OS.get_cmdline_user_args()[1]
	scr._set["unit"] = unit; scr._apply(); scr._panel(); scr._frame()
	for i in 6: await process_frame
	shot("setup")
	await scr._as_map()
	for i in 10: await process_frame
	var me: MapEditor = null
	for n in current_scene.find_children("*", "MapEditor", true, false): me = n
	var d: Dictionary = Workshop.get_item(me.ws_id)["data"]
	# floor points: inside the map's ground meshes
	var C = root.get_node("Controls")
	d["objs"].append(["sp_ffa", 0.0, 0.0, 0.0, 0.0, 1.0, "", 0]); d["objs"].append(["sp_ffa", 2.0, 0.0, 0.0, 0.0, 1.0, "", 0])
	Workshop.save_item("map", "창고 시험", d, me.ws_id)
	me.queue_free(); hub.queue_free()
	C.sel_map = me.ws_id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var grounds := []
	for n in sc.find_children("ground*", "MeshInstance3D", true, false): grounds.append(n)
	var box := AABB(); var first := true
	for g in grounds:
		var b: AABB = (g as MeshInstance3D).global_transform * (g as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b); first = false
	print("FLOOR box ", box)
	var sp: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var bumps := {}; var tries := 0; var blocked := 0; var wedged := 0
	var pts := []
	for i in 7:
		for j in 5: pts.append(Vector3(lerpf(box.position.x + 3, box.end.x - 3, i / 6.0), box.end.y + 0.3, lerpf(box.position.z + 3, box.end.z - 3, j / 4.0)))
	var shotn := 0
	for p in pts:
		# a free spot: nothing solid in a 0.5 m ball there
		var q := PhysicsShapeQueryParameters3D.new(); var cs := CapsuleShape3D.new(); cs.radius = 0.4; cs.height = 1.6; q.shape = cs
		q.transform = Transform3D(Basis(), p + Vector3(0, 0.9, 0)); q.exclude = [pl.get_rid()]
		if not sp.intersect_shape(q, 1).is_empty(): continue
		for k in 8:
			var a := TAU * k / 8.0
			pl.global_position = p; pl.velocity = Vector3.ZERO
			pl.face(p + Vector3(sin(a), 0, cos(a)) * 5.0)
			await physics_frame
			C.move = Vector2(0, -1)
			var start: Vector3 = pl.global_position
			var hit_names := {}
			for fr in 36:
				await physics_frame
				for ci in pl.get_slide_collision_count():
					var c = pl.get_slide_collision(ci).get_collider()
					var nrm: Vector3 = pl.get_slide_collision(ci).get_normal()
					if c and nrm.y < 0.7:
						var nm := String(c.get_parent().name) if c.get_parent() else String(c.name)
						hit_names[nm] = true
			C.move = Vector2.ZERO
			tries += 1
			var moved: float = Vector2(pl.global_position.x - start.x, pl.global_position.z - start.z).length()
			if pl.global_position.y < start.y - 2.0: print("  FELL at %s dir %d -> y %.1f" % [start, k, pl.global_position.y])
			if moved < 1.5:
				blocked += 1
				# wedged = no way out at all: from where it stopped, every one of 8 directions fails
				var at: Vector3 = pl.global_position; var out := false
				for k2 in 8:
					var a2 := TAU * k2 / 8.0
					pl.global_position = at; pl.velocity = Vector3.ZERO; pl.face(at + Vector3(sin(a2), 0, cos(a2)) * 5.0)
					await physics_frame
					C.move = Vector2(0, -1)
					for fr in 20: await physics_frame
					C.move = Vector2.ZERO
					if Vector2(pl.global_position.x - at.x, pl.global_position.z - at.z).length() > 0.5: out = true; break
				if not out:
					wedged += 1
					print("  WEDGED at %s (from %s dir %d)" % [at.snapped(Vector3.ONE * 0.1), start.snapped(Vector3.ONE * 0.1), k])
				for nm in hit_names: bumps[nm] = int(bumps.get(nm, 0)) + 1
				if shotn < 2 and hit_names.keys().any(func(x): return not String(x).contains("__msclip")):
					await process_frame; shot("bump%d" % shotn); shotn += 1
					print("  bump%d at %s dir %d -> %s" % [shotn - 1, start, k, hit_names.keys()])
	print("WALK %d moves, %d blocked within 1.5 m, %d wedged (no way out)" % [tries, blocked, wedged])
	var ks := bumps.keys(); ks.sort_custom(func(a, b): return bumps[a] > bumps[b])
	for k in ks.slice(0, 25): print("  BUMP %s x%d" % [k, bumps[k]])
	var vis := 0; var hid := 0
	for n in sc.find_children("*__msclip*", "MeshInstance3D", true, false):
		if (n as Node3D).is_visible_in_tree(): vis += 1
		else: hid += 1
	print("CLIPS in match: visible %d hidden %d" % [vis, hid])
	pl.global_position = Vector3(51.4, 5.4, -10.7); pl.face(Vector3(51.4, 5.4, -20.0))
	for i in 30: await process_frame
	shot("redspawn")
	var cam := root.get_viewport().get_camera_3d()
	var seen := {}
	for yy in range(0, 9):
		for xx in range(0, 16):
			var sp2 := Vector2(50 + xx * 100, 200 + yy * 60)
			var o := cam.project_ray_origin(sp2); var dr := cam.project_ray_normal(sp2)
			var hh := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dr * 80.0, 0xFFFFFFFF, [pl.get_rid()]))
			if hh:
				var mi = hh["collider"].get_parent()
				var nm := String(mi.name)
				if seen.has(nm): continue
				seen[nm] = true
				var info := ""
				if mi is MeshInstance3D:
					for si in mi.mesh.get_surface_count():
						var mt = mi.get_active_material(si)
						info += " %s tex=%s col=%s" % [mt.resource_name if mt else "-", mt.albedo_texture != null if mt is BaseMaterial3D else "?", mt.albedo_color if mt is BaseMaterial3D else ""]
				print("PROBE %s @%s:%s" % [nm, sp2, info])
	pl.global_position = box.get_center() + Vector3(0, 0.3, 0); pl.face(box.get_center() + Vector3(5, 0, 0))
	for i in 30: await process_frame
	shot("inside")
	quit()
