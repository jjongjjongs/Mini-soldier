extends SceneTree
## navmesh islands: connected pieces of the baked mesh, smallest first (a car roof / crate top a zombie can be left on)
## -- <map id> [max area to list, m2]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var C = root.get_node("Controls"); C.reset(); C.sel_map = a[0]; C.wave_mode = 0
	change_scene_to_file("res://Main.tscn")
	for i in 120: await physics_frame
	var lim := float(a[1]) if a.size() > 1 else 12.0
	for r in current_scene.find_children("*", "NavigationRegion3D", true, false):
		var nm: NavigationMesh = (r as NavigationRegion3D).navigation_mesh
		if nm == null: continue
		var vs := nm.get_vertices(); var par := {}
		var find := func(x): 
			while par[x] != x: par[x] = par[par[x]]; x = par[x]
			return x
		for i in vs.size(): par[i] = i
		var key := {}
		for i in vs.size():       # weld equal positions
			var k := Vector3i(vs[i] * 20.0)
			if key.has(k): par[i] = key[k]
			else: key[k] = i
		for p in nm.get_polygon_count():
			var pl := nm.get_polygon(p)
			for j in range(1, pl.size()):
				var ra = find.call(pl[0]); var rb = find.call(pl[j])
				if ra != rb: par[ra] = rb
		var area := {}; var cen := {}
		for p in nm.get_polygon_count():
			var pl := nm.get_polygon(p); var rt = find.call(pl[0]); var ar := 0.0
			for j in range(1, pl.size() - 1): ar += (vs[pl[j]] - vs[pl[0]]).cross(vs[pl[j + 1]] - vs[pl[0]]).length() * 0.5
			area[rt] = float(area.get(rt, 0.0)) + ar; cen[rt] = vs[pl[0]]
		var small := 0
		for rt in area:
			if area[rt] < lim: small += 1; print("  island %.1f m2 at %s" % [area[rt], (cen[rt] as Vector3).snapped(Vector3.ONE * 0.1)])
		print("NAV %s: %d pieces, %d under %.0f m2" % [a[0], area.size(), small, lim])
	quit()
