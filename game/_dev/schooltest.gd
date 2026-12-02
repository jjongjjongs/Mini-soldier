extends SceneTree
## 폐교 in survival, the real way: 출격 준비 (survival) lists it -> Main.tscn on it. The player stands still in turn in a
## classroom, the corridor, on the rooftop (up the stairs) and in the field, invulnerable: do zombies find their way to
## him each time (nearest zombie distance over time)? Screenshots of each place.
func _initialize() -> void: _run()
func shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/sch_%s.png" % n)
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	print("SORTIE survival lists: ", SortieScreen.maps_for("survival").map(func(m): return m["name"]))
	var C = root.get_node("Controls")
	C.sel_map = "school"; C.reset(); C.view_fp = false; C.wave_mode = 5
	change_scene_to_file("res://Main.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 120: await physics_frame
	var sc = current_scene
	var pl = sc.player if "player" in sc else sc.find_children("*", "PlayerBody", true, false)[0]
	print("MAP ", C.sel_map, " player at ", pl.global_position.snapped(Vector3.ONE * 0.1))
	await shot("start")
	var places := [["classroom", Vector3(-24.0, 0.3, -20.0)], ["corridor", Vector3(-10.0, 0.3, -12.0)], ["rooftop", Vector3(24.0, 3.5, -16.0)], ["field", Vector3(0.0, 0.3, 14.0)]]
	for pc in places:
		pl.global_position = pc[1]; pl.velocity = Vector3.ZERO
		var dists := []
		for s in 30:
			for f in 60:
				pl.invuln_t = 2.0
				if "hp" in pl: pl.hp = 100
				await physics_frame
			var best := 999.0
			for z in sc.find_children("*", "Zombie", true, false):
				if is_instance_valid(z) and not z._dead: best = minf(best, (z as Node3D).global_position.distance_to(pl.global_position))
			if s % 5 == 4: dists.append(snappedf(best, 0.1))
		print("%-9s at %s: nearest zombie every 5 s %s" % [pc[0], (pl.global_position as Vector3).snapped(Vector3.ONE * 0.1), dists])
		pl.face(pl.global_position + Vector3(1, 1.4, 0.3))
		await shot(pc[0])
	quit()
