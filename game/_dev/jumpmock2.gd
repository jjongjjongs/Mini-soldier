extends SceneTree
## mockup: 점프맵 2 「시계탑」 - a course spiralling up round a clock tower over a lava floor, blocks only (layout + gimmicks)
var W: Node3D
func _initialize() -> void: _run()
func mat(c: Color, glow := 0.0, a := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(c.r, c.g, c.b, a); m.roughness = 0.7
	if glow > 0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	if a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
func box(p: Vector3, s: Vector3, c: Color, glow := 0.0, a := 1.0, rot := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; mi.mesh = b; mi.material_override = mat(c, glow, a)
	mi.position = p; mi.rotation.y = rot; W.add_child(mi); return mi
func cyl(p: Vector3, r: float, h: float, c: Color, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := CylinderMesh.new(); b.top_radius = r; b.bottom_radius = r; b.height = h; mi.mesh = b
	mi.material_override = mat(c, glow); mi.position = p; W.add_child(mi); return mi
func tag(p: Vector3, t: String, c := Color(1, 1, 1), fs := 96) -> void:
	var l := Label3D.new(); l.text = t; l.font_size = fs; l.pixel_size = 0.01; l.outline_size = 18; l.modulate = c; l.outline_modulate = Color(0, 0, 0, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.position = p; W.add_child(l)
func at(ang_deg: float, r: float, y: float) -> Vector3: return Vector3(cos(deg_to_rad(ang_deg)) * r, y, sin(deg_to_rad(ang_deg)) * r)
func pad(p: Vector3, s: Vector3, c: Color) -> void: box(p - Vector3(0, s.y * 0.5, 0), s, c)
func cp(p: Vector3, n: int) -> void:
	pad(p, Vector3(3.2, 0.5, 3.2), Color("2fbf5b")); cyl(p + Vector3(0, 1.4, 0), 0.08, 2.8, Color(0.9, 0.9, 0.9)); box(p + Vector3(0.45, 2.5, 0), Vector3(0.8, 0.5, 0.05), Color("2fbf5b"), 1.0)
	tag(p + Vector3(0, 3.6, 0), "CP %d" % n, Color("7dff9a"), 70)
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	W = Node3D.new(); root.add_child(W)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.45, 0.62, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.75, 0.8); e.ambient_light_energy = 0.8
	e.fog_enabled = true; e.fog_light_color = Color(0.62, 0.72, 0.9); e.fog_density = 0.004; we.environment = e; W.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); sun.shadow_enabled = true; W.add_child(sun)
	# lava sea + the tower
	box(Vector3(0, -6, 0), Vector3(140, 1, 140), Color(0.85, 0.2, 0.04), 0.35)
	cyl(Vector3(0, 14, 0), 6.0, 46, Color(0.62, 0.5, 0.42))
	for k in 12: box(at(k * 30.0, 6.05, 8 + (k % 3) * 9), Vector3(0.6, 1.2, 0.6), Color(0.3, 0.22, 0.18))     # windows
	var face := cyl(Vector3(0, 30, 6.1), 4.0, 0.3, Color(0.96, 0.93, 0.85)); face.rotation_degrees.x = 90
	box(Vector3(0, 31.2, 6.35), Vector3(0.25, 2.6, 0.1), Color(0.15, 0.12, 0.1)); var mh := box(Vector3(0.8, 30, 6.35), Vector3(1.8, 0.2, 0.1), Color(0.15, 0.12, 0.1))
	cyl(Vector3(0, 37.5, 0), 6.6, 0.8, Color(0.4, 0.3, 0.25))
	# start
	var s0 := at(0, 16, 0); pad(s0, Vector3(7, 1, 7), Color("e9e4d8")); tag(s0 + Vector3(0, 3, 0), "출발", Color(1, 1, 1), 110)
	# ① 톱니바퀴: turning discs (ride them round)
	for k in 4:
		var p := at(18 + k * 13, 15.5, 0.8 + k * 0.9)
		cyl(p - Vector3(0, 0.2, 0), 1.7, 0.4, Color("c98a2c"))
		for t in 10: box(p + Vector3(cos(TAU * t / 10.0) * 1.8, -0.2, sin(TAU * t / 10.0) * 1.8), Vector3(0.35, 0.4, 0.35), Color("a06a1e"), 0.0, 1.0, TAU * t / 10.0)
	tag(at(36, 15.5, 6), "① 톱니바퀴 (돌아가는 발판)", Color("ffd27a"))
	cp(at(78, 15, 4.6), 1)
	# ② 빨간 바닥: kill bricks on the path
	for k in 5:
		var p := at(92 + k * 11, 14.5, 4.6 + k * 0.7)
		pad(p, Vector3(2.4, 0.4, 2.4), Color("ff9a3c"))
		if k % 2 == 1: box(p + Vector3(0, 0.04, 0), Vector3(2.4, 0.1, 0.7), Color(1, 0.1, 0.05), 2.0)
		if k < 4: box(at(97.5 + k * 11, 14.5, 4.6 + k * 0.7 + 0.15) - Vector3(0, 0.2, 0), Vector3(0.45, 0.25, 1.4), Color(1, 0.12, 0.06), 2.0, 1.0, deg_to_rad(-(97.5 + k * 11)))
	tag(at(112, 14.5, 10), "② 빨간 바닥 (닿으면 체크포인트로)", Color("ff8a70"))
	cp(at(152, 14.5, 9), 2)
	# ③ 회전 막대: round deck with a sweeping bar
	for k in 2:
		var p := at(170 + k * 22, 15, 9.5 + k * 1.2)
		cyl(p - Vector3(0, 0.25, 0), 3.2, 0.5, Color("3cc6c0"))
		cyl(p + Vector3(0, 0.6, 0), 0.25, 1.2, Color(0.25, 0.25, 0.3))
		box(p + Vector3(0, 0.7, 0), Vector3(6.2, 0.35, 0.35), Color(0.95, 0.2, 0.25), 0.6, 1.0, deg_to_rad(30 + k * 70))
	tag(at(181, 15, 15), "③ 회전 막대 (뛰어넘기)", Color("8ff6ef"))
	cp(at(214, 14.5, 12), 3)
	# ④ 깜빡이 발판: two sets switching every 1.5 s (pink on, blue fading out)
	for k in 6:
		var p := at(228 + k * 10, 14, 12.5 + k * 0.6)
		var on := k % 2 == 0
		pad(p, Vector3(2.0, 0.4, 2.0), Color("ff5fa8") if on else Color("3c8dff"))
		if not on: (W.get_child(W.get_child_count() - 1) as MeshInstance3D).material_override = mat(Color("3c8dff"), 0.0, 0.3)
	tag(at(252, 14, 19), "④ 깜빡이 발판 (1.5초마다 분홍 ↔ 파랑)", Color("ffa6d2"))
	cp(at(296, 14, 16.5), 4)
	# ⑤ 컨베이어 + 진자
	var c0 := at(312, 14, 16.8); var c1 := at(332, 14, 17.6)
	var mid := (c0 + c1) * 0.5; var L := c0.distance_to(c1)
	var belt := box(mid - Vector3(0, 0.2, 0), Vector3(L, 0.4, 2.2), Color(0.18, 0.18, 0.2)); belt.look_at(c1 - Vector3(0, 0.2, 0), Vector3.UP); belt.rotate_object_local(Vector3.UP, PI * 0.5)
	for k in 6: var ap := c0.lerp(c1, (k + 0.5) / 6.0); var ar := box(ap + Vector3(0, 0.02, 0), Vector3(0.9, 0.06, 0.25), Color(1, 0.85, 0.2), 0.8); ar.look_at(c0 + Vector3(0, 0.02, 0), Vector3.UP)
	for k in 2:
		var pv := c0.lerp(c1, 0.3 + k * 0.4) + Vector3(0, 5.5, 0)
		var arm := box(pv - Vector3(0, 2.4, 0), Vector3(0.15, 4.8, 0.15), Color(0.3, 0.3, 0.33)); arm.rotation.z = 0.5 * (1 if k == 0 else -1)
		box(pv - Vector3(0, 0, 0), Vector3(0.6, 0.6, 0.6), Color(0.3, 0.3, 0.33))
		var bob := box(pv + Vector3(sin(0.5 * (1 if k == 0 else -1)) * 4.6, -cos(0.5) * 4.6, 0), Vector3(1.4, 1.4, 1.4), Color(0.55, 0.55, 0.6))
	tag(at(322, 14, 24), "⑤ 거꾸로 컨베이어 + 진자", Color("d0d4ff"))
	cp(at(348, 14, 18.5), 5)
	# ⑥ 탑 벽 오르기: ledges stuck on the tower wall, round and up to the clock
	for k in 9:
		var a := 10.0 + k * 22.0
		var p := at(a, 7.6, 20 + k * 1.75)
		pad(p, Vector3(1.6, 0.35, 2.2), Color("f4efe6"))
		(W.get_child(W.get_child_count() - 1) as Node3D).rotation.y = -deg_to_rad(a)
	tag(at(80, 8, 33), "⑥ 탑 벽 오르기", Color(1, 1, 1))
	var gp := Vector3(0, 38.3, 0); cyl(gp + Vector3(0, 1.6, 0), 1.1, 1.8, Color("ffc83a"), 0.8); tag(gp + Vector3(0, 4.2, 0), "골 · 종 울리기", Color("ffd84a"), 110)
	# a soldier for scale on the start pad
	var S = load("res://soldier.gd"); var sd = S.new(); W.add_child(sd); sd.cosmetic = true; sd.setup(Color(0.95, 0.62, 0.24)); sd.position = s0; sd.scale = Vector3.ONE * 0.85
	var cam := Camera3D.new(); W.add_child(cam); cam.fov = 55; cam.current = true
	for v in [["1_overview", Vector3(46, 40, 42), Vector3(0, 13, 0)], ["2_other_side", Vector3(-48, 30, -30), Vector3(0, 14, 0)], ["3_stage34", at(205, 30, 22), at(220, 12, 13)], ["4_start", at(-8, 25, 6), at(30, 14, 2)]]:
		cam.look_at_from_position(v[1], v[2], Vector3.UP)
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/jm/%s.png" % v[0])
	quit()
