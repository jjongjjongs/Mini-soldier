extends SceneTree
## three layout ideas for 「무너진 다리」 (block-outs, zones open at waves 2 / 3 / 4 so every game length sees all of them)
var W: Node3D
func _initialize() -> void: _run()
func mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.85
	if glow > 0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	return m
func box(p: Vector3, s: Vector3, c: Color, rot := Vector3.ZERO, glow := 0.0) -> void:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; mi.mesh = b; mi.material_override = mat(c, glow); mi.position = p; mi.rotation_degrees = rot; W.add_child(mi)
func tag(p: Vector3, t: String, c := Color(1, 0.85, 0.5), fs := 110) -> void:
	var l := Label3D.new(); l.text = t; l.font_size = fs; l.pixel_size = 0.014; l.outline_size = 22; l.modulate = c; l.outline_modulate = Color(0, 0, 0, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.position = p; W.add_child(l)
func gate(p: Vector3, s: Vector3) -> void:
	box(p, s, Color("6b4a2c")); box(p + Vector3(0, 0.3, 0), s + Vector3(0.06, -2.6, 0.06), Color("f2c21a"), Vector3.ZERO, 0.6)
func zspawn(p: Vector3) -> void: box(p, Vector3(3, 0.15, 3), Color(0.45, 0.9, 0.3), Vector3.ZERO, 0.8)
func start(p: Vector3) -> void: box(p, Vector3(2.5, 0.15, 2.5), Color(0.3, 0.85, 1.0), Vector3.ZERO, 0.8)
const CONC := Color("8e8c86"); const ASPH := Color("44464a"); const DIRT := Color("6d5c46"); const GRASS := Color("56633e"); const WATER := Color("2f5e6e")
func gorge() -> void:
	box(Vector3(0, -1.5, 0), Vector3(28, 1, 80), WATER, Vector3.ZERO, 0.1)
	for sx in [-1, 1]:
		box(Vector3(sx * 30, 2.5, 0), Vector3(32, 7, 80), DIRT.darkened(0.15)); box(Vector3(sx * 30, 6.05, 0), Vector3(32, 0.1, 80), GRASS)
		box(Vector3(sx * 15.5, 2.5, 0), Vector3(3, 7.2, 80), DIRT, Vector3(0, 0, sx * 28))
func deck(a: float, b: float, z := 0.0, w := 12.0) -> void:
	box(Vector3((a + b) * 0.5, 5.5, z), Vector3(b - a, 1.0, w), CONC); box(Vector3((a + b) * 0.5, 6.02, z), Vector3(b - a, 0.05, w - 2.5), ASPH)
	for s in [-1, 1]: box(Vector3((a + b) * 0.5, 6.6, z + s * (w * 0.5 - 0.3)), Vector3(b - a, 1.2, 0.5), CONC.lightened(0.1))
func car(p: Vector3, yaw: float, c: Color) -> void: box(p + Vector3(0, 0.7, 0), Vector3(4.2, 1.4, 1.9), c, Vector3(0, yaw, 0))
func clear() -> void:
	for c in W.get_children(): if not (c is WorldEnvironment or c is DirectionalLight3D or c is Camera3D): c.queue_free()
func shoot(cam: Camera3D, name: String, views: Array) -> void:
	for v in views:
		cam.look_at_from_position(v[1], v[2], Vector3.UP)
		for i in 10: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/br2/%s_%s.png" % [name, v[0]])
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	W = Node3D.new(); root.add_child(W)
	var we := WorldEnvironment.new(); var e := Environment.new(); var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("2f3f66"); sm.sky_horizon_color = Color("e49a6a"); sky.sky_material = sm; e.sky = sky; e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("b8b0c0"); e.ambient_light_energy = 0.8; we.environment = e; W.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, -120, 0); sun.light_color = Color("ffd2aa"); sun.shadow_enabled = true; W.add_child(sun)
	var cam := Camera3D.new(); W.add_child(cam); cam.fov = 55; cam.current = true
	var top := ["top", Vector3(0.1, 95, 0), Vector3(0, 0, 0)]
	# ---------- A: 끊긴 끝에서 버티기 (linear: backs to the gap, the deck opens behind you)
	gorge(); deck(-40, -4); deck(8, 40)
	box(Vector3(2, 2.3, 0), Vector3(12, 0.8, 9), CONC, Vector3(0, 0, -28))                     # the fallen span hanging down
	for px in [-14, -24, 14]: box(Vector3(px, 2.0, 0), Vector3(2.2, 7, 8), CONC.darkened(0.1))
	start(Vector3(-8, 6.2, 0)); tag(Vector3(-8, 10, 0), "시작: 끊긴 끝", Color(0.6, 0.95, 1))
	car(Vector3(-16, 6, -3), 15, Color("8a2a24")); car(Vector3(-20, 6, 3), -10, Color("2c4a6e"))
	gate(Vector3(-24, 7.5, 0), Vector3(0.4, 3, 10)); tag(Vector3(-24, 11, 0), "웨이브 2 · 다리 중간")
	box(Vector3(-32, 7.6, -1), Vector3(10, 3, 2.6), Color("d8a428"), Vector3(0, 12, 0))         # bus
	gate(Vector3(-36, 7.5, 0), Vector3(0.4, 3, 10)); tag(Vector3(-37, 11, 0), "웨이브 3 · 요금소")
	for k in 3: box(Vector3(-44, 7.2, -4 + k * 4), Vector3(2, 2.4, 2), Color("c8c2b4"))
	box(Vector3(-20, 3.6, 7.5), Vector3(26, 0.3, 2), Color("777a80")); gate(Vector3(-10, 4.6, 7.5), Vector3(0.3, 2, 2))     # service catwalk under the deck edge
	tag(Vector3(-20, 3, 11), "웨이브 4 · 다리 아래 점검 통로", Color(1, 0.85, 0.5), 90)
	zspawn(Vector3(-46, 6.2, 0)); zspawn(Vector3(-30, 6.2, 9)); zspawn(Vector3(20, 6.2, 0))
	tag(Vector3(18, 10, 0), "건너편: 좀비가 뛰어내려 오지 못함 · 소리만", Color(0.7, 1, 0.6), 80)
	await shoot(cam, "A", [top, ["view", Vector3(4, 18, 26), Vector3(-22, 5, 0)]])
	clear(); await process_frame
	# ---------- B: 협곡 한 바퀴 (loop: start under the bridge, both banks, the deck joins them)
	gorge(); deck(-40, -2); deck(2, 40)
	box(Vector3(0, 5.5, 0), Vector3(4, 1, 3), CONC.darkened(0.2))                                  # a narrow broken link (planks across)
	for px in [-10, 10]: box(Vector3(px, 2.0, 0), Vector3(2.2, 7, 8), CONC.darkened(0.1))
	box(Vector3(0, -0.8, 12), Vector3(14, 0.6, 12), Color("9a8a6a")); start(Vector3(0, -0.4, 12)); tag(Vector3(0, 3, 12), "시작: 다리 아래 모래톱", Color(0.6, 0.95, 1))
	for k in 3: box(Vector3(-4 + k * 3, -0.1, 16), Vector3(2.2, 1.2, 1.4), Color("4a5a3a"))
	box(Vector3(-11, 2.6, 22), Vector3(3, 0.6, 12), DIRT, Vector3(32, 0, 0)); gate(Vector3(-11, 4.0, 15), Vector3(3, 3, 0.4)); tag(Vector3(-16, 8, 20), "웨이브 2 · 서쪽 둑 도로")
	box(Vector3(11, 2.6, -14), Vector3(3, 0.6, 12), DIRT, Vector3(-32, 0, 0)); gate(Vector3(11, 1.2, -8), Vector3(3, 3, 0.4)); tag(Vector3(17, 8, -18), "웨이브 3 · 동쪽 공사장")
	box(Vector3(24, 7.4, -14), Vector3(6, 2.6, 2.4), Color("2c5a8a")); box(Vector3(30, 7.4, -18), Vector3(6, 2.6, 2.4), Color("8a3a2a"))
	gate(Vector3(-4, 7.5, 0), Vector3(0.4, 3, 10)); gate(Vector3(4, 7.5, 0), Vector3(0.4, 3, 10)); tag(Vector3(0, 11, 0), "웨이브 4 · 다리 위가 두 둑을 이음")
	zspawn(Vector3(-36, 6.2, 30)); zspawn(Vector3(36, 6.2, -30)); zspawn(Vector3(0, -1.0, -30)); zspawn(Vector3(-38, 6.2, 0)); zspawn(Vector3(38, 6.2, 0))
	tag(Vector3(0, 2, -30), "강물에서 올라옴", Color(0.7, 1, 0.6), 80)
	await shoot(cam, "B", [top, ["view", Vector3(-34, 26, 40), Vector3(2, 0, 0)]])
	clear(); await process_frame
	# ---------- C: 아래에서 위로 (vertical: river camp -> slab -> pier platform -> deck + heli pad)
	gorge(); deck(-40, -8); deck(8, 40)
	box(Vector3(0, -0.8, 4), Vector3(16, 0.6, 18), Color("9a8a6a")); start(Vector3(2, -0.4, 8)); tag(Vector3(2, 3, 10), "시작: 강바닥 캠프", Color(0.6, 0.95, 1))
	for k in 3: box(Vector3(-2 + k * 3, -0.1, 10), Vector3(2.2, 1.2, 1.4), Color("4a5a3a"))
	box(Vector3(-2, 1.7, -2), Vector3(12, 0.8, 8), CONC, Vector3(0, 0, -20)); gate(Vector3(3.5, 0.9, -2), Vector3(0.4, 3, 8)); tag(Vector3(-2, 6, -2), "웨이브 2 · 무너진 경사판")
	box(Vector3(-8, 3.6, -8), Vector3(6, 0.4, 6), Color("777a80")); box(Vector3(-8, 2.0, 0), Vector3(2.4, 7, 8), CONC.darkened(0.1))
	gate(Vector3(-8, 4.9, -5), Vector3(6, 2.4, 0.4)); tag(Vector3(-8, 8, -9), "웨이브 3 · 교각 점검대")
	box(Vector3(-12, 5.0, -10), Vector3(4, 0.4, 2), Color("c8a040"), Vector3(0, 0, 18))
	gate(Vector3(-16, 7.5, -4), Vector3(0.4, 3, 8)); tag(Vector3(-26, 11, 0), "웨이브 4 · 다리 위 · 헬기 착륙장")
	box(Vector3(-30, 6.2, 0), Vector3(6, 0.4, 6), Color("33363a")); box(Vector3(-30, 6.42, 0), Vector3(3.5, 0.02, 3.5), Color("e8e4dc"))
	box(Vector3(22, 7.6, 1), Vector3(9, 3.2, 2.6), Color("e8e4dc"), Vector3(0, -25, 0))
	zspawn(Vector3(0, -1.0, 30)); zspawn(Vector3(0, -1.0, -30)); zspawn(Vector3(-38, 6.2, 0)); zspawn(Vector3(36, 6.2, 0))
	tag(Vector3(0, 2, 30), "강 위아래에서", Color(0.7, 1, 0.6), 80)
	await shoot(cam, "C", [top, ["view", Vector3(28, 18, 30), Vector3(-6, 2, -2)]])
	quit()
