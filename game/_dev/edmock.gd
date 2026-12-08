extends SceneTree
## backgrounds for the editor mockups: the real 제작 · 맵 screen (settings closed), the same with one object selected,
## a wireframe render, and each object's on-screen box (JSON) so the mockup overlays line up.
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/em_%s.png" % n)
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var objs := [
		["container", -6.0, 0.0, -3.0, 0.0, 1.0, "", 1], ["container", -4.6, 0.0, -1.6, 0.0, 1.0, "", 1],   # 0,1 overlap
		["container", 6.0, 0.0, 2.0, 90.0, 1.0, "", 1],
		["wall_jersey", -1.5, 0.0, 4.0, 0.0, 1.0, "", 1], ["wall_jersey", 1.5, 0.0, 4.0, 0.0, 1.0, "", 1], ["wall_jersey", 4.5, 0.0, 4.0, 0.0, 1.0, "", 1],
		["crate", 0.0, 0.0, -2.0, 15.0, 1.0, "", 1], ["crate", 1.4, 0.0, -2.3, 0.0, 1.0, "", 1], ["crate", 0.7, 0.0, -0.9, 40.0, 1.0, "", 1],
		["sp_red", -12.0, 0.0, 8.0, 0.0, 1.0, "", 0], ["sp_blue", 12.0, 0.0, -8.0, 0.0, 1.0, "", 0]]
	var wid: String = Workshop.save_item("map", "시안 바탕", {"size": 40, "w": 40, "h": 40, "shape": "rect", "floor": "conc", "theme": "city", "objs": objs}, "")
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", wid)
	for i in 30: await process_frame
	var me: MapEditor = null
	for n in current_scene.find_children("*", "MapEditor", true, false): me = n
	me._right_open = false; me._layout()
	me._target = Vector3(0, 0, 0); me._place_cam()
	await _shot("base")
	var rects := []
	for i in me._nodes.size():
		var nd = me._nodes[i]
		if nd == null or not (nd is Node3D): rects.append(null); continue
		var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
		for mi in (nd as Node3D).find_children("*", "MeshInstance3D", true, false):
			var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			for k in 8:
				var p := me._cam.unproject_position(ab.get_endpoint(k)); lo = lo.min(p); hi = hi.max(p)
		rects.append([lo.x, lo.y, hi.x - lo.x, hi.y - lo.y, String(objs[i][0])])
	var f := FileAccess.open("/tmp/em_rects.json", FileAccess.WRITE); f.store_string(JSON.stringify(rects)); f.close()
	# 투시: every placed object see-through
	var meshes := []
	for nd in me._nodes:
		if nd is Node3D: meshes += (nd as Node3D).find_children("*", "MeshInstance3D", true, false)
	var xm := StandardMaterial3D.new(); xm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	xm.albedo_color = Color(0.95, 0.6, 0.3, 0.28); xm.cull_mode = BaseMaterial3D.CULL_DISABLED; xm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mi in meshes: (mi as MeshInstance3D).material_override = xm
	await _shot("xray")
	# 선만: the triangle edges as lines
	var lm := StandardMaterial3D.new(); lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lm.albedo_color = Color(1.0, 0.75, 0.45)
	for mi in meshes:
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var fv := m.mesh.get_faces()
		var pts := PackedVector3Array()
		for t in range(0, fv.size(), 3):
			pts.append_array([fv[t], fv[t + 1], fv[t + 1], fv[t + 2], fv[t + 2], fv[t]])
		var am := ArrayMesh.new(); var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = pts
		am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr); am.surface_set_material(0, lm)
		var li := MeshInstance3D.new(); li.mesh = am; m.get_parent().add_child(li); li.transform = m.transform
		m.visible = false
	await _shot("wire")
	for mi in meshes: (mi as MeshInstance3D).visible = true; (mi as MeshInstance3D).material_override = null
	me._sel = 6; me._update_sel()
	await _shot("sel")
	Workshop.remove(wid)
	quit()
