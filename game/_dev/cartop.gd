extends SceneTree
## 폐허 도심: zombies put on car roofs (the old navmesh islands) while the player stands on a roof they cannot reach -
## do they come down again?   prints each one's height after 8 s
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); C.reset(); C.sel_map = "ruins"; C.wave_mode = 0
	change_scene_to_file("res://Main.tscn")
	for i in 120: await physics_frame
	var sc = current_scene; var wm = null
	for x in sc.find_children("*", "Node", true, false):
		if x is WaveManager: wm = x
	wm._wave = 2; wm._prep = 0.05
	var spot := Vector3(-25.0, 12.0, -20.0)             # up on the mall roof
	var tops := [Vector3(-16, 2.0, 23), Vector3(-8.2, 2.0, 24.7), Vector3(6, 2.0, 8), Vector3(14.5, 2.0, 5.5), Vector3(-7, 2.0, 2.7)]
	var zs: Array = []
	for s in 14:
		for i in 60:
			sc.player.invuln_t = 99.0; sc.player.global_position = spot; sc.player.velocity = Vector3.ZERO
			await physics_frame
		if s == 4:
			zs = sc.get_tree().get_nodes_in_group("zombie").slice(0, tops.size())
			for k in zs.size(): zs[k].global_position = tops[k]; zs[k].velocity = Vector3.ZERO
			for i in 20:
				sc.player.global_position = spot; await physics_frame
			for k in zs.size(): print("  placed %d at height %.2f on floor %s" % [k, zs[k].global_position.y, zs[k].is_on_floor()])
	var down := 0
	for k in zs.size():
		if not is_instance_valid(zs[k]): continue
		print("  zombie %d now at %s" % [k, (zs[k].global_position as Vector3).snapped(Vector3.ONE * 0.1)])
		if zs[k].global_position.y < 0.9: down += 1
	print("CARTOP: %d of %d came down" % [down, zs.size()])
	quit()
