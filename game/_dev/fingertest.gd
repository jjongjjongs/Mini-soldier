extends SceneTree
## rig check: the raw body, fingers curled 0 / 45 / 80 deg per joint, left hand from above / front / below.  -- <Name> <out.png>
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 150, 0); w.add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 0.8; we.environment = e; w.add_child(we)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 0.26
	var s: Node3D = load("res://assets/soldier/%sTripo.glb" % a[0]).instantiate(); w.add_child(s)
	var sk := s.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var out := Image.create(900, 900, false, Image.FORMAT_RGBA8)
	var row := 0
	for deg in [0.0, 45.0, 80.0]:
		for fn in ["Index", "Middle", "Ring", "Pinky"]:
			for seg in [2, 3, 4]:
				var b := sk.find_bone("%s%d.L" % [fn, seg])
				if b < 0: continue
				# curl about the knuckle line (the hand's across axis = world Z in the T-pose, palm down)
				var pg := sk.get_bone_global_rest(sk.get_bone_parent(b)).basis.get_rotation_quaternion() if seg == 2 else Quaternion()
				var rest := sk.get_bone_rest(b).basis.get_rotation_quaternion()
				var gr := sk.get_bone_global_rest(b).basis.get_rotation_quaternion()
				var q := Quaternion(Vector3(0, 0, 1), deg_to_rad(-deg))          # skeleton space
				sk.set_bone_pose_rotation(b, rest * (gr.inverse() * q * gr))
		for f in 3: await process_frame
		var h := (sk.global_transform * sk.get_bone_global_rest(sk.find_bone("Hand.L"))).origin
		var c := h + Vector3(0.06, -0.02, 0)
		var col := 0
		for v in [Vector3(0, 1, 0.001), Vector3(0, 0, -1), Vector3(0, -1, 0.001)]:
			cam.position = c + v; cam.look_at(c, Vector3(0, 0, -1) if absf(v.y) > 0.5 else Vector3.UP)
			for f in 3: await process_frame
			var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im.resize(300, 300)
			out.blit_rect(im, Rect2i(0, 0, 300, 300), Vector2i(col * 300, row * 300)); col += 1
		row += 1
	out.save_png(a[1]); quit()
