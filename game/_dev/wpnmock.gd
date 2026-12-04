extends SceneTree
## 시안 (mockup only): how the proposed new throwables / zombie gadgets would look in a match.
## Effects are staged by hand (nothing here is wired into the game). Models come from
## tools/blender/build_wpn_mock.py (/tmp/wm/*.glb). Output: /tmp/wmfx/<n>.png
##   PART=pvp     -> 섬광탄 (터지는 순간 / 1인칭 실명), 연막탄 (1인칭 / 3인칭), 화염병 일반전
##   PART=zombie  -> 자동 터렛, 클레이모어, 작살총
func _initialize() -> void: _run()
var sc; var pl; var nav: RID
func C(): return root.get_node("Controls")
func _frames(n: int, each := Callable()) -> void:
	for i in n:
		pl.invuln_t = 99.0
		if each.is_valid(): each.call(i)
		await process_frame
func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/wmfx/%s.png" % name); print("SHOT ", name)
func _at(dx: float, dz: float) -> Vector3:
	var b: Basis = Basis(Vector3.UP, deg_to_rad(pl.aim_yaw))
	return NavigationServer3D.map_get_closest_point(nav, pl.global_position + b * Vector3(dx, 0, -dz))
func _glb(id: String, s: float) -> Node3D:
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_file("/tmp/wm/%s.glb" % id, st)
	var n: Node3D = doc.generate_scene(st); sc.add_child(n); n.scale = Vector3.ONE * s; return n
func _label(at: Vector3, t: String, col := Color(1, 1, 0.6)) -> Label3D:
	var l := Label3D.new(); l.text = t; l.font_size = 56; l.outline_size = 14; l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.pixel_size = 0.006
	sc.add_child(l); l.global_position = at; return l
func _smoke(center: Vector3, w: float, n: int, side: Vector3) -> Node3D:
	var root := Node3D.new(); sc.add_child(root)
	var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.78, 0.8, 0.8, 0.42); m.roughness = 1.0
	var tex: Texture2D = FxCos.tex("glow")
	for i in n:
		var q := MeshInstance3D.new(); var qm := QuadMesh.new(); var r := randf_range(2.2, 3.6); qm.size = Vector2(r, r); q.mesh = qm
		var mm := StandardMaterial3D.new(); mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.albedo_texture = tex; var g := randf_range(0.7, 0.86); mm.albedo_color = Color(g, g, g * 1.02, randf_range(0.8, 1.0))
		mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; q.material_override = mm
		root.add_child(q)
		q.global_position = center + side * randf_range(-w / 2, w / 2) + Vector3(0, randf_range(0.3, 2.6), 0) + side.cross(Vector3.UP) * randf_range(-1.2, 1.2)
	return root
func _run() -> void:
	await process_frame
	root.size = Vector2i(1600, 738)
	DirAccess.make_dir_recursive_absolute("/tmp/wmfx")
	var part := OS.get_environment("PART") if OS.has_environment("PART") else "pvp"
	if part == "pvp": await _pvp()
	else: await _zombie()
	quit()
