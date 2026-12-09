extends SceneTree
## play an uploaded rigged glb's first animation and snap it from 4 sides.  -- <abs.glb> <out.png> [time]
func _initialize() -> void: _run()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 150, 0); w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -30, 0); l2.light_energy = 0.6; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.9, 0.9, 0.9); e.ambient_light_energy = 0.6; we.environment = e; w.add_child(we)
	var doc := GLTFDocument.new(); var st := GLTFState.new(); doc.append_from_file(a[0], st)
	var t: Node3D = doc.generate_scene(st); w.add_child(t)
	var ap: AnimationPlayer = t.find_children("*", "AnimationPlayer", true, false)[0] if t.find_children("*", "AnimationPlayer", true, false).size() > 0 else null
	if ap:
		var an: String = ap.get_animation_list()[0]; print("ANIM ", ap.get_animation_list(), " len ", ap.get_animation(an).length)
		ap.play(an); ap.seek(float(a[2]) if a.size() > 2 else 0.3, true); ap.pause()
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 30
	var out := Image.create(4 * 450, 600, false, Image.FORMAT_RGBA8)
	var c := Vector3(0, 0.55, 0)
	for col in 4:
		var ang := deg_to_rad(col * 90.0 + 180.0)
		cam.position = c + Vector3(sin(ang), 0.15, cos(ang)) * 2.6; cam.look_at(c)
		for i in 4: await process_frame
		var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
		out.blit_rect(im, Rect2i(im.get_width() / 2 - 225, im.get_height() / 2 - 300, 450, 600), Vector2i(col * 450, 0))
	out.save_png(a[1]); quit()
