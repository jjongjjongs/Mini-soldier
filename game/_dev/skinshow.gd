extends SceneTree
# showcase: what our procedural skins look like on a real gun and on the soldier
const PATS := [["단색 (지금)", 0, Color(0.20, 0.22, 0.24), Color(0, 0, 0)], ["숲 위장", 1, Color(0.40, 0.48, 0.28), Color(0.24, 0.28, 0.16)],
	["디지털", 2, Color(0.35, 0.48, 0.66), Color(0.18, 0.26, 0.40)], ["타이거", 3, Color(1.0, 0.55, 0.10), Color(0.10, 0.08, 0.06)],
	["다마스커스", 4, Color(0.62, 0.62, 0.64), Color(0.28, 0.28, 0.30)], ["카본", 5, Color(0.10, 0.10, 0.11), Color(0.22, 0.22, 0.24)],
	["네온 라인 (움직임)", 6, Color(0.08, 0.09, 0.11), Color(0, 0, 0)], ["그라데이션", 7, Color(0.95, 0.35, 0.55), Color(0.25, 0.45, 1.0)]]
func _initialize() -> void:
	_run()
func _mat(p: Array, osz: Vector3, space := 0, sc := 6.0) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://skin.gdshader")
	m.set_shader_parameter("pattern", p[1]); m.set_shader_parameter("space", space); m.set_shader_parameter("scale", sc)
	m.set_shader_parameter("obj_size", osz)
	m.set_shader_parameter("c1", p[2]); m.set_shader_parameter("c2", p[3])
	m.set_shader_parameter("c3", Color(0.55, 0.50, 0.35)); m.set_shader_parameter("c4", Color(0.12, 0.12, 0.10))
	return m
func _env(vp: Node) -> void:
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, -150, 0); vp.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-30, 30, 0); l2.light_energy = 0.6; vp.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.09, 0.10, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.78, 0.82); we.environment = e; vp.add_child(we)
func _run() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w); _env(w)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 2.3
	cam.position = Vector3(1.6, 0.7, 4); cam.look_at(Vector3(1.6, -0.45, 0), Vector3.UP)
	for i in PATS.size():
		var g: Node3D = (load("res://assets/guns/ak.glb") as PackedScene).instantiate(); w.add_child(g)
		var ab := AABB(); var first := true
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			var bx: AABB = (mi as MeshInstance3D).get_aabb(); ab = bx if first else ab.merge(bx); first = false
		var s := 0.9 / ab.size.x; g.scale = Vector3.ONE * s
		g.position = Vector3((i % 4) * 1.05 - ab.get_center().x * s, -0.25 - (i / 4) * 0.75, 0)
		g.rotation_degrees = Vector3(0, 0, 0)
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = _mat(PATS[i], ab.size, 0, 6.0) if PATS[i][1] != 0 else null
			if PATS[i][1] == 0:
				var sm := StandardMaterial3D.new(); sm.albedo_color = PATS[i][2]; sm.roughness = 0.6; (mi as MeshInstance3D).material_override = sm
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/skins_guns.png")
	w.queue_free()
	# soldiers in uniform patterns (UV space)
	var w2 := Node3D.new(); root.add_child(w2); _env(w2)
	var cam2 := Camera3D.new(); w2.add_child(cam2); cam2.current = true; cam2.fov = 30
	cam2.position = Vector3(2.25, 1.1, -6.2); cam2.look_at(Vector3(2.25, 0.9, 0), Vector3.UP)
	var sp := [PATS[0], PATS[1], PATS[2], PATS[3]]
	for i in 4:
		var so := Soldier.new(); w2.add_child(so); so.setup(Color(0.6, 0.62, 0.64)); so.set_weapon("m4"); so.drive(0.0, true)
		so.position = Vector3(i * 1.5, 0, 0); so.rotation_degrees.y = -20
		if sp[i][1] != 0:
			for mi in so.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				if m.mesh == null: continue
				for sidx in m.mesh.get_surface_count():
					var om := m.get_surface_override_material(sidx)
					if om is StandardMaterial3D and (om as StandardMaterial3D).albedo_color.is_equal_approx(Color(0.6, 0.62, 0.64)):
						m.set_surface_override_material(sidx, _mat(sp[i], Vector3.ONE, 1, 7.0))
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/skins_suits.png")
	quit()