func _pvp() -> void:
	C().sel_map = OS.get_environment("MAP") if OS.has_environment("MAP") else "quarter"; C().reset(); C().view_fp = true
	change_scene_to_file("res://BombMode.tscn")
	for i in 40: await process_frame
	sc = current_scene; pl = sc.player; nav = sc.get_world_3d().navigation_map
	if OS.has_environment("PX"): pl.global_position = Vector3(float(OS.get_environment("PX")), pl.global_position.y, float(OS.get_environment("PZ")))
	pl.aim_yaw = float(OS.get_environment("YAW")) if OS.has_environment("YAW") else pl.aim_yaw; pl.aim_pitch = -2.0
	var foes: Array = []
	for b in sc.bots:
		if b.team != pl.team: foes.append(b)
		b.set_physics_process(false); b.process_mode = Node.PROCESS_MODE_DISABLED
	var spots := [Vector2(-1.0, 6.2), Vector2(0.8, 7.2), Vector2(2.0, 5.8)]
	for k in mini(3, foes.size()):
		var b: Node3D = foes[k]; b.process_mode = Node.PROCESS_MODE_INHERIT; b.set_physics_process(false)
		b.global_position = _at(spots[k].x, spots[k].y) + Vector3(0, 0.05, 0)
		b.look_at(Vector3(pl.global_position.x, b.global_position.y, pl.global_position.z), Vector3.UP); b.rotate_y(PI)
	for b in sc.bots: if not (b in foes.slice(0, 3)): b.visible = false
	await _frames(int(OS.get_environment("WAIT")) if OS.has_environment("WAIT") else 260)
	await _shot("0_pvp_base")
	# 1 섬광탄: the burst among the enemies (they cover their eyes: '실명' tag), then the player's own white-out
	var fp: Vector3 = _at(0.5, 6.6) + Vector3(0, 1.0, 0)
	var fl := _glb("flash", 2.0); fl.global_position = fp - Vector3(0, 0.9, 0)
	FxCos.flash(sc, fp, Color(1, 1, 0.95), 30.0, 16.0, 0.8)
	FxCos.pop(sc, fp, Color(1, 1, 1), 4.5, 0.6); FxCos.pop(sc, fp, Color(1, 1, 0.9), 2.2, 0.5)
	FxCos.shock(sc, fp - Vector3(0, 0.9, 0), Color(1, 1, 1, 0.8), 3.5, 0.4)
	var tags: Array = []
	for k in mini(3, foes.size()): tags.append(_label(foes[k].global_position + Vector3(0, 2.0, 0), "실명 2초"))
	await _frames(2); await _shot("1_flash_burst")
	for t in tags: t.queue_free()
	fl.queue_free()
	await _frames(20)
	var ghost := ImageTexture.create_from_image(root.get_viewport().get_texture().get_image())
	var cl := CanvasLayer.new(); cl.layer = 120; sc.add_child(cl)
	var wr := ColorRect.new(); wr.color = Color(1, 1, 1, 0.9); wr.set_anchors_preset(Control.PRESET_FULL_RECT); cl.add_child(wr)
	var gr := TextureRect.new(); gr.texture = ghost; gr.set_anchors_preset(Control.PRESET_FULL_RECT); gr.modulate = Color(1, 1, 1, 0.22)
	gr.stretch_mode = TextureRect.STRETCH_SCALE; cl.add_child(gr)
	await _frames(2); await _shot("1b_flash_whiteout")
	wr.color.a = 0.55; gr.modulate.a = 0.4
	await _frames(2); await _shot("1c_flash_fading")
	cl.queue_free()
	await _frames(10)
	# 2 연막탄: a wall of smoke between the player and the enemies
	var side: Vector3 = Basis(Vector3.UP, deg_to_rad(pl.aim_yaw)) * Vector3.RIGHT
	var sm := _glb("smoke", 2.0); sm.global_position = _at(0.3, 3.6) + Vector3(0, 0.05, 0)
	var cloud := _smoke(_at(0.3, 3.8), 7.5, 150, side)
	await _frames(4); await _shot("2_smoke_fp")
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 60.0
	var mid: Vector3 = _at(0.4, 3.8)
	cam.global_position = mid + side * 7.5 + Vector3(0, 4.0, 0) + (pl.global_position - mid).normalized() * 1.0
	cam.look_at(mid + Vector3(0, 0.8, 0), Vector3.UP); cam.current = true
	await _frames(4); await _shot("2b_smoke_side")
	cam.queue_free()
	cloud.queue_free(); sm.queue_free()
	await _frames(6)
	# 3 화염병 (일반전): the pool at the enemies' feet
	var pool: Node3D = ZFx.fire_pool(sc, _at(0.6, 6.4), 3.0, 8.0)
	await _frames(22); await _shot("3_molotov_pvp")
