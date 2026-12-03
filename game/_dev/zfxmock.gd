extends SceneTree
## 시안: the new zombie weapons / throwables' attack effects (ZFx), staged in a survival match (third person):
## /tmp/zfx/<n>_<name>.png. Weapons are put in the player's hands through Controls.loadout (not bought) and the
## effects are triggered by hand - this is a look at the effects, not the gameplay.
func _initialize() -> void: _run()
var sc; var pl; var nav: RID
var zs: Array = []
func _at(dx: float, dz: float) -> Vector3:
	var p: Vector3 = pl.global_position + Vector3(dx, 0, -dz)
	return NavigationServer3D.map_get_closest_point(nav, p)
func _zombie(dx: float, dz: float, face := true) -> Zombie:
	var z := Zombie.new(); z.player = pl; sc.add_child(z); z.global_position = _at(dx, dz) + Vector3(0, 0.05, 0)
	z.set_physics_process(false); zs.append(z)
	if face: z.look_at(Vector3(pl.global_position.x, z.global_position.y, pl.global_position.z), Vector3.UP)
	return z
func _clear() -> void:
	for z in zs: if is_instance_valid(z): z.queue_free()
	zs.clear()
func _hold(id: String) -> void:
	C().loadout = [id if Weapons.get_w(id)["slot"] == 0 else "m4", "pistol", id if Weapons.get_w(id)["slot"] == 2 else "knife"]
	pl._equip(int(Weapons.get_w(id)["slot"]), true)
func C(): return root.get_node("Controls")
func _frames(n: int, each := Callable()) -> void:
	for i in n:
		pl.invuln_t = 99.05; C().prep_left = -1.0
		if pl._soldier: pl._soldier.drive(0.0, true)
		if each.is_valid(): each.call(i)
		await process_frame
func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/zfx/%s.png" % name)
	print("SHOT ", name)
func _muzzle() -> Vector3:
	return pl._muzzle.global_position
