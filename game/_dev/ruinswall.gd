extends SceneTree
## 폐허 도심: zombies that end up inside a building (off the navmesh > 0.8 m) - where, and how they got there
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "ruins"; C.wave_mode = 5
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var zg = sc.find_children("*", "ZoneGates", true, false)[0]
	for w in [2, 3, 4]: zg.open_for_wave(w)
	for i in 300: await physics_frame
	var map: RID = sc.get_world_3d().navigation_map
	var wm = null
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: wm = n
	wm.spawn_points = zg.spawns()
	var spots := [Vector3(19, 0.5, -3), Vector3(18, 0.5, -9), Vector3(20, 0.5, -14), Vector3(14, 0.5, -4)]
	# a zombie dropped inside the hospital block must find its way back out
	var zin := Zombie.new(); zin.player = pl; zin.respawn_pts = wm.spawn_points; zin.position = Vector3(26, 0.3, -15); sc.add_child(zin)
	for f in 240: await physics_frame
	var qq := NavigationServer3D.map_get_closest_point(map, zin.global_position)
	print("PLANTED inside hospital -> now ", zin.global_position.snapped(Vector3.ONE * 0.1), " off nav %.2f" % qq.distance_to(zin.global_position))
	zin.hit(9999, false)
	var bad := {}; var prev := {}; var hist := {}; var stk := {}
	for si in spots.size():
		for k in 14: wm._spawn_one()
		for f in 1500:
			pl.global_position = spots[si]; pl.velocity = Vector3.ZERO; pl.invuln_t = 99.0; C.hp = 100
			await physics_frame
			if f % 5: continue
			for z in sc.get_tree().get_nodes_in_group("zombie"):
				if not is_instance_valid(z): continue
				var p: Vector3 = z.global_position
				var q := NavigationServer3D.map_get_closest_point(map, p)
				var off := Vector2(q.x - p.x, q.z - p.z).length()
				if off > 0.6 and not bad.has(z):
					bad[z] = true
					print("INSIDE spot %d at %s off %.2f  prev %s  vel %s floor %s" % [si, p.snapped(Vector3.ONE * 0.1), off, (prev.get(z, p) as Vector3).snapped(Vector3.ONE * 0.1), z.velocity.snapped(Vector3.ONE * 0.1), z.is_on_floor()])
				if prev.has(z) and absf((prev[z] as Vector3).y - p.y) > 2.0: print("YJUMP %s -> %s" % [(prev[z] as Vector3).snapped(Vector3.ONE * 0.1), p.snapped(Vector3.ONE * 0.1)])
				prev[z] = p
				var hh: Array = hist.get(z, []); hh.append(p); if hh.size() > 30: hh.pop_front()
				hist[z] = hh
				if hh.size() == 30 and (hh[0] as Vector3).distance_to(p) < 0.6 and Vector2(p.x - spots[si].x, p.z - spots[si].z).length() > 2.5 and not stk.has(z):
					stk[z] = true
					print("STUCK spot %d at %s off %.2f floor %s" % [si, p.snapped(Vector3.ONE * 0.1), off, z.is_on_floor()])
		for z in sc.get_tree().get_nodes_in_group("zombie"):
			if is_instance_valid(z) and not bad.has(z): z.hit(9999, false)
	print("DONE inside ", bad.size())
	quit()
