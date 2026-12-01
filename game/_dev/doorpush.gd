extends SceneTree
## a bot pressing on a shut swing door from the side it opens toward: the leaf swings into it. Does the leaf shove it
## through the frame / the wall? One bot, many start spots and both sides, each run 6 s, every step ray-checked.
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"w": 40, "h": 30, "size": 40, "shape": "rect", "floor": "conc", "theme": "city", "objs": []}
	me._rebuild()
	var dk := OS.get_environment("DOOR") if OS.has_environment("DOOR") else "door_wood"
	me._target = Vector3(0, 0, 0); me.add_obj(dk)
	for x in [-20.0, -16.0, -12.0, -8.0, -4.0, 4.0, 8.0, 12.0, 16.0, 20.0]:
		me._target = Vector3(x, 0, 0); me.add_obj("wall_conc")
	me._target = Vector3(-15, 0, -12); me.add_obj("sp_ffa"); me._target = Vector3(15, 0, -12); me.add_obj("sp_ffa")
	var id := me._save(); me.queue_free()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 1
	change_scene_to_file("res://Deathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 30: await physics_frame
	var sc = current_scene
	sc.player.global_position = Vector3(0, 40, -14); sc.player.set_physics_process(false); sc.player.remove_from_group("combatant")
	var bot: BotPlayer = sc.find_children("*", "BotPlayer", true, false)[0]
	var door: Door = Door.all[0]
	var space: PhysicsDirectSpaceState3D = sc.get_world_3d().direct_space_state
	var n_bad := 0
	for side in [1.0, -1.0]:
		for x0 in [-0.9, -0.5, -0.2, 0.1, 0.4, 0.8]:
			for d0 in [0.45, 0.8]:
				door.target = 0.0; door.open = 0.0; door._apply()
				for i in 20: await physics_frame
				bot.global_position = Vector3(x0, 0.1, d0 * side); bot.velocity = Vector3.ZERO
				bot.objective = Vector3(x0 * 0.3, 0, -7.0 * side)
				var prev := bot.global_position; var bad := ""
				for f in 360:
					await physics_frame
					var p := bot.global_position
					if prev.distance_to(p) < 3.0 and bad == "":
						for h in [0.4, 1.2]:
							var q := PhysicsRayQueryParameters3D.create(prev + Vector3(0, h, 0), p + Vector3(0, h, 0)); q.exclude = [bot.get_rid()]; q.collision_mask = 3
							var r: Dictionary = space.intersect_ray(q)
							if not r.is_empty():
								bad = "f%d through %s (door open %.2f) step %.2f" % [f, (r["collider"] as Node).get_class() + ":" + String((r["collider"] as Node).name), door.open, prev.distance_to(p)]; break
						if signf(p.z) != signf(prev.z) and absf(lerpf(prev.x, p.x, prev.z / (prev.z - p.z))) > 0.62 and bad == "":
							bad = "f%d crossed the wall line at x=%.2f" % [f, p.x]
					prev = p
				var ok: bool = signf(bot.global_position.z) != side
				if bad != "": n_bad += 1
				print("side %+d x %.1f d %.2f -> %s | %s" % [int(side), x0, d0, "got through the doorway" if ok else "still on its side z %.2f" % bot.global_position.z, bad if bad != "" else "clean"])
	print("DOOR %s: bad %d" % [dk, n_bad])
	Workshop.remove(id)
	quit()