func _zombie() -> void:
	C().reset(); C().sel_map = OS.get_environment("MAP") if OS.has_environment("MAP") else "bridge"; C().wave_mode = 5; C().view_fp = false
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	sc = current_scene; pl = sc.player; nav = sc.get_world_3d().navigation_map
	for n in sc.find_children("*", "WaveManager", true, false): n.process_mode = Node.PROCESS_MODE_DISABLED
	for u in sc.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	for z in sc.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	pl.set_physics_process(false)
	pl.global_position = Vector3(-2, 0.25, 17); pl.aim_yaw = 0.0; pl.rotation.y = 0.0
	await _frames(10)
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 58.0
	var F := Vector3(0, 0, -1); var R := Vector3(1, 0, 0)
	cam.global_position = pl.global_position + R * 3.6 + F * 0.4 + Vector3(0, 1.7, 0)
	cam.look_at(pl.global_position + F * 3.2 + Vector3(0, 0.7, 0), Vector3.UP); cam.current = true
	var zs: Array = []
	var mk := func(dx: float, dz: float) -> Zombie:
		var z := Zombie.new(); z.player = pl; sc.add_child(z); z.global_position = _at(dx, dz) + Vector3(0, 0.05, 0)
		z.set_physics_process(false); zs.append(z)
		z.look_at(Vector3(pl.global_position.x, z.global_position.y, pl.global_position.z), Vector3.UP); return z
	var clear := func() -> void:
		for z in zs: if is_instance_valid(z): z.queue_free()
		zs.clear()
	# 4 자동 터렛: set down beside the player, twin barrels firing at the pack
	var tu := _glb("turret", 2.2); tu.global_position = _at(1.3, 1.6) + Vector3(0, 0.02, 0)
	tu.look_at(_at(0.4, 7.0) + Vector3(0, tu.global_position.y - _at(0.4, 7.0).y, 0), Vector3.UP); tu.rotate_y(PI / 2)
	var ts := [mk.call(-0.5, 6.5), mk.call(0.8, 7.4), mk.call(1.8, 6.0), mk.call(0.2, 8.6)]
	var tl := _label(tu.global_position + Vector3(0, 1.1, 0), "터렛 14초", Color(0.7, 1, 0.7))
	var mz: Vector3 = tu.global_position + Vector3(0, 0.53, 0) + (_at(0.4, 7.0) - tu.global_position).normalized() * 0.6
	cam.global_position = tu.global_position + Vector3(2.6, 1.3, 1.2); cam.look_at(tu.global_position.lerp(_at(0.4, 7.0), 0.4) + Vector3(0, 0.5, 0), Vector3.UP)
	await _frames(20, func(i):
		var t: Node3D = ts[i % 4]
		ZFx.minigun_shot(sc, mz, t.global_position + Vector3(randf_range(-0.2, 0.2), 0.8 + randf_range(-0.2, 0.3), 0), R))
	await _shot("4_turret"); clear.call(); tu.queue_free(); tl.queue_free()
	await _frames(20)
	# 5 클레이모어: planted facing the lane; the fan of pellets as the pack walks in
	var cm := _glb("claymore", 2.0); var cpos: Vector3 = _at(0.3, 4.2); cm.global_position = cpos + Vector3(0, 0.02, 0); cm.rotation.y = 0.0
	var cs := [mk.call(-0.6, 6.4), mk.call(0.7, 6.8), mk.call(0.0, 7.8), mk.call(1.6, 6.1)]
	var ring := MeshInstance3D.new(); var cyl := CylinderMesh.new(); cyl.top_radius = 2.2; cyl.bottom_radius = 2.2; cyl.height = 0.02; ring.mesh = cyl
	var rm := StandardMaterial3D.new(); rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(1, 0.2, 0.15, 0.18); ring.material_override = rm; sc.add_child(ring); ring.global_position = cpos + Vector3(0, 0.04, -1.6)
	cam.global_position = cpos + Vector3(1.9, 1.1, 1.3); cam.look_at(cpos + Vector3(0, 0.4, -1.6), Vector3.UP)
	await _frames(10); await _shot("5_claymore_armed")
	ring.queue_free(); ZFx.blast(sc, cpos + Vector3(0, 0.3, 0), 2.5)
	for k in 26:
		var a := deg_to_rad(randf_range(-35, 35)); var d := Vector3(sin(a), randf_range(0.0, 0.25), -cos(a))
		ZFx.minigun_shot(sc, cpos + Vector3(0, 0.3, 0), cpos + Vector3(0, 0.3, 0) + d * randf_range(4.0, 7.0), R)
	for z in cs: z.knock((z.global_position - cpos).normalized() * 7.0 + Vector3(0, 3, 0), 0.6)
	cm.queue_free()
	await _frames(4); await _shot("5b_claymore_blast"); clear.call()
	await _frames(20)
	# 6 작살총: the harpoon through a zombie, pinned to the railing / ground behind it, cable back to the gun
	var hz: Zombie = mk.call(0.4, 6.0); hz._body.drive(0.0, true)
	var chest: Vector3 = hz.global_position + Vector3(0, 0.8, 0)
	var dir: Vector3 = (chest - (pl.global_position + Vector3(0, 1.1, 0))).normalized()
	var sp := MeshInstance3D.new(); var sc2 := CylinderMesh.new(); sc2.top_radius = 0.03; sc2.bottom_radius = 0.03; sc2.height = 2.0; sp.mesh = sc2
	var stm := StandardMaterial3D.new(); stm.albedo_color = Color(0.7, 0.72, 0.75); stm.metallic = 0.9; stm.roughness = 0.3; sp.material_override = stm
	sc.add_child(sp); sp.global_position = chest + dir * 0.2
	sp.look_at(sp.global_position + dir, Vector3.UP); sp.rotate_object_local(Vector3.RIGHT, PI / 2)
	var gun_tip: Vector3 = pl.global_position + Vector3(0.3, 1.1, -0.6)
	var cable := MeshInstance3D.new(); var cc := CylinderMesh.new(); cc.top_radius = 0.012; cc.bottom_radius = 0.012
	var a2: Vector3 = gun_tip; var b2: Vector3 = chest - dir * 0.6
	cc.height = a2.distance_to(b2); cable.mesh = cc; var cm2 := StandardMaterial3D.new(); cm2.albedo_color = Color(0.1, 0.1, 0.1); cable.material_override = cm2
	sc.add_child(cable); cable.global_position = (a2 + b2) / 2; cable.look_at(b2, Vector3.UP); cable.rotate_object_local(Vector3.RIGHT, PI / 2)
	ZFx.saw_bite(sc, chest, -dir)
	cam.global_position = chest + Vector3(2.6, 0.5, 1.6); cam.look_at(chest + Vector3(0, -0.1, 1.0), Vector3.UP)
	var hl := _label(chest + Vector3(0, 1.1, 0), "고정 3초", Color(0.7, 0.9, 1))
	var others := [mk.call(-1.4, 8.0), mk.call(1.6, 8.6)]
	await _frames(6); await _shot("6_harpoon")
