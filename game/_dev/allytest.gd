extends SceneTree
## 1) TDM: walk into a teammate bot (passes) and an enemy bot (stops). 2) zombie mode 3인칭: a zombie right behind the
## player does not pull the camera in; standing in the lens it is hidden, and shown again when it leaves
var C
func _initialize() -> void: _run()
func shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/%s.png" % n)
func walk_into(pl: CharacterBody3D, target: Vector3) -> float:
	pl.global_position = target + Vector3(0, 0, 2.5)
	pl.face(target + Vector3(0, 1.0, 0))
	for i in 5: await physics_frame
	var best := 99.0
	for i in 70:
		C.move = Vector2(0, -1)
		await physics_frame
		best = minf(best, Vector2(pl.global_position.x - target.x, pl.global_position.z - target.z).length())
	C.move = Vector2.ZERO
	return best
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	C.reset(); C.set_zmode(false); C.view_fp = false
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 90: await process_frame
	var sc: Node = current_scene; var pl: CharacterBody3D = sc.player
	var mate: Node = null; var foe: Node = null
	for b in sc._bots:
		if b.team == pl.team and mate == null: mate = b
		if b.team != pl.team and foe == null: foe = b
	for b in [mate, foe]: b.set_physics_process(false); b.set_process(false)
	var spot: Vector3 = pl.global_position + Vector3(0, 0, -4)
	mate.global_position = spot; foe.global_position = spot + Vector3(30, 0, 0)
	for i in 40: await physics_frame
	print("TDM team ", pl.team, " mate team ", mate.team, " exception ", pl.get_collision_exceptions().has(mate), " foe exception ", pl.get_collision_exceptions().has(foe))
	var dm: float = await walk_into(pl, spot)
	foe.global_position = spot; mate.global_position = spot + Vector3(30, 0, 0)
	for i in 10: await physics_frame
	var df: float = await walk_into(pl, spot)
	print("WALK into teammate: closest %.2f m (through) | into enemy: closest %.2f m (blocked)" % [dm, df])
	# ---- zombie mode camera
	C.reset(); C.set_zmode(true); C.view_fp = false
	change_scene_to_file("res://Main.tscn")
	for i in 120: await process_frame
	sc = current_scene; pl = sc.player
	var zs := get_nodes_in_group("zombie")
	print("ZOMBIES ", zs.size())
	var z: CharacterBody3D = zs[0] if zs.size() else null
	for zz in zs: (zz as Node).set_physics_process(false); (zz as Node).set_process(false)
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	for i in 10: await process_frame
	var d0 := cam.global_position.distance_to(pl.global_position)
	var back := (cam.global_position - pl.global_position); back.y = 0
	z.global_position = pl.global_position + back.normalized() * 1.8
	for i in 20: await process_frame
	var d1 := cam.global_position.distance_to(pl.global_position)
	print("CAM distance alone %.2f | zombie 1.8 m behind: %.2f (not pulled in)" % [d0, d1])
	z.global_position = Vector3(cam.global_position.x, pl.global_position.y, cam.global_position.z)
	for i in 10: await process_frame
	print("ZOMBIE in the lens: visible ", (z.get("_body") as Node3D).visible)
	await shot("lens")
	z.global_position = pl.global_position + (pl.global_transform.basis.z * -5.0)
	for i in 10: await process_frame
	print("ZOMBIE moved away: visible ", (z.get("_body") as Node3D).visible)
	print("ZMODE player exceptions with zombie ", pl.get_collision_exceptions().has(z))
	quit()
