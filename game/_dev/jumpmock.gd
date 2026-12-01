extends SceneTree
## mockup: where bots WOULD jump up (0.55..1.25 m ledges, the crate stairs) and drop down (1..4.5 m), found from the
## baked navmesh's open edges; drawn as markers, top-down + close-ups. MAP=<id> MODE=<scene>
var ups := []; var downs := []
func _initialize() -> void: _run()
func _edges(nm: NavigationMesh, xf: Transform3D) -> Array:
	var cnt := {}; var vs := nm.get_vertices()
	for i in nm.get_polygon_count():
		var poly := nm.get_polygon(i)
		for j in poly.size():
			var a := poly[j]; var b := poly[(j + 1) % poly.size()]
			var k := Vector2i(mini(a, b), maxi(a, b)); cnt[k] = int(cnt.get(k, 0)) + 1
	var out := []
	for k in cnt:
		if cnt[k] == 1: out.append([xf * vs[k.x], xf * vs[k.y]])
	return out
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var C = root.get_node("Controls")
	C.sel_map = OS.get_environment("MAP"); C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://%s.tscn" % OS.get_environment("MODE"))
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 60: await physics_frame
	var sc = current_scene
	for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = false
	var space: PhysicsDirectSpaceState3D = sc.get_world_3d().direct_space_state
	var map: RID = sc.get_world_3d().navigation_map
	var edges := []
	for r in sc.find_children("*", "NavigationRegion3D", true, false):
		edges += _edges((r as NavigationRegion3D).navigation_mesh, (r as NavigationRegion3D).global_transform)
	var ray := func(a: Vector3, b: Vector3) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1; return space.intersect_ray(q)
	for e in edges:
		var a: Vector3 = e[0]; var b: Vector3 = e[1]; var L := a.distance_to(b)
		var d := (b - a); d.y = 0; if d.length() < 0.01: continue
		var out := Vector3(d.z, 0, -d.x).normalized()
		for s in range(0, int(L / 1.0) + 1):
			var p := a.lerp(b, clampf((s + 0.5) / maxf(L, 1.0), 0, 1))
			for sgn in [1.0, -1.0]:
				var o: Vector3 = out * sgn
				var c := NavigationServer3D.map_get_closest_point(map, p - o * 0.4)
				if c.distance_to(p - o * 0.4) > 0.3: continue           # o must point off the mesh
				# straight ahead clear at chest height?
				var top := p + o * 0.9
				var h: Dictionary = ray.call(top + Vector3(0, 2.2, 0), top - Vector3(0, 6.0, 0))
				if h.is_empty() or (h["normal"] as Vector3).y < 0.7: continue
				var land: Vector3 = h["position"]; var dy := land.y - p.y
				var onmesh := NavigationServer3D.map_get_closest_point(map, land + o * 0.4)
				if onmesh.distance_to(land + o * 0.4) > 0.6: continue
				if dy > 0.6 and dy < 1.25:
					if (ray.call(p + Vector3(0, 0.3, 0), p + Vector3(0, 0.3, 0) + o * 0.3) as Dictionary).is_empty(): pass
					ups.append([p, land])
				elif dy < -1.0 and dy > -4.5:
					if not (ray.call(p + Vector3(0, 1.0, 0), top + Vector3(0, 1.0, 0)) as Dictionary).is_empty(): continue   # a railing / wall in the way
					downs.append([p, land])
	# keep only what opens a new way for someone who starts at a spawn: start reachable, end not already a short walk away.
	# Chains (crate -> crate -> roof) are found by adding the kept links and going again.
	var spawn: Vector3 = (sc.info["att"] as Array)[0] if "info" in sc and sc.info.has("att") else Vector3.ZERO
	var plen := func(a: Vector3, b: Vector3) -> float:
		var pth := NavigationServer3D.map_get_path(map, a, b, true)
		if pth.is_empty() or pth[pth.size() - 1].distance_to(b) > 0.8: return INF
		var L := 0.0
		for i in range(1, pth.size()): L += pth[i - 1].distance_to(pth[i])
		return L
	var cands := []
	for u in ups: cands.append([u[0], u[1], "up"])
	for dn in downs: cands.append([dn[0], dn[1], "down"])
	var kept := []
	for it in 4:
		var added := 0
		for c in cands:
			if c in kept: continue
			if plen.call(spawn, c[0]) == INF: continue
			var direct: float = plen.call(c[0], c[1])
			if direct < 6.0 + (c[0] as Vector3).distance_to(c[1]) * 3.0: continue
			var l := NavigationLink3D.new(); l.start_position = c[0]; l.end_position = c[1]; l.bidirectional = false; sc.add_child(l)
			kept.append(c); added += 1
		for f in 3: await physics_frame
		if added == 0: break
	ups = kept.filter(func(c): return c[2] == "up"); downs = kept.filter(func(c): return c[2] == "down")
	# thin out: one marker per 2.5 m
	var thin := func(arr: Array) -> Array:
		var keep := []
		for x in arr:
			var ok := true
			for k in keep: if (k[0] as Vector3).distance_to(x[0]) < 4.0: ok = false; break
			if ok: keep.append(x)
		return keep
	ups = thin.call(ups); downs = thin.call(downs)
	print("MAP %s: jump-up spots %d, drop-down spots %d, crate routes %d" % [C.sel_map, ups.size(), downs.size(), MapPlan.route_spots.size()])
	var mk := func(p: Vector3, col: Color, r: float) -> void:
		var m := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = r; s.height = r * 2; m.mesh = s
		var mat := StandardMaterial3D.new(); mat.albedo_color = col; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.no_depth_test = true
		m.material_override = mat; sc.add_child(m); m.global_position = p
	var line := func(a: Vector3, b: Vector3, col: Color) -> void:
		var im := ImmediateMesh.new(); var m := MeshInstance3D.new(); m.mesh = im
		var mat := StandardMaterial3D.new(); mat.albedo_color = col; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.no_depth_test = true
		im.surface_begin(Mesh.PRIMITIVE_LINES, mat); im.surface_add_vertex(a); im.surface_add_vertex(b); im.surface_end(); sc.add_child(m)
	for u in ups: mk.call(u[0] + Vector3(0, 0.3, 0), Color(0.2, 0.95, 0.4), 0.35); line.call(u[0] + Vector3(0, 0.3, 0), u[1] + Vector3(0, 0.3, 0), Color(0.2, 0.95, 0.4))
	for dn in downs: mk.call(dn[0] + Vector3(0, 0.3, 0), Color(1.0, 0.55, 0.1), 0.35); line.call(dn[0] + Vector3(0, 0.3, 0), dn[1] + Vector3(0, 0.1, 0), Color(1.0, 0.55, 0.1))
	for r in MapPlan.route_spots: mk.call((r["p"] as Vector3) + Vector3(0, 0.5, 0), Color(0.3, 0.6, 1.0), 0.6)
	var cam := Camera3D.new(); sc.add_child(cam); cam.current = true
	var b: Rect2 = sc._bounds if "_bounds" in sc else Rect2(-35, -35, 70, 70)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = maxf(b.size.x, b.size.y) * 1.05
	cam.global_position = Vector3(b.get_center().x, 60, b.get_center().y); cam.rotation_degrees = Vector3(-90, 0, 0)
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/jm_%s_top.png" % C.sel_map)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 60
	var k := 0
	var by_rise := func(arr: Array, hi: bool) -> Array:
		var a := arr.duplicate(); a.sort_custom(func(x, y): return absf(x[1].y - x[0].y) > absf(y[1].y - y[0].y) if hi else absf(x[1].y - x[0].y) < absf(y[1].y - y[0].y)); return a
	for pick in [by_rise.call(ups, true), by_rise.call(downs, true)]:
		var done := false
		for t in pick:
			if done: break
			var p: Vector3 = t[0]; var l: Vector3 = t[1]; var dir := (l - p); dir.y = 0; dir = dir.normalized()
			var mid := (p + l) * 0.5 + Vector3(0, 0.6, 0)
			for side in [1.0, -1.0]:
				var cp: Vector3 = mid - dir * 4.5 + dir.cross(Vector3.UP) * 3.5 * side + Vector3(0, 2.8, 0)
				var q := PhysicsRayQueryParameters3D.create(mid, cp); if not space.intersect_ray(q).is_empty(): continue
				var q2 := PhysicsRayQueryParameters3D.create(cp, cp + Vector3(0, 30, 0)); if not space.intersect_ray(q2).is_empty(): continue
				cam.global_position = cp; cam.look_at(mid, Vector3.UP)
				for i2 in 6: await process_frame
				root.get_viewport().get_texture().get_image().save_png("/tmp/jm_%s_c%d.png" % [C.sel_map, k]); k += 1; done = true; break
	quit()
