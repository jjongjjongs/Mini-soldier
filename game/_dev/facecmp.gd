extends SceneTree
## face close-up: uploaded file (runtime load) vs the game asset (imported) vs the game Soldier wearing it.  -- <abs.glb> <res://Body.glb> <body id> <out.png>
func _initialize() -> void: _run()
func _ab(n: Node) -> AABB:
	var ab := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).get_aabb(); ab = b if first else ab.merge(b); first = false
	return ab
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-30, 20, 0); w.add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.9, 0.9, 0.9); e.ambient_light_energy = 0.7; we.environment = e; w.add_child(we)
	var doc := GLTFDocument.new(); var st := GLTFState.new(); doc.append_from_file(a[0], st)
	var t: Node3D = doc.generate_scene(st); w.add_child(t)
	var g: Node3D = (load(a[1]) as PackedScene).instantiate(); w.add_child(g)
	var s := Soldier.new(); s.body = a[2]; w.add_child(s); s.setup(Color(0.22, 0.36, 0.72)); s.set_weapon("knife")
	await process_frame
	var ta := _ab(t); var k := 1.0 / ta.size.y; t.scale = Vector3.ONE * k; t.position = Vector3(-ta.get_center().x * k, -ta.position.y * k, -ta.get_center().z * k)
	var ga := _ab(g); var kg := 1.0 / ga.size.y; g.scale = Vector3.ONE * kg; g.position = Vector3(-ga.get_center().x * kg, -ga.position.y * kg, -ga.get_center().z * kg)
	g.visible = false; s.visible = false
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 14
	var imgs := []
	for i in 3:
		t.visible = i == 0; g.visible = i == 1; s.visible = i == 2
		var hc := Vector3(0, 0.80, 0)
		if i == 2:
			for f in 20: s.drive(0.0, false); await process_frame
			var hb: int = s._tgt.find_bone("Head")
			hc = s._tgt.global_transform * s._tgt.get_bone_global_pose(hb).origin
			hc += Vector3(0, 0.10, 0)
			cam.fov = 14
		cam.position = hc + Vector3(0, float(OS.get_environment("FY")) if OS.get_environment("FY") != "" else 0.0, 0) + Vector3(0, 0, 1.0 if i < 2 else float(OS.get_environment('FZ') if OS.get_environment('FZ') != '' else '-1.6'))
		cam.look_at(hc)
		for f in 4: await process_frame
		var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); imgs.append(im)
	var W: int = imgs[0].get_width(); var H: int = imgs[0].get_height()
	var out := Image.create(W * 3, H, false, Image.FORMAT_RGBA8)
	for i in 3: out.blit_rect(imgs[i], Rect2i(0, 0, W, H), Vector2i(i * W, 0))
	out.save_png(a[3]); quit()
