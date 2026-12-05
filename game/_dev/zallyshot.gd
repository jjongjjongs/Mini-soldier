extends SceneTree
## 좀비 모드 (co-op host + 2 AI squad mates, real match): an AI mate stands between me and a zombie.
## Rifle, harpoon, grenade launcher, frag grenade -> the zombie behind takes the damage, the mate doesn't stop it.
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/zally_%s.png" % n)
func _run() -> void:
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = false; C.set_zmode(true); C.zloadout = ["m4", "pistol", "knife"]
	Net.host_room(); Net.set_opt("mode", "coop"); Net.set_opt("map", "ruins"); Net.set_opt("waves", 5)
	Net.add_bot(0); Net.add_bot(0)
	for i in 10: await process_frame
	Net.start_match()
	var t2 := 0
	while not (current_scene and current_scene.name == "Main") and t2 < 900: await process_frame; t2 += 1
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player; var G = Net.game
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	print("zmode ", C.zmode, " ais ", G.ais.keys())
	var z = null
	for f in 1500:
		C.hp = 100; pl.invuln_t = 1.0
		await physics_frame
		for n in get_nodes_in_group("zombie"):
			if n is Zombie and n.hp > 0: z = n; break
		if z: break
	var mate = G.ais.values()[0]
	for n in get_nodes_in_group("zombie"):
		if n != z: n.queue_free()                                # one zombie only
	for n in get_nodes_in_group("zombie"): pass
	for wm in sc.find_children("*", "Node", true, false):
		if wm is WaveManager: wm.process_mode = Node.PROCESS_MODE_DISABLED  # no more spawns
	for b in G.ais.values(): b.set_physics_process(false); b.set_process(false)
	z.set_physics_process(false); z.set_process(false)
	pl.face_open()
	var o: Vector3 = pl.global_position
	var fwd: Vector3 = -pl.global_transform.basis.z; fwd.y = 0.0; fwd = fwd.normalized()
	var place := func() -> void:
		mate.global_position = o + fwd * 3.0; z.global_position = o + fwd * 7.5; pl.global_position = o
		mate.velocity = Vector3.ZERO
	place.call()
	pl.face(z.global_position)
	for i in 30:
		place.call(); C.hp = 100; pl.invuln_t = 1.0
		await process_frame
	print("allied(me, AI mate) = ", Allies.allied(pl, mate), "  plain ray from camera hits the mate: ",
		pl.get_world_3d().direct_space_state.intersect_ray(_q(pl)).get("collider") == mate)
	await _shot("line")
	for wid in ["m4", "harpoon", "glauncher", "frag"]:
		place.call(); z.hp = 5000; C.hp = 100; pl.invuln_t = 1.0
		await physics_frame
		var before: float = z.hp
		if wid == "frag":
			var eye: Vector3 = o + Vector3(0, 1.1, 0)
			Grenade.spawn(sc, eye + fwd * 0.6, fwd * 13.0 + Vector3(0, 1.2, 0), pl, "frag")
		else:
			pl._ammo[pl._wid()] = 99
			pl._shoot(Weapons.get_w(wid))
		for i in (260 if wid == "frag" else 150):
			place.call(); C.hp = 100; pl.invuln_t = 1.0
			await physics_frame
		print("%-9s through the AI mate: zombie hp %d -> %d  (%s)" % [wid, before, z.hp, "HIT" if z.hp < before else "blocked"])
	# the other way round: I stand between the AI mate and the zombie, the mate fires
	for b in G.ais.values(): b.set_physics_process(true); b.set_process(true)
	z.hp = 5000
	var hits := 0
	for i in 240:
		mate.global_position = o - fwd * 3.0; z.global_position = o + fwd * 4.5; pl.global_position = o
		mate.velocity = Vector3.ZERO; C.hp = 100; pl.invuln_t = 1.0
		await physics_frame
	var q2 := PhysicsRayQueryParameters3D.create(mate.global_position + Vector3(0, 1.5, 0), z.global_position + Vector3(0, 1.3, 0)); q2.collision_mask = 1; q2.exclude = [mate.get_rid()]
	print("AI mate -> zombie, plain ray hits me: ", pl.get_world_3d().direct_space_state.intersect_ray(q2).get("collider") == pl)
	print("AI mate firing through me: zombie hp 5000 -> %d  (%s)" % [z.hp, "HIT" if z.hp < 5000 else "blocked"])
	await _shot("mate_fires")
	# turret behind me, zombie in front
	for b in G.ais.values(): b.set_physics_process(false); b.set_process(false)
	mate.global_position = o + Vector3(30, 0, 30)
	var tur := Deployable.new(); tur.kind = "turret"; tur.by = pl; tur.face = fwd
	sc.add_child(tur); tur.global_position = o - fwd * 2.5
	z.hp = 5000
	for i in 200:
		z.global_position = o + fwd * 4.0; pl.global_position = o; C.hp = 100; pl.invuln_t = 1.0
		await physics_frame
	print("TURRET firing through me: zombie hp 5000 -> %d  (%s)" % [z.hp, "HIT" if z.hp < 5000 else "blocked"])
	await _shot("turret")
	quit()
func _q(pl) -> PhysicsRayQueryParameters3D:
	var cam := root.get_viewport().get_camera_3d()
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_transform.basis.z * 40.0)
	q.collision_mask = 1; q.exclude = [pl.get_rid()]
	return q
