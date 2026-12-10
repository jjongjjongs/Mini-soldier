extends SceneTree
## bomb mode from above (the real match, bots only): where the defenders walk (dots) and look (lines) while they wait,
## then while they look for the planted bomb (lighter dots). Pictures <out>_wait.png / <out>_search.png
## -- <map> <out> [diff] [site A|B|mid]
var sc: Node
var cam: Camera3D
var cols := [Color(0.3, 0.6, 1.0), Color(0.3, 1.0, 0.6), Color(1.0, 0.85, 0.3), Color(1.0, 0.45, 0.9), Color(0.5, 1.0, 1.0)]
func _initialize() -> void: _run()
func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = c; m.no_depth_test = true
	m.render_priority = 10
	return m
func _dot(p: Vector3, c: Color, r: float) -> void:
	var mi := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2.0; mi.mesh = sm; mi.material_override = _mat(c)
	sc.add_child(mi); mi.global_position = Vector3(p.x, 40.0, p.z)
func _line(p: Vector3, yaw: float, c: Color, L: float) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.3, 0.1, L); mi.mesh = bm; mi.material_override = _mat(c)
	sc.add_child(mi); mi.global_position = Vector3(p.x, 40.0, p.z) + Vector3(-sin(yaw), 0, -cos(yaw)) * L * 0.5; mi.rotation.y = yaw
func _shot(path: String) -> void:
	for c in sc.get_children() + root.get_children():
		if c is CanvasLayer: c.visible = false
	var we := sc.find_children("*", "WorldEnvironment", true, false)
	for w in we:
		if w.environment: w.environment.fog_enabled = false; w.environment.volumetric_fog_enabled = false
	var k2 := 0
	for b in sc.bots:
		if b.team == sc.att_team: continue
		print("  def ", k2, " alive ", b.alive, " at ", b.global_position.snapped(Vector3.ONE * 0.1), " obj ", b.objective.snapped(Vector3.ONE * 0.1), " looks ", b.post_looks.size()); k2 += 1
	for i in 3: await process_frame
	root.get_texture().get_image().save_png(path)
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = a[0]; C.bot_diff = a[2] if a.size() > 2 else "vet"; C.team_size = 5
	change_scene_to_file("res://BombMode.tscn")
	for i in 20: await process_frame
	sc = current_scene
	Engine.time_scale = 3.0
	var out: String = a[1]
	var tick := 0; var done_wait := false; var live_t := 0.0; var plant_t := -1.0; var marks := 0
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 74.0; cam.far = 300.0; sc.add_child(cam)
	while true:
		await physics_frame
		if sc.state == "live" and sc.player.alive: sc.player.invuln_t = 0.0; sc.player.hit(999, false, null)
		var ca: Vector3 = sc._site_center("A"); var cb: Vector3 = sc._site_center("B")
		var mid := (ca + cb) * 0.5
		cam.global_position = Vector3(mid.x, 120.0, mid.z); cam.rotation_degrees = Vector3(-90, 0, 0); cam.current = true
		cam.size = maxf(70.0, ca.distance_to(cb) * 1.45)
		if marks == 0 and sc.state == "live":
			marks = 1
			for s in [["A", ca], ["B", cb]]:
				var l := Label3D.new(); l.text = s[0]; l.font_size = 200; l.pixel_size = 0.03; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
				l.modulate = Color(1.0, 0.5, 0.1); sc.add_child(l); l.global_position = Vector3((s[1] as Vector3).x, 41.0, (s[1] as Vector3).z)
		if sc.state != "live": 
			if live_t > 0.0 and sc.state == "end": break
			continue
		live_t += 1.0 / 60.0; tick += 1
		# HOLD=<s>: the attackers stay at their start for that long, so the defenders' waiting can be drawn
		var hold := float(OS.get_environment("HOLD")) if OS.has_environment("HOLD") else 0.0
		for b in sc.bots:
			if b.team == sc.att_team: b.process_mode = Node.PROCESS_MODE_DISABLED if live_t < hold else Node.PROCESS_MODE_INHERIT
			if b.team == sc.att_team and hold > 0.0:        # (kept far away meanwhile: nobody sees or hears them)
				if live_t < hold: b.invuln_t = 1.0; b.global_position = Vector3(900, 300, 900)
				elif not b.has_meta("back"): b.set_meta("back", 1); b.respawn_at(sc.spawn_for(sc.att_team) + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
		var planted: bool = sc.bomb_state == "planted"
		if planted and plant_t < 0.0:
			plant_t = live_t
			if not done_wait: done_wait = true; await _shot(out + "_wait.png")
			_dot(sc.bomb_pos, Color(1, 0.1, 0.1), 1.0)
		var k := 0
		for b in sc.bots:
			if b.team == sc.att_team: continue
			var c: Color = cols[k % cols.size()]; k += 1
			if not b.alive: continue
			if planted: c = c.lerp(Color.WHITE, 0.55)
			if tick % 20 == 0: _dot(b.global_position, c, 0.55 if not planted else 0.4)
			if tick % 75 == 0 and Vector2(b.velocity.x, b.velocity.z).length() < 0.2: _line(b.global_position, b.rotation.y, c, 7.0)
		if not done_wait and live_t > (hold + 6.0 if hold > 0.0 else 55.0): done_wait = true; await _shot(out + "_wait.png")
		if planted and live_t - plant_t > 14.0: break
	if not done_wait: await _shot(out + "_wait.png")
	await _shot(out + "_search.png")
	print("why ", sc._banner.text, " att ", sc.att_team, " player team ", sc.player.team)
	for b in sc.bots: print("   bot team ", b.team, " alive ", b.alive, " ", b.global_position.snapped(Vector3.ONE * 0.1), " pm ", b.process_mode)
	print("live ", live_t, " planted at ", plant_t, " known ", sc.get("bomb_known"))
	quit()
