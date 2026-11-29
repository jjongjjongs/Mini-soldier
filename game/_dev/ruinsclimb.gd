extends SceneTree
## 폐허 도심: can the player jump onto the metro canopy and the shop awnings? (real physics: run + jump)
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "ruins"; C.wave_mode = 5
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var aw := 0
	for m in sc.find_children("Col_aw*", "MeshInstance3D", true, false): aw += 1
	print("AWNING collision meshes ", aw)
	var sp = sc.get_world_3d().direct_space_state
	var h = sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-26.5, 10, 21.5), Vector3(-26.5, -1, 21.5)))
	print("CANOPY top ", h.get("position"))
	# run at the canopy from 3 m south (facing north), jump at ~1.3 m - through the real input path
	for side in [Vector3(-26.5, 0.3, 26.0), Vector3(-26.5, 0.3, 26.0)]:
		pass
	pl.global_position = Vector3(-26.5, 0.3, 26.5); pl.velocity = Vector3.ZERO
	pl.face(Vector3(-26.5, 0.3, 0.0))
	for i in 20: await physics_frame
	var best := 0.0
	C.move = Vector2(0, -1)
	for f in 100:
		if pl.global_position.z < 25.2 and pl.is_on_floor() and best < 0.5: C.request_jump()
		await physics_frame
		best = maxf(best, pl.global_position.y)
		if pl.global_position.y > 1.0 and pl.is_on_floor(): C.move = Vector2.ZERO
	C.move = Vector2.ZERO
	for f in 30: await physics_frame
	print("JUMP onto canopy: player y ", pl.global_position.y, " z ", pl.global_position.z, " on floor ", pl.is_on_floor(), " peak ", best)
	# zombies below must still reach a player on the canopy (no safe camping spot 1.2 m up)
	var wm = null
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: wm = n
	wm.spawn_points = [Vector3(-26.5, 1.0, 27.0), Vector3(-21.0, 1.0, 21.5)] as Array[Vector3]
	for k in 4: wm._spawn_one()
	C.hp = 100
	var hits := 0; var last := 100
	for i in 900:
		pl.invuln_t = 0.0
		if C.hp < last: hits += 1
		if C.hp < 30: C.hp = 100
		last = C.hp
		await physics_frame
	var near := 0
	for z in sc.get_tree().get_nodes_in_group("zombie"):
		if z.global_position.distance_to(pl.global_position) < 3.0: near += 1
	print("CANOPY hits ", hits, " zombies near ", near, " hp ", C.hp, " player y ", pl.global_position.y, " (damage taken = reachable)")
	quit()
