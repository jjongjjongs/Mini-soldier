extends SceneTree
## 폐허 도심 live waves: player parked at a few spots per zone (god mode); zombies must reach it.
## stuck = alive zombie >4 m from the player that moved <1 m in 6 s; wallhit = damage while a wall is between
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "ruins"; C.wave_mode = 5
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var zg = sc.find_children("*", "ZoneGates", true, false)[0]
	var space = sc.get_world_3d().direct_space_state
	# a shot through the fence line of the plaza/crossing wall must pass the invisible wall (layer 2)
	var q := PhysicsRayQueryParameters3D.create(Vector3(-6, 1.5, 10), Vector3(2, 1.5, 10)); q.collision_mask = 1
	var h = space.intersect_ray(q)
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(-6, 1.5, 10), Vector3(2, 1.5, 10))
	var h2 = space.intersect_ray(q2)
	print("SHOT through zone wall: bullets hit ", h.get("collider").get_parent().name if h else "-", " at ", h.get("position"), " | bodies hit ", h2.get("collider").get_parent().name if h2 else "-", " at ", h2.get("position"))
	var spots := [Vector3(-11, 0.5, 22.5), Vector3(20, 0.5, 20), Vector3(-19.5, 0.5, -12), Vector3(-19.5, 5.2, -21.3), Vector3(16, 0.5, -8)]
	var hits := 0; var wallhits := 0
	for si in spots.size():
		if si >= 1: zg.open_for_wave(si + 1 if si < 4 else 4)
		for i in 120: await physics_frame
		var wm = null
		for n in sc.find_children("*", "Node", true, false):
			if n is WaveManager: wm = n
		wm.spawn_points = zg.spawns()
		for k in 12: wm._spawn_one()
		var hist := {}; var stuck := {}; var reached := 0; var seen := 0
		for step in (30 if si < 4 else 50):
			pl.global_position = spots[si]; pl.velocity = Vector3.ZERO; pl.invuln_t = 99.0; C.hp = 100
			for i in 30: await physics_frame
			for z in sc.get_tree().get_nodes_in_group("zombie"):
				if not is_instance_valid(z) or z.hp <= 0: continue
				var p: Vector3 = z.global_position
				var hh: Array = hist.get(z, []); hh.append(p); if hh.size() > 12: hh.pop_front(); hist[z] = hh
				var d := Vector2(p.x - spots[si].x, p.z - spots[si].z).length()
				if d < 2.0:
					reached += 1
					var r := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.1, 0), spots[si] + Vector3(0, 1.1, 0)); r.exclude = [z.get_rid(), pl.get_rid()]
					var rh = space.intersect_ray(r)
					if rh and rh.collider is StaticBody3D: wallhits += 1
				if hh.size() == 12 and (hh[0] as Vector3).distance_to(p) < 1.0 and d > 4.0:
					stuck["%d,%d" % [int(p.x), int(p.z)]] = p
			# cull the ones that got here so new ones keep coming
			for z in sc.get_tree().get_nodes_in_group("zombie"):
				if is_instance_valid(z) and z.hp > 0 and Vector2(z.global_position.x - spots[si].x, z.global_position.z - spots[si].z).length() < 1.8:
					z.hit(9999, false)
		print("SPOT %d %s  zone-open %d  reached %d  stuck %s  wave %d" % [si, spots[si], zg.opened, reached, stuck.values(), C.wave])
	print("WALLHIT samples ", wallhits)
	quit()
