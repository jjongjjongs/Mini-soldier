extends SceneTree
## bots on an imported game map (.fbx): 모델 불러오기 -> 맵으로 쓰기 -> 개인전 with 5 bots, the player kept out of it.
## Lists where bots stood still while they wanted to go somewhere (8 s, not fighting) and how often they turned back
## and forth (stutter: the walking direction flipping within half a second).
## args: [unit] [clip mode]
func _initialize() -> void: _run()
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
	if OS.get_cmdline_user_args().size() > 1: scr._set["clip"] = OS.get_cmdline_user_args()[1]
	scr._set["unit"] = unit
	var k_sc := 1.0                       # HEIGHT=19 (the 높이 the maker set): the spawns below are for 원본(m), scaled along
	if OS.has_environment("HEIGHT"):
		var raw := ModelLib.aabb(scr._res["node"])
		var b0: AABB = ModelLib.fit(raw, scr._set) * raw
		scr._set["height"] = float(OS.get_environment("HEIGHT"))
		var b1: AABB = ModelLib.fit(raw, scr._set) * raw
		var h0 := b0.size.y; var h1 := b1.size.y
		print("BOX ", b0, " -> ", b1)
		k_sc = h1 / h0 if h0 > 0.0 else 1.0
		print("HEIGHT %.1f -> %.1f  scale %.3f" % [h0, h1, k_sc])
	if OS.has_environment("DOORMODE"): scr._set["door"] = OS.get_environment("DOORMODE")
	scr._apply(); scr._panel(); scr._frame()
	for i in 6: await process_frame
	await scr._as_map()
	for i in 10: await process_frame
	var me: MapEditor = null
	for n in current_scene.find_children("*", "MapEditor", true, false): me = n
	var d: Dictionary = Workshop.get_item(me.ws_id)["data"]
	var C = root.get_node("Controls")
	# 개인전 spawns on the warehouse floor and in the yard, as a maker would place them (unit 1.0 coordinates)
	var tdm := OS.get_environment("MODE") == "tdm"
	# (all on the warehouse floor: the yard below the dock has no way back up - a maker would not spawn a team there)
	for sp in ([[-38.2, 2.5, -18.9], [-61.4, 2.5, 3.2], [25.2, 2.5, -14.9], [16.8, 2.5, 22.5]] if tdm else [[-38.2, 2.5, -18.9], [25.2, 2.5, -14.9], [-14.4, 2.5, 24.2], [-61.4, 2.5, 3.2], [53.3, 0.5, 34.9], [50.8, 0.5, 23.4]]):
		var k := "sp_ffa"
		if tdm: k = "sp_red" if sp[0] < 0 else "sp_blue"
		d["objs"].append([k, sp[0] * k_sc, sp[1] * k_sc, sp[2] * k_sc, 0.0, 1.0, "", 0])
	if OS.has_environment("REDSP"):       # red spawns where the maker put them ("x,y,z;..." in the scaled map): replaces the red ones
		d["objs"] = d["objs"].filter(func(o): return String(o[0]) != "sp_red")
		for spec in OS.get_environment("REDSP").split(";"):
			var v := spec.split_floats(","); d["objs"].append(["sp_red", v[0], v[1], v[2], 0.0, 1.0, "", 0])
	Workshop.save_item("map", "창고 시험", d, me.ws_id)
	var wid: String = me.ws_id
	me.queue_free(); hub.queue_free()
	C.sel_map = wid; C.reset(); C.view_fp = false; C.bot_diff = OS.get_environment("DIFF") if OS.has_environment("DIFF") else "reg"
	MapEditor.test_bots = 5; C.team_size = int(OS.get_environment("TEAM")) if OS.has_environment("TEAM") else 4
	change_scene_to_file("res://TeamDeathmatch.tscn" if tdm else "res://Deathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	pl.set_physics_process(false); pl.global_position = Vector3(0, -300, 0); pl.visible = false
	var bots: Array = sc._bots
	if OS.has_environment("NAVQ"):         # route through given pairs "ax,az,bx,bz;..." (on the floor at y 1.4)
		var nm2: RID = pl.get_world_3d().navigation_map
		for spec in OS.get_environment("NAVQ").split(";"):
			var v := spec.split_floats(",")
			var a := NavigationServer3D.map_get_closest_point(nm2, Vector3(v[0], 1.4, v[1])); var b := NavigationServer3D.map_get_closest_point(nm2, Vector3(v[2], 1.4, v[3]))
			var path := NavigationServer3D.map_get_path(nm2, a, b, true, 3)
			var L := 0.0
			for k in range(1, path.size()): L += path[k - 1].distance_to(path[k])
			print("  NAVQ %s -> %s : end %s len %.1f (straight %.1f) pts %s" % [a.snapped(Vector3.ONE * 0.1), b.snapped(Vector3.ONE * 0.1), path[path.size() - 1].snapped(Vector3.ONE * 0.1) if path.size() else "-", L, a.distance_to(b), Array(path).map(func(q): return (q as Vector3).snapped(Vector3.ONE * 0.1))])
	if OS.has_environment("LISTMESH"):     # meshes by name (e.g. door): where they are, how big
		var rx := RegEx.create_from_string("(?i)" + OS.get_environment("LISTMESH"))
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			if rx.search(String(mi.name)):
				var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
				print("  MESH %s at %s size %s" % [mi.name, ab.get_center().snapped(Vector3.ONE * 0.1), ab.size.snapped(Vector3.ONE * 0.01)])
		quit(); return
	if tdm: print("SPAWNS red ", sc._red_spawns, " blue ", sc._blue_spawns)
	print("MARKERS ", d["objs"].filter(func(o): return String(o[0]).begins_with("sp_")))
	if OS.has_environment("LOOK"):        # look at given spots: "x,y,z,tx,tz;..." -> screenshots + what blocks a walk toward t
		pl.set_physics_process(true); pl.visible = true
		for b in bots: b.set_physics_process(false); b.global_position = Vector3(0, -300, 0)
		var i := 0
		for spec in OS.get_environment("LOOK").split(";"):
			var v := spec.split_floats(",")
			var at := Vector3(v[0], v[1] + 0.1, v[2]); var tgt := Vector3(v[3], at.y, v[4])
			pl.global_position = at; pl.velocity = Vector3.ZERO; pl.face(tgt)
			for fr in 20: await physics_frame
			var kc := KinematicCollision3D.new(); var dir := (tgt - at).normalized() * 0.5
			var blk: bool = pl.test_move(pl.global_transform, dir, kc)
			print("LOOK %s -> %s blocked %s %s n %s at %s" % [at, tgt, blk, (kc.get_collider() as Node).get_parent().name if blk else "", kc.get_normal().snapped(Vector3.ONE * 0.01) if blk else Vector3.ZERO, kc.get_position().snapped(Vector3.ONE * 0.01) if blk else Vector3.ZERO])
			var C2 = root.get_node("Controls"); C2.move = Vector2(0, -1)
			for fr in 60: await physics_frame
			C2.move = Vector2.ZERO
			print("   walked to ", pl.global_position.snapped(Vector3.ONE * 0.1))
			pl.global_position = at; pl.face(tgt)
			for fr in 10: await process_frame
			root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTDIR").path_join("look%d.png" % i)); i += 1
		quit(); return
	# spread over the navmesh (they still fight when they meet: those seconds are left out)
	var nmap: RID = pl.get_world_3d().navigation_map
	var reg := NavigationServer3D.map_get_regions(nmap)
	var home: Vector3 = NavigationServer3D.map_get_closest_point(nmap, bots[0].global_position)
	if OS.has_environment("CONN"):          # how much of the navmesh is joined together: islands by size
		var nr: NavigationRegion3D = sc.find_children("*", "NavigationRegion3D", true, false)[0]
		var sp3: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
		var floor := []                   # walkable floor samples: a 2 m grid, hit from above, room for a body
		var bx := AABB(Vector3(-80, -5, -50), Vector3(160, 30, 100))
		for gx in range(int(bx.position.x), int(bx.end.x), 2):
			for gz in range(int(bx.position.z), int(bx.end.z), 2):
				var top := 30.0
				for layer in 6:            # every surface down the column (the roof first, the floor under it ...)
					var rq := PhysicsRayQueryParameters3D.create(Vector3(gx, top, gz), Vector3(gx, -10, gz)); rq.collision_mask = 1
					var h := sp3.intersect_ray(rq)
					if h.is_empty(): break
					top = (h["position"] as Vector3).y - 0.05
					if (h["normal"] as Vector3).y < 0.8: continue
					var q := PhysicsShapeQueryParameters3D.new(); var cs := CapsuleShape3D.new(); cs.radius = 0.3; cs.height = 1.5; q.shape = cs
					q.transform = Transform3D(Basis(), (h["position"] as Vector3) + Vector3(0, 0.85, 0))
					if sp3.intersect_shape(q, 1).is_empty(): floor.append(h["position"])
		for spec in (OS.get_environment("NAVV") if OS.has_environment("NAVV") else "0.5,0.25").split(";"):
			var v := spec.split_floats(",")
			print("regions ", sc.find_children("*", "NavigationRegion3D", true, false).size(), " polys before ", nr.navigation_mesh.get_polygon_count())
			nr.navigation_mesh.agent_radius = v[0]; nr.navigation_mesh.agent_max_climb = v[1]; nr.bake_navigation_mesh(false)
			print("  polys after ", nr.navigation_mesh.get_polygon_count(), " baking ", nr.is_baking())
			for i in 30: await physics_frame
			reg = NavigationServer3D.map_get_regions(nmap)
			var cov := 0; var main_cov := 0
			var img := Image.create(320, 200, false, Image.FORMAT_RGB8); img.fill(Color(0.1, 0.1, 0.1))
			for fl in floor:
				var px := int((fl.x + 80) * 2); var pz := int((fl.z + 50) * 2)
				var shade := 1.0 if fl.y > 1.5 and fl.y < 3.5 else 0.0
				if shade > 0.0: img.fill_rect(Rect2i(px, pz, 4, 4), Color(0.8, 0.1, 0.1))
				var c := NavigationServer3D.map_get_closest_point(nmap, fl)
				if Vector2(c.x - fl.x, c.z - fl.z).length() < 0.8 and absf(c.y - fl.y) < 0.8:
					cov += 1
					var pth := NavigationServer3D.map_get_path(nmap, NavigationServer3D.map_get_closest_point(nmap, Vector3(-38.2, 2.5, -18.9)), c, true)
					if shade > 0.0: img.fill_rect(Rect2i(px, pz, 4, 4), Color(0.9, 0.8, 0.1))
					if pth.size() and pth[pth.size() - 1].distance_to(c) < 0.6: main_cov += 1; if shade > 0.0: img.fill_rect(Rect2i(px, pz, 4, 4), Color(0.1, 0.9, 0.2))
			var climb: float = v[1]
			if OS.has_environment("SHOTDIR"): img.resize(960, 600, Image.INTERPOLATE_NEAREST); img.save_png(OS.get_environment("SHOTDIR").path_join("navcov_%s.png" % spec.replace(",", "_")))
			var sps := [Vector3(-38.2, 2.5, -18.9), Vector3(-61.4, 2.5, 3.2), Vector3(25.2, 2.5, -14.9), Vector3(16.8, 2.5, 22.5), Vector3(-14.4, 2.5, 24.2), Vector3(53.3, 0.5, 34.9)]
			var linked := 0
			for a in sps:
				var ca := NavigationServer3D.map_get_closest_point(nmap, a); var cb := NavigationServer3D.map_get_closest_point(nmap, sps[0])
				var path := NavigationServer3D.map_get_path(nmap, cb, ca, true)
				if path.size() and path[path.size() - 1].distance_to(ca) < 0.6: linked += 1
			print("NAVV radius %.2f climb %.2f floor covered %d / %d (joined to spawn %d)  spawns joined %d / %d" % [v[0], v[1], cov, floor.size(), main_cov, linked, sps.size()])
			var pts := []
			for i in 160: pts.append(NavigationServer3D.region_get_random_point(reg[0], 1, false))
			var comp := []; var reps := []
			for p in pts:
				var found := -1
				for ci in reps.size():
					var path := NavigationServer3D.map_get_path(nmap, reps[ci], p, true)
					if path.size() and path[path.size() - 1].distance_to(p) < 0.6: found = ci; break
				if found < 0: reps.append(p); comp.append([p]); found = reps.size() - 1
				else: comp[found].append(p)
			var sizes := comp.map(func(c): return c.size()); sizes.sort(); sizes.reverse()
			print("CONN climb %.2f islands %d sizes %s" % [climb, comp.size(), sizes.slice(0, 12)])
			for c in comp:
				if c.size() >= 8: print("   island n=%d e.g. %s" % [c.size(), c.slice(0, 4).map(func(q): return (q as Vector3).snapped(Vector3.ONE * 0.1))])
		quit(); return
	for b in (bots if OS.has_environment("SPREAD") else []):
		var rp := home
		for k in 40:        # (only the part of the map joined to the spawns: not a shelf top nobody can get onto)
			var c := NavigationServer3D.region_get_random_point(reg[0], 1, false)
			var path := NavigationServer3D.map_get_path(nmap, home, c, true)
			if path.size() and path[path.size() - 1].distance_to(c) < 0.6: rp = c; break
		b.global_position = rp + Vector3(0, 0.3, 0); b.velocity = Vector3.ZERO
	print("SPREAD ", bots.map(func(b): return (b.global_position as Vector3).snapped(Vector3.ONE * 0.1)))
	var hist := {}; var stuck := {}; var flips := 0; var walk := 0.0; var still := 0.0; var tele := 0
	var prevdir := {}; var prevpos := {}; var tally := {"dead": 0.0, "fight": 0.0, "nogoal": 0.0, "stand": 0.0, "walk": 0.0, "air": 0.0}
	var flip_at := {}
	var trace := {}
	var fprev := {}; var fflip_at := {}; var fmode_prev := {}                   # STUCKDBG: a bot that stands still, step by step (4 s)
	var secs := int(OS.get_environment("SECS")) if OS.has_environment("SECS") else 60
	for step in secs * 4:
		for i in 15: await physics_frame
		if paused: print("MATCH OVER at %.0f s" % (step / 4.0)); break
		if OS.has_environment("SHOTDIR") and step in [100, 200, 300]:      # a look over a bot's shoulder (real match)
			var al: Array = bots.filter(func(o): return o.alive)
			if not al.is_empty():
				var o = al[step / 100 % al.size()]
				var fw: Vector3 = -(o.global_transform.basis.z as Vector3); fw.y = 0.0
				pl.visible = true; pl.global_position = o.global_position - fw.normalized() * 3.5; pl.face(o.global_position + fw * 6.0)
				for i in 4: await process_frame
				root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTDIR").path_join("wh_tdm_%d.png" % step))
				pl.global_position = Vector3(0, -300, 0); pl.visible = false
		for b in trace.keys():
			if trace[b] <= 0 or not b.alive: continue
			trace[b] -= 1
			var pth: PackedVector3Array = b._agent.get_current_navigation_path(); var pi: int = b._agent.get_current_navigation_path_index()
			print("  TRACE %s pos %s vel %s next %s pi %d/%d tgt %s goal %s side %.2f tries %d fight %s jump %s floor %s paused %s ts %.2f pp %s" % [b.name, b.global_position.snapped(Vector3.ONE * 0.01), Vector2(b.velocity.x, b.velocity.z).snapped(Vector2.ONE * 0.1), b._agent.get_next_path_position().snapped(Vector3.ONE * 0.01), pi, pth.size(), b._agent.target_position.snapped(Vector3.ONE * 0.1), b._goal.snapped(Vector3.ONE * 0.1), b._side_t, b._tries, b._engaged(), b._jump.size(), b.is_on_floor(), paused, Engine.time_scale, b.is_physics_processing()])
		for b in bots:
			if not b.alive: tally["dead"] += 0.25; hist.erase(b); prevdir.erase(b); prevpos.erase(b); continue
			if b._engaged():
				tally["fight"] += 0.25
				# in a fight with no line of fire and not getting anywhere: pressed against something (a cover spot
				# it cannot get to - on a container top)
				if prevpos.has(b) and (prevpos[b] as Vector3).distance_to(b.global_position) < 0.3 and not b._los_cached():
					tally["fight_stuck"] = float(tally.get("fight_stuck", 0.0)) + 0.25
					if OS.has_environment("FIGHTDBG") and int(tally["fight_stuck"] * 4) % 12 == 1:
						print("  fight-stuck %s cover %s peek %s tgt %s" % [b.global_position.snapped(Vector3.ONE * 0.1), b._cover.snapped(Vector3.ONE * 0.1), b._peek.snapped(Vector3.ONE * 0.1), (b._target.global_position as Vector3).snapped(Vector3.ONE * 0.1) if b._target else "-"])
				prevpos[b] = b.global_position
				# turning back and forth in a fight (strafe flips): counted on their own, by place
				var fv := Vector2(b.velocity.x, b.velocity.z)
				if fv.length() > 0.5:
					if fprev.has(b) and (fprev[b] as Vector2).dot(fv.normalized()) < -0.3:
						tally["fight_flips"] = int(tally.get("fight_flips", 0)) + 1
						tally["ff_" + String(b.fmode) + "<-" + String(fmode_prev.get(b, ""))] = int(tally.get("ff_" + String(b.fmode) + "<-" + String(fmode_prev.get(b, "")), 0)) + 1
						var fk2 := "%d,%d,%d" % [int(b.global_position.x / 3), int(b.global_position.y / 2), int(b.global_position.z / 3)]
						fflip_at[fk2] = int(fflip_at.get(fk2, 0)) + 1
					fprev[b] = fv.normalized(); fmode_prev[b] = b.fmode
				hist.erase(b); prevdir.erase(b); continue
			if not b.is_on_floor(): tally["air"] += 0.25
			if b._goal == Vector3.INF: tally["nogoal"] += 0.25
			elif Vector2(b.velocity.x, b.velocity.z).length() < 0.5: tally["stand"] += 0.25
			else: tally["walk"] += 0.25
			# jammed: wants to walk, hardly moves, a teammate right against it
			if prevpos.has(b) and b._goal != Vector3.INF and (prevpos[b] as Vector3).distance_to(b.global_position) < 0.3:
				for o in bots:
					if o != b and o.alive and o.team == b.team and (o.global_position as Vector3).distance_to(b.global_position) < 1.1:
						tally["jam"] = float(tally.get("jam", 0.0)) + 0.25; break
			var p: Vector3 = b.global_position
			if prevpos.has(b) and (prevpos[b] as Vector3).distance_to(p) > 2.5:
				tele += 1     # (unstick: put onto its path)
				print("  TELE %s -> %s fell %s" % [(prevpos[b] as Vector3).snapped(Vector3.ONE * 0.1), p.snapped(Vector3.ONE * 0.1), b.velocity.y])
			prevpos[b] = p
			var v := Vector2(b.velocity.x, b.velocity.z)
			if v.length() > 0.5:
				walk += 0.25
				if prevdir.has(b) and (prevdir[b] as Vector2).dot(v.normalized()) < -0.3:
					flips += 1
					if OS.has_environment("FLIPDBG") and flips % 20 == 1:
						print("  flip %s v %s goal %s next %s side %.2f tries %d route %d near %s" % [p.snapped(Vector3.ONE * 0.1), v.snapped(Vector2.ONE * 0.1), b._goal.snapped(Vector3.ONE * 0.1), b._agent.get_next_path_position().snapped(Vector3.ONE * 0.1), b._side_t, b._tries, b.route_i, bots.filter(func(o): return o != b and o.alive and (o.global_position as Vector3).distance_to(p) < 1.2).size()])
					var fk := "%d,%d,%d" % [int(p.x / 3), int(p.y / 2), int(p.z / 3)]
					flip_at[fk] = int(flip_at.get(fk, 0)) + 1
				prevdir[b] = v.normalized()
			var h: Array = hist.get(b, []); h.append(p)
			if h.size() > 32: h.pop_front()
			hist[b] = h
			var goal: Vector3 = b._goal
			if goal != Vector3.INF and Vector2(goal.x - p.x, goal.z - p.z).length() > 2.5 and (h[0] as Vector3).distance_to(p) < 1.5 and h.size() == 32:
				still += 0.25
				var key := "%d,%d,%d" % [int(p.x / 3), int(p.y / 2), int(p.z / 3)]
				var by := ""
				for ci in b.get_slide_collision_count():
					var cc = b.get_slide_collision(ci).get_collider()
					if cc is CharacterBody3D: by = "BOT " + str(cc.name)
				if not stuck.has(key) and OS.has_environment("STUCKDBG") and trace.size() < 3: trace[b] = 16
				if not stuck.has(key): stuck[key] = [by, "route", b.route_i, p.snapped(Vector3.ONE * 0.1), "goal", goal.snapped(Vector3.ONE * 0.1), "next", b._agent.get_next_path_position().snapped(Vector3.ONE * 0.1), "fin", b._agent.is_navigation_finished(), "reach", b._agent.is_target_reachable()]
	print("WALK %.0f s  STILL(8s+) %.0f s  FLIPS %d  TELEPORTS %d  (unstick warps %d)" % [walk, still, flips, tele, BotPlayer.warps])
	print("TALLY ", tally)
	var fl := flip_at.keys(); fl.sort_custom(func(a, b): return flip_at[a] > flip_at[b])
	print("FLIP spots (cell 3x2x3 m): ", fl.slice(0, 10).map(func(k): return "%s x%d" % [k, flip_at[k]]))
	var ffl := fflip_at.keys(); ffl.sort_custom(func(a, b): return fflip_at[a] > fflip_at[b])
	print("FIGHT FLIP spots: ", ffl.slice(0, 10).map(func(k): return "%s x%d" % [k, fflip_at[k]]))
	print("STUCK spots %d" % stuck.size())
	for k in stuck: print("  ", stuck[k])
	Workshop.remove(wid)
	quit()