func _chest(z: Node3D) -> Vector3: return z.global_position + Vector3(0, 0.75, 0)
func _run() -> void:
	await process_frame
	root.size = Vector2i(2000, 923)
	DirAccess.make_dir_recursive_absolute("/tmp/zfx")
	C().reset(); C().sel_map = "bridge"; C().wave_mode = 5; C().view_fp = false
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	sc = current_scene; pl = sc.player; nav = sc.get_world_3d().navigation_map
	for n in sc.find_children("*", "WaveManager", true, false): n.process_mode = Node.PROCESS_MODE_DISABLED
	for u in sc.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	for z in sc.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	pl.global_position = Vector3(float(OS.get_environment("PX")) if OS.has_environment("PX") else pl.global_position.x, pl.global_position.y, float(OS.get_environment("PZ")) if OS.has_environment("PZ") else pl.global_position.z)
	pl.aim_yaw = float(OS.get_environment("YAW")) if OS.has_environment("YAW") else 0.0; pl.aim_pitch = -6.0
	pl.set_physics_process(false)
	pl.global_position = Vector3(-2, 0.25, 17); pl.aim_yaw = 0.0; pl.rotation.y = 0.0
	await _frames(10)
	# a 3/4 camera from the front right, so the weapon, the effect and the zombies are all in view
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 58.0
	var F := Vector3(0, 0, -1); var R := Vector3(1, 0, 0)
	cam.global_position = pl.global_position + R * 3.6 + F * 0.4 + Vector3(0, 1.7, 0)
	cam.look_at(pl.global_position + F * 3.2 + Vector3(0, 0.7, 0), Vector3.UP); cam.current = true
	# 1 전기톱: biting into the zombie in front
	_hold("chainsaw"); var z1 := _zombie(0.25, 1.5)
	await _frames(20, func(i):
		if i % 3 == 0: ZFx.saw_bite(sc, _chest(z1) + Vector3(0, 0.1, 0.25), -Vector3(0, 0, 1))
		if i % 5 == 0: ZFx.saw_smoke(sc, pl._soldier._gun.global_position + Vector3(0, 0.1, 0)))
	await _shot("1_chainsaw"); _clear()
	# 2 미니건: a stream of tracers into three zombies, barrels spinning
	_hold("minigun"); var ms := [_zombie(-0.6, 6), _zombie(0.6, 7.2), _zombie(1.4, 5.6)]
	var brl: Node3D = pl._soldier._wmodel.find_child("Barrels", true, false) as Node3D
	print("barrels node ", brl)
	await _frames(24, func(i):
		if brl: brl.rotate_object_local(Vector3.RIGHT, 1.2)
		var t: Node3D = ms[i % 3]
		ZFx.minigun_shot(sc, _muzzle(), _chest(t) + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.3), 0), Vector3(1, 0, 0)))
	await _shot("2_minigun"); _clear()
	# 3 냉동총: the frost stream; one zombie chilling, one frozen solid
	_hold("cryo"); var c1 := _zombie(-0.4, 4.5); var c2 := _zombie(1.3, 6.0)
	var jet := CryoJet.new(); sc.add_child(jet)
	await _frames(4)
	var crust: Node3D = ZFx.freeze_crust(c2); c2._body.set_process(false)
	await _frames(26, func(i):
		var d: Vector3 = (_chest(c1) - _muzzle()).normalized()
		jet.feed(_muzzle(), d); ZFx.chill(c1, minf(1.0, i / 40.0)))
	await _shot("3_cryo")
	ZFx.shatter(sc, c2.global_position); c2.visible = false
	await _frames(5); await _shot("3b_cryo_shatter"); jet.queue_free(); _clear()
	# 4 유탄발사기: the round arcing out, then the blast in the pack
	_hold("glauncher"); var gs := [_zombie(-0.8, 7), _zombie(0.4, 8), _zombie(1.2, 6.8), _zombie(-0.2, 9)]
	var rnd := ZFx.lob_round(); sc.add_child(rnd)
	var a: Vector3 = _muzzle(); var b: Vector3 = _at(0.2, 7.5) + Vector3(0, 0.1, 0)
	await _frames(22, func(i):
		var t := float(i) / 30.0
		var p := a.lerp(b, t) + Vector3(0, sin(t * PI) * 3.0, 0)
		rnd.look_at_from_position(p, p + (b - a).normalized() + Vector3(0, cos(t * PI) * 1.2, 0), Vector3.UP))
	await _shot("4_glauncher_flight")
	rnd.queue_free(); ZFx.blast(sc, b, 3.5)
	for g in gs: g.knock((g.global_position - b).normalized() * 6.0 + Vector3(0, 3, 0), 0.5)
	await _frames(5); await _shot("4b_glauncher_blast"); _clear()
	# 5 화염병: the pool burning under the zombies, two alight
	_hold("m4"); var fs := [_zombie(-0.6, 6), _zombie(0.8, 6.8), _zombie(0.1, 7.6)]
	var pool := ZFx.fire_pool(sc, _at(0.1, 6.8), 3.0, 5.0)
	for f in fs: f.burn(5.0, 0.0)
	await _frames(18); await _shot("5_molotov"); _clear(); pool.queue_free()
	await _frames(30)
	# 6 미끼 폭탄: beeping, zombies crowding it; then the blast
	var dpos: Vector3 = _at(0.3, 7.0)
	var decoy: Node3D = (load("res://assets/guns/decoy.glb") as PackedScene).instantiate(); sc.add_child(decoy)
	decoy.global_position = dpos + Vector3(0, 0.09, 0); decoy.scale = Vector3.ONE * 1.4
	for k in 6:
		var ang := TAU * k / 6.0
		var dz := _zombie(0.3 + cos(ang) * 1.4, 7.0 + sin(ang) * 1.4, false)
		dz.look_at(Vector3(dpos.x, dz.global_position.y, dpos.z), Vector3.UP); dz._body.drive(0.4, true)
	await _frames(16, func(i): if i % 8 == 0: ZFx.decoy_beep(sc, dpos, 15.0))
	await _shot("6_decoy_beep")
	decoy.queue_free(); ZFx.blast(sc, dpos + Vector3(0, 0.2, 0), 5.0); ZFx.blast(sc, dpos + Vector3(0.6, 0.6, 0.3), 3.0)
	for z in zs: z.knock((z.global_position - dpos).normalized() * 8.0 + Vector3(0, 4, 0), 0.6)
	await _frames(5); await _shot("6b_decoy_blast"); _clear()
	await _frames(30)
	# 7 냉동 수류탄: the frost burst and the pack frozen in place
	var fpos: Vector3 = _at(0.2, 6.5)
	var fz := [_zombie(-1.0, 6.0), _zombie(0.9, 6.3), _zombie(0.0, 7.6), _zombie(1.6, 7.2)]
	for z in fz: z._body.drive(0.4, true)
	await _frames(6)
	ZFx.frost_burst(sc, fpos, 4.0)
	for z in fz: ZFx.freeze_crust(z); z._body.set_process(false)
	await _frames(7); await _shot("7_cryonade")
	await _frames(20); await _shot("7b_cryonade_frozen"); _clear()
	await _frames(30)
	# 8 전기 수류탄: the burst and bolts chaining to the pack
	var spos: Vector3 = _at(0.2, 6.5)
	var sz := [_zombie(-1.4, 6.2), _zombie(1.2, 5.8), _zombie(0.0, 8.0), _zombie(2.0, 7.8), _zombie(-0.6, 9.0)]
	ZFx.shock_burst(sc, spos, 5.0)
	var prev: Vector3 = spos + Vector3(0, 0.4, 0)
	for z in sz:
		ZFx.bolt(sc, prev, _chest(z), 0.06, 0.4); prev = _chest(z); z.stun(1.5)
	await _frames(4); await _shot("8_shocknade"); _clear()
	quit()
