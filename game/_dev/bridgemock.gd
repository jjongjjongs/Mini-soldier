extends SceneTree
## mockup: 좀비 맵 「무너진 다리」 - a highway bridge over a river gorge whose middle span has fallen in. Block-out only
## (layout, heights, zones by wave), dusk light; a soldier and zombies for scale
var W: Node3D
func _initialize() -> void: _run()
func mat(c: Color, glow := 0.0, a := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(c.r, c.g, c.b, a); m.roughness = 0.85
	if glow > 0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	if a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
func box(p: Vector3, s: Vector3, c: Color, rot := Vector3.ZERO, glow := 0.0, a := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; mi.mesh = b; mi.material_override = mat(c, glow, a)
	mi.position = p; mi.rotation_degrees = rot; W.add_child(mi); return mi
func tag(p: Vector3, t: String, c := Color(1, 1, 1), fs := 90) -> void:
	var l := Label3D.new(); l.text = t; l.font_size = fs; l.pixel_size = 0.012; l.outline_size = 18; l.modulate = c; l.outline_modulate = Color(0, 0, 0, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.position = p; W.add_child(l)
func car(p: Vector3, yaw: float, c: Color, tilt := 0.0) -> void:
	box(p + Vector3(0, 0.55, 0), Vector3(4.2, 0.8, 1.9), c, Vector3(tilt, yaw, 0)); box(p + Vector3(0, 1.2, 0), Vector3(2.2, 0.6, 1.7), c.darkened(0.2), Vector3(tilt, yaw, 0))
func soldier(p: Vector3, yaw: float, zombie := false) -> void:
	var S = load("res://soldier.gd"); var s = S.new(); W.add_child(s); s.cosmetic = true
	if zombie: s.body = "zombie"
	s.setup(Color(0.95, 0.62, 0.24) if not zombie else Color(0.35, 0.55, 0.28)); s.position = p; s.rotation_degrees.y = yaw; s.scale = Vector3.ONE * 0.85
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	W = Node3D.new(); root.add_child(W)
	var we := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new(); sm.sky_top_color = Color("2f3f66"); sm.sky_horizon_color = Color("e49a6a"); sm.ground_horizon_color = Color("e49a6a"); sm.ground_bottom_color = Color("2a2a2a")
	sky.sky_material = sm; e.sky = sky; e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("a8a0b0"); e.ambient_light_energy = 0.7
	e.fog_enabled = true; e.fog_light_color = Color("c89a80"); e.fog_density = 0.006; we.environment = e; W.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-28, -120, 0); sun.light_color = Color("ffc79a"); sun.shadow_enabled = true; W.add_child(sun)
	var conc := Color("8e8c86"); var asph := Color("44464a"); var dirt := Color("6d5c46"); var grass := Color("56633e")
	# the gorge: river along z in the middle (x -14..14, 7 m down), banks either side at y 0
	box(Vector3(0, -1.5, 0), Vector3(28, 1, 90), Color("2f5e6e"), Vector3.ZERO, 0.15)           # water
	box(Vector3(3, -1.0, 6), Vector3(12, 0.6, 20), Color("9a8a6a"))                              # sandbar (west, under the span)
	box(Vector3(10, -0.6, -14), Vector3(8, 1.4, 20), dirt)                                       # east low bank: construction yard
	for sx in [-1, 1]:
		box(Vector3(sx * 30, 2.5, 0), Vector3(32, 7, 90), dirt.darkened(0.15))                 # banks (top y 0)
		box(Vector3(sx * 30, 6.05, 0), Vector3(32, 0.1, 90), grass)
		box(Vector3(sx * 15.5, 2.5, 0), Vector3(3, 7.2, 90), dirt, Vector3(0, 0, sx * 28))     # gorge walls (slope)
	# the bridge: deck along x at y 6, 14 m wide; piers; the middle span fallen
	for seg in [[-34, -6], [6, 34]]:
		var a: float = seg[0]; var b: float = seg[1]
		box(Vector3((a + b) * 0.5, 5.5, 0), Vector3(b - a, 1.0, 14), conc)
		box(Vector3((a + b) * 0.5, 6.02, 0), Vector3(b - a, 0.05, 11), asph)
		for side in [-1, 1]: box(Vector3((a + b) * 0.5, 6.6, side * 6.6), Vector3(b - a, 1.2, 0.5), conc.lightened(0.1))    # parapets
	for px in [-14, -6, 6, 14]: box(Vector3(px, 2.0, 0), Vector3(2.2, 7, 9), conc.darkened(0.1))                            # piers
	# fallen span: a slab from the west deck end down to the sandbar (the way down), a broken piece lying in the water
	box(Vector3(0, 2.65, 3.0), Vector3(13.8, 0.8, 7.5), conc, Vector3(0, 0, -29))
	box(Vector3(5, -0.8, -5), Vector3(10, 1.2, 6), conc.darkened(0.1), Vector3(0, 18, 8))
	for k in 5: box(Vector3(-6 + k * 0.4, 4.6 - k * 1.3, -4 + k * 0.6), Vector3(0.12, 2.5, 0.12), Color("6a3a20"), Vector3(30 + k * 9, 0, 20))      # rebar
	# wrecks on the west deck (zone 0), a bus as a wall, the toll booths at the west end
	car(Vector3(-28, 6, -3), 10, Color("8a2a24")); car(Vector3(-20, 6, 3), -20, Color("2c4a6e")); car(Vector3(-12, 6, -2), 70, Color("c9b26a"), 8)
	box(Vector3(-24, 7.6, -0.5), Vector3(11, 3.0, 2.6), Color("d8a428"), Vector3(0, 15, 0))                                  # bus
	for k in 3: box(Vector3(-36, 7.2, -4 + k * 4), Vector3(2, 2.4, 2), Color("c8c2b4"))                                       # toll booths
	box(Vector3(-36, 9.0, 0), Vector3(3, 0.3, 14), Color("b0aaa0"))
	# the east deck (zone 3): a jack-knifed truck, sandbag post, the radio tower helicopter pad
	box(Vector3(22, 7.6, 1), Vector3(9, 3.2, 2.6), Color("e8e4dc"), Vector3(0, -25, 0)); car(Vector3(14, 6, -3), 40, Color("3a3d40"), -10)
	for k in 6: box(Vector3(30 + (k % 3) * 0.9, 6.5, -2 + k * 0.7), Vector3(0.8, 0.9, 0.6), Color("8e7a52"))
	box(Vector3(31, 6.2, 3), Vector3(6, 0.4, 6), Color("33363a")); box(Vector3(31, 6.42, 3), Vector3(3.5, 0.02, 3.5), Color("e8e4dc"))          # H pad
	# under the bridge (zone 1): the sandbar camp
	for k in 3: box(Vector3(0 + k * 2.6, -0.2, 11), Vector3(2.2, 1.2, 1.4), Color("4a5a3a"))
	# east bank (zone 2): construction yard, scaffold stairs up to the east deck, containers
	for k in 4: box(Vector3(9, 0.7 + k * 1.75, -14 - k * 2.0), Vector3(3, 0.3, 2.0), Color("c8a040"))               # scaffold flights
	box(Vector3(11, 3, -18), Vector3(0.3, 7, 0.3), Color("c8a040")); box(Vector3(7, 3, -18), Vector3(0.3, 7, 0.3), Color("c8a040"))
	box(Vector3(12.5, 1.4, -8), Vector3(6, 2.6, 2.4), Color("2c5a8a")); box(Vector3(12.5, 1.4, -22), Vector3(6, 2.6, 2.4), Color("8a3a2a"))
	# zone barricades (wave gates): planks
	var gate := func(p: Vector3, s: Vector3, rot := 0.0) -> void:
		box(p, s, Color("6b4a2c"), Vector3(0, rot, 0)); box(p + Vector3(0, 0.2, 0), Vector3(s.x * 0.92, 0.22, s.z + 0.05) if s.x > s.z else Vector3(s.x + 0.05, 0.22, s.z * 0.92), Color("f2c21a"), Vector3(0, rot, 0))
	gate.call(Vector3(-7.0, 7.5, 3.0), Vector3(0.35, 3.0, 7.5))        # deck -> slab
	gate.call(Vector3(9.5, 0.6, -3), Vector3(0.35, 3.0, 6.0))         # sandbar -> east yard (a fallen beam crossing)
	gate.call(Vector3(9, 7.5, -6.5), Vector3(4.0, 3.0, 0.35))          # scaffold top -> east deck
	# zone labels (the wave they open)
	tag(Vector3(-26, 11, 0), "① 서쪽 다리 · 시작", Color("bff5d0"))
	tag(Vector3(3, 4, 12), "② 무너진 경사판 → 강 모래톱 · 웨이브 3", Color("ffd27a"))
	tag(Vector3(12, 4.5, -14), "③ 강변 공사장 · 웨이브 5", Color("ffd27a"))
	tag(Vector3(22, 12, 0), "④ 동쪽 다리 · 헬기 착륙장 · 웨이브 7", Color("ffd27a"))
	tag(Vector3(-40, 9, 22), "좀비: 양쪽 둑 · 강물 · 다리 끝에서", Color("9cff7a"), 70)
	soldier(Vector3(-22, 6.05, 0), 90); for k in 5: soldier(Vector3(-40 + k * 1.3, 6.05, -5 + (k % 2) * 2), 90, true)
	for k in 4: soldier(Vector3(1 + k * 1.5, -0.7, 2 + (k % 2)), 120, true)
	var cam := Camera3D.new(); W.add_child(cam); cam.fov = 55; cam.current = true
	for v in [["1_overview", Vector3(-44, 36, 46), Vector3(-2, 3, 0)], ["2_deck", Vector3(-40, 9.5, 5), Vector3(-4, 5, -1)], ["3_under", Vector3(-6, 2.5, 28), Vector3(4, 0, -4)], ["4_east", Vector3(36, 16, -26), Vector3(8, 3, -6)], ["5_top", Vector3(0.1, 85, 0), Vector3(0, -6, 0)]]:
		cam.look_at_from_position(v[1], v[2], Vector3.UP)
		for i in 10: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/br/%s.png" % v[0])
	quit()
