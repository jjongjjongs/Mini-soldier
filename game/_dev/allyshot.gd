extends SceneTree
## TDM (real scene): a teammate stands right between me and an enemy. Fire (player) -> the enemy behind takes damage.
## Then an enemy bot behind a red bot: the red bot's view isn't blocked by its teammate either.
## Last: die and capture the respawn 장비 교체 panel.
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 3: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/allyshot_%s.png" % n)
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); var P = root.get_node("Profile")
	C.sel_map = "downtown"; C.reset(); C.set_zmode(false); C.view_fp = false; C.loadout = ["m4", "pistol", "knife"]
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 90: await process_frame
	var sc = current_scene; var pl = sc.player
	var mate = null; var foe = null
	for b in sc._bots:
		if b.team == pl.team and mate == null: mate = b
		if b.team != pl.team and foe == null: foe = b
	for b in sc._bots:
		b.set_physics_process(false); b.set_process(false)
	var o: Vector3 = pl.global_position
	pl.face_open()
	var fwd: Vector3 = -pl.global_transform.basis.z; fwd.y = 0.0; fwd = fwd.normalized()
	mate.global_position = o + fwd * 3.0
	foe.global_position = o + fwd * 7.0
	pl.face(foe.global_position)
	for i in 40:
		mate.global_position = o + fwd * 3.0; foe.global_position = o + fwd * 7.0
		await process_frame
	foe.hp = 100; mate.hp = 100
	print("invuln ", foe.invuln_t, " spread ", C.spread_deg)
	foe.invuln_t = 0.0; mate.invuln_t = 0.0
	var hp0 = foe.hp
	print("mate hp start ", mate.hp, " teams me/mate/foe ", pl.team, mate.team, foe.team)
	var cam := root.get_viewport().get_camera_3d()
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_transform.basis.z * 50.0)
	q.collision_mask = 1; q.exclude = [pl.get_rid()]
	var h0 = pl.get_world_3d().direct_space_state.intersect_ray(q)
	print("plain ray hits ", h0.get("collider"), h0.get("position"), "  mate ", mate, " foe ", foe, " cam ", cam.global_position, " o ", o)
	print("fwd ", fwd, " mate at ", mate.global_position, " foe at ", foe.global_position, " camfwd ", -cam.global_transform.basis.z, " yaw ", pl.aim_yaw)
	for cs in foe.find_children("*", "CollisionShape3D", true, false): print("foe shape ", cs.shape, " ", cs.shape.get("height"), " ", cs.position, " disabled ", cs.disabled, " layer ", foe.collision_layer)
	var q2 := PhysicsRayQueryParameters3D.create(cam.global_position, foe.global_position + Vector3(0, 0.8, 0)); q2.collision_mask = 1; q2.exclude = [pl.get_rid()]
	print("direct-at-foe plain ", pl.get_world_3d().direct_space_state.intersect_ray(q2).get("collider"), "  allies ", Allies.ray(pl.get_world_3d().direct_space_state, q2, pl).get("collider"))
	print("allies ray hits ", Allies.ray(pl.get_world_3d().direct_space_state, q, pl).get("collider"))
	C.view_fp = false
	pl._shoot(Weapons.get_w("m4"))
	await process_frame
	print("TP shot: teammate in front, enemy hp ", hp0, " -> ", foe.hp, "  mate hp ", mate.hp)
	await _shot("tp")
	C.view_fp = true
	for i in 10: await process_frame
	foe.invuln_t = 0.0
	hp0 = foe.hp
	pl._shoot(Weapons.get_w("m4"))
	await process_frame
	print("FP shot: enemy hp ", hp0, " -> ", foe.hp)
	await _shot("fp")
	# the teammate (red bot) sees an enemy standing behind another red: put me out of the way
	C.view_fp = false
	pl.global_position = o + Vector3(6, 0, 0)
	mate.global_position = o; foe.global_position = o + fwd * 8.0
	var mate2 = null
	for b in sc._bots: if b.team == pl.team and b != mate and mate2 == null: mate2 = b
	if mate2: mate2.global_position = o + fwd * 4.0
	await process_frame; await process_frame
	print("red bot sees enemy behind another red: ", mate._sees(foe))
	# die -> respawn panel
	pl.global_position = o
	pl.invuln_t = 0.0; pl.hit(999, false, foe); print("after hit alive ", pl.alive, " hp ", C.hp, " inv ", pl.invuln_t)
	for i in 3: await process_frame
	for n in sc.find_children("*", "PrepLoadout", true, false):
		print("panel open ", n._open, " vis ", n._panel.visible, " rect ", n._panel.get_global_rect(), " alive ", pl.alive, " over ", sc._over, " hp ", C.hp)
	await _shot("respawn")
	quit()
