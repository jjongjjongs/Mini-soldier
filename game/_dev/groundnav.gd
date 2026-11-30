extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 20: await process_frame
	var d := {"w": 100, "h": 40, "size": 100, "shape": "rect", "floor": "conc", "theme": "city", "objs": [["sp_ffa", -46, 0, -16, 0, 1.0, "", 0], ["sp_ffa", 46, 0, 16, 0, 1.0, "", 0], ["sp_ffa", 6, 0, -16, 0, 1.0, "", 0]]}
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = d; me._rebuild()
	print(me.check())
	var map := me._objs_root.get_navigation_map()
	var nm: NavigationMesh = me._objs_root.navigation_mesh
	print("polys ", nm.get_polygon_count(), " verts ", nm.get_vertices().size())
	var cp := NavigationServer3D.map_get_closest_point(map, Vector3(-10, 0, -10))
	print("closest ", cp)
	for t in [Vector3(46, 0, 16), Vector3(6, 0, -16), Vector3(-30, 0, -16), Vector3(-10, 0, -16)]:
		var pth := NavigationServer3D.map_get_path(map, cp, t, true)
		print("to ", t, " end ", pth[pth.size() - 1] if pth.size() else "none", " n ", pth.size())
	var vs := nm.get_vertices(); var mn := Vector3(1e9, 1e9, 1e9); var mx := -mn
	for v in vs: mn = mn.min(v); mx = mx.max(v)
	print("nav bounds ", mn, " ", mx)
	for x in [-45, -30, -10, 10, 25, 30, 35, 45]:
		print("probe x ", x, " -> ", NavigationServer3D.map_get_closest_point(map, Vector3(x, 0, 0)))
	for pi in nm.get_polygon_count():
		var poly := nm.get_polygon(pi); var a := Vector3(1e9,1e9,1e9); var b := -a
		for k in poly: a = a.min(vs[k]); b = b.max(vs[k])
		print("poly ", pi, " ", a, " .. ", b)
	quit()
