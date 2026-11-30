extends SceneTree
## 제작 guns: every body x a spread of part combinations, aiming - palm centre to grip / fore anchors (<= 0.04)
const COMBOS := [
	{"rc": "rc_ar", "hg": "hg_rail", "mz": "mz_flash", "st": "st_collapse", "sg": "sg_dot", "mg": "mg_curve", "fg": "fg_vert"},
	{"rc": "rc_smg", "hg": "hg_short", "mz": "mz_supp", "st": "st_fold", "sg": "sg_holo", "mg": "mg_straight", "fg": "fg_none"},
	{"rc": "rc_heavy", "hg": "hg_long", "mz": "mz_long", "st": "st_skeleton", "sg": "sg_scope", "mg": "mg_drum", "fg": "fg_angle"},
	{"rc": "rc_ar", "hg": "hg_long", "mz": "mz_long", "st": "st_skeleton", "sg": "sg_iron", "mg": "mg_straight", "fg": "fg_none"},
	{"rc": "rc_smg", "hg": "hg_rail", "mz": "mz_flash", "st": "st_collapse", "sg": "sg_dot", "mg": "mg_curve", "fg": "fg_vert"},
	{"rc": "rc_heavy", "hg": "hg_short", "mz": "mz_supp", "st": "st_fold", "sg": "sg_holo", "mg": "mg_drum", "fg": "fg_vert"},
]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var bodies: Array = ["rookie", "scout", "tech", "sniper", "heavy"] if a.is_empty() else [a[0]]
	for i in COMBOS.size():
		GunKit.defs["ws_t%d" % i] = {"base": "m4", "parts": COMBOS[i], "c_main": "#c2a26f", "c_acc": "#3c6fd8"}
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 150, 0); w.add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.9, 0.9, 0.9); e.ambient_light_energy = 0.6; we.environment = e; w.add_child(we)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 30
	var worst := 0.0
	for body in bodies:
		for i in COMBOS.size():
			var id := "ws_t%d" % i
			var s := Soldier.new(); s.body = body; w.add_child(s); s.setup(Color(0.22, 0.36, 0.72)); s.set_weapon(id)
			for f in 40:
				s.drive(0.0, true); await process_frame
			var hr: Vector3 = s.global_transform * ((s._bone_s(s._arm["Hand.R"]) + s._bone_s(s._arm["Middle2.R"])) * 0.5)
			var hl: Vector3 = s.global_transform * ((s._bone_s(s._arm["Hand.L"]) + s._bone_s(s._arm["Middle2.L"])) * 0.5)
			var g: Vector3 = s.global_transform * (s._gun_s * s._anchor("grip"))
			var fo: Vector3 = s.global_transform * (s._gun_s * s._anchor("fore"))
			worst = maxf(worst, maxf(hr.distance_to(g), hl.distance_to(fo)))
			print("GRIP %s %d R-grip %.3f L-fore %.3f  spec %s" % [body, i, hr.distance_to(g), hl.distance_to(fo), GunKit.spec(id)])
			var mid := (hr + hl) * 0.5
			cam.position = mid + Vector3(-1.5, 0.25, -0.2); cam.look_at(mid, Vector3.UP)
			for f in 4: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/gg_%s_%d.png" % [body, i])
			s.queue_free()
	print("WORST %.3f" % worst)
	quit()
