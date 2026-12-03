extends SceneTree
## 「무너진 다리」 mockup in the game renderer: the Blender geometry + zone gates (the game's barricades), zone names,
## zombie spawn areas, a soldier at the start and zombies for scale. B(x, y, z) = Blender coords -> game.
var W: Node3D
func _initialize() -> void: _run()
func B(x: float, y: float, z: float) -> Vector3: return Vector3(x, z, -y)
func tag(p: Vector3, t: String, c := Color(1, 0.85, 0.5), fs := 100) -> Label3D:
	var l := Label3D.new(); l.text = t; l.font_size = fs; l.pixel_size = 0.009; l.outline_size = 20; l.modulate = c; l.outline_modulate = Color(0, 0, 0, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.position = p; W.add_child(l); return l
func ring(p: Vector3, r: float, c: Color) -> void:
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.06; mi.mesh = cm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(c.r, c.g, c.b, 0.5); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m; mi.position = p + Vector3(0, 0.05, 0); W.add_child(mi)
func soldier(p: Vector3, yaw: float, zombie := false) -> void:
	var S = load("res://soldier.gd"); var s = S.new(); W.add_child(s); s.cosmetic = true
	if zombie: s.body = "zombie"; s.cheap = true
	s.setup(Color(0.95, 0.62, 0.24) if not zombie else Color(0.35, 0.55, 0.28)); s.position = p; s.rotation_degrees.y = yaw; s.scale = Vector3.ONE * 0.85
	if not zombie: s.set_weapon("m4")
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	W = Node3D.new(); root.add_child(W)
	var we := WorldEnvironment.new(); var e := Environment.new(); var sky := Sky.new(); var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("34406a"); sm.sky_horizon_color = Color("e8996a"); sm.ground_horizon_color = Color("b88060"); sm.ground_bottom_color = Color("2a2624")
	sky.sky_material = sm; e.sky = sky; e.background_mode = Environment.BG_SKY; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("a8a0b4"); e.ambient_light_energy = 0.65
	e.fog_enabled = true; e.fog_light_color = Color("d09a7a"); e.fog_density = 0.007; e.glow_enabled = true; we.environment = e; W.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-24, -115, 0); sun.light_color = Color("ffc898"); sun.light_energy = 1.1; sun.shadow_enabled = true; W.add_child(sun)
	var map: Node3D = (load("res://assets/maps/zombie_bridge.gltf") as PackedScene).instantiate(); W.add_child(map)
	var ZG = load("res://zone_gates.gd"); var zg: Node = ZG.new(); zg.set("_world", true); zg.set("_nav", W)
	# gates [x0, z0, x1, z1] in game metres, and the wave that opens them
	zg._gate([4.0, -5.0, 4.01, 5.0], 1)                                   # slab foot   (wave 2)
	zg._gate([-13.2, -4.2, -11.2, -4.21], 2)                              # stair foot  (wave 3)
	zg._gate([-32.0, -5.8, -28.0, -5.81], 3)                              # deck parapet gap (wave 4)
	var T := {}
	T["0"] = tag(B(-6, 16, 3.6), "시작 · 강바닥 캠프", Color(0.6, 0.95, 1.0), 110)
	T["1"] = tag(B(-1, -6.5, 4.0), "웨이브 2 · 무너진 경사판 → 교각 위", Color(1, 0.85, 0.5))
	T["2"] = tag(B(-12, 12, 8.2), "웨이브 3 · 철계단 → 강둑 검문소", Color(1, 0.85, 0.5))
	T["3"] = tag(B(-30, 6, 10.5), "웨이브 4 · 다리 위 · 헬기장", Color(1, 0.85, 0.5))
	for p in [[B(0, 30, 0), "강 상류"], [B(0, -30, 0), "강 하류"], [B(-44, 30, 6), "검문소 뒤 들판 (웨이브 3부터)"], [B(-45, 0, 6), "다리 서쪽 끝 (웨이브 4부터)"]]:
		ring(p[0], 2.2, Color(0.45, 0.9, 0.3)); T["z" + str(T.size())] = tag(p[0] + Vector3(0, 2.4, 0), "좀비 · " + String(p[1]), Color(0.65, 1, 0.55), 70)
	soldier(B(-6, 12, 0), 0)
	for k in 6: soldier(B(-3 + k * 1.2, 27 + (k % 2), 0), 180, true)
	for k in 4: soldier(B(-46 + k * 1.3, 1.5 - (k % 2) * 2, 6), 90, true)
	var cam := Camera3D.new(); W.add_child(cam); cam.fov = 55; cam.current = true
	for v in [["1_overview", B(-58, -40, 44), B(-12, 6, 2), "all"], ["2_camp", B(-1, 22, 1.7), B(-6, 0, 3), "0"], ["3_slab", B(9, 4, 1.7), B(-8, 0, 3.2), "1"],
			["4_stair", B(-7, 2, 3.4), B(-14, 14, 5.5), "2"], ["5_checkpoint", B(-19, 9, 7.6), B(-38, 20, 7.0), "2"], ["6_deck", B(-33, 3.6, 7.9), B(-10, 0, 6.3), "3"],
			["7_top", B(-9, 0.0, 80), B(-9, 0, 0), "all"]]:
		for k in T: (T[k] as Label3D).visible = v[3] == "all" or k == v[3]
		cam.look_at_from_position(v[1], v[2], Vector3.FORWARD if v[0] == "7_top" else Vector3.UP)
		for i in 10: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/br3/%s.png" % v[0])
	quit()
