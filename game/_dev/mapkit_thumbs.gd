extends SceneTree
## renders the 제작 · 맵 catalogue cards: assets/mapkit/thumbs/<id>.png (3/4 view, transparent background)
## pieces that read badly from the usual corner: [view direction, distance factor] (centred on their box)
## (+ the light's turn, + the point looked at: long pieces show their near end big rather than all of it thin)
const VIEW := {"bridge_stair": [Vector3(-0.9, 0.75, 0.75), 0.5, Vector3(-50, -120, 0), Vector3(3.6, 1.2, 0.0)]}
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	for sp in ["res://jump_piece.gd", "res://map_kit.gd"]: (load(sp) as GDScript).reload()   # (harness: compiled before the autoloads)
	var vp := SubViewport.new(); vp.size = Vector2i(160, 120); vp.transparent_bg = true; vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var cam := Camera3D.new(); cam.fov = 30; vp.add_child(cam)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-45, -35, 0); vp.add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.75, 0.78); we.environment = e; vp.add_child(we)
	for id in MapKit.meta():
		if MapKit.is_marker(id): continue
		if OS.has_environment("ONLY") and not (id in OS.get_environment("ONLY").split(",")): continue
		var n := MapKit.make([id, 0, 0, 0, 0, 1.0, "", false], true)
		vp.add_child(n)
		var s: Array = MapKit.info(id)["size"]
		var r := Vector3(float(s[0]), float(s[1]), float(s[2])).length() * 0.5
		var off: Array = MapKit.info(id).get("off", [0, 0])
		var c := Vector3(float(off[0]), float(MapKit.info(id).get("ymin", 0.0)) + float(s[1]) * 0.45, float(off[1])) if VIEW.has(id) else Vector3(0, float(s[1]) * 0.45, 0)
		var dist := r / tan(deg_to_rad(15.0)) * 1.05
		l.rotation_degrees = VIEW[id][2] if VIEW.has(id) and VIEW[id].size() > 2 else Vector3(-45, -35, 0)
		if VIEW.has(id): dist *= VIEW[id][1]
		if VIEW.has(id) and VIEW[id].size() > 3: c = VIEW[id][3]
		if VIEW.has(id):                                   # metal reads black without reflections on a clear background
			for g in n.find_children("*", "GeometryInstance3D", true, false):
				var gi := g as GeometryInstance3D
				if gi is MeshInstance3D:
					for si in (gi as MeshInstance3D).mesh.get_surface_count():
						var m := (gi as MeshInstance3D).get_active_material(si) as StandardMaterial3D
						if m: m = m.duplicate(); m.metallic = 0.15; (gi as MeshInstance3D).set_surface_override_material(si, m)
		cam.look_at_from_position(c + (VIEW[id][0] if VIEW.has(id) else Vector3(0.75, 0.55, 1.0)).normalized() * dist, c)
		for i in 6: await process_frame
		vp.get_texture().get_image().save_png("res://assets/mapkit/thumbs/%s.png" % id)
		n.queue_free()
	print("THUMBS done")
	quit()
