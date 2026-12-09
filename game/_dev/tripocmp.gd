extends SceneTree
## Tripo 업로드 모델 vs 게임 모델: side by side, same height, front / side / back.  args: <file.glb> <res://Body.glb> <out.png>
func _initialize() -> void: _run()
func _ab(n: Node) -> AABB:
	var ab := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).get_aabb(); ab = b if first else ab.merge(b); first = false
	return ab
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1500, 760)
	var w := Node3D.new(); root.add_child(w)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.36, 0.42, 0.48)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.8, 0.85); e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; we.environment = e; w.add_child(we)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-45, 35, 0); l.light_energy = 1.3; l.shadow_enabled = true; w.add_child(l)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.45, 0.45, 0.42); fl.material_override = fm; w.add_child(fl)
	var doc := GLTFDocument.new(); var st := GLTFState.new(); doc.append_from_file(a[0], st)
	var t: Node3D = doc.generate_scene(st); w.add_child(t)
	var g: Node3D = (load(a[1]) as PackedScene).instantiate(); w.add_child(g)
	await process_frame
	var ga := _ab(g); var H := ga.size.y
	var ta := _ab(t); var k := H / ta.size.y; t.scale = Vector3.ONE * k
	t.position = Vector3(H * 0.32 - ta.get_center().x * k, -ta.position.y * k, -ta.get_center().z * k)
	g.position = Vector3(-H * 0.32 - ga.get_center().x, -ga.position.y, -ga.get_center().z)
	print("game H=%.2f  tripo raw H scaled to match" % H)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 32; cam.current = true
	var imgs := []
	for ang in [0.0, 90.0, 180.0]:
		t.rotation_degrees.y = ang; g.rotation_degrees.y = ang
		cam.position = Vector3(0, H * 0.55, H * 2.3); cam.look_at(Vector3(0, H * 0.5, 0))
		for i in 6: await process_frame
		imgs.append(root.get_viewport().get_texture().get_image())
	var out := Image.create(2700, 760, false, Image.FORMAT_RGBA8)
	for i in 3:
		var im: Image = imgs[i]; im.convert(Image.FORMAT_RGBA8)
		out.blit_rect(im, Rect2i(300, 0, 900, 760), Vector2i(i * 900, 0))
	out.save_png(a[2]); quit()
