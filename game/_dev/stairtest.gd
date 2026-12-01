extends SceneTree
## stairs in an imported map (real steps, no hidden ramp): the player walks up the 3.2 m steps onto the deck,
## and back down; a bot sent up there. Uses the newest 맵으로 쓰기 map (harbor_town, deck at x 16 z 14 + 1.13 m).
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var id := ""
	for it in Workshop.items("map"): if (it["data"] as Dictionary).get("as_is", false): id = it["id"]; break
	var d: Dictionary = Workshop.get_item(id)["data"]
	var o0: Array = d["objs"][0]
	var base := 0.0
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 1
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var hq := PhysicsRayQueryParameters3D.create(Vector3(9.0 + float(o0[1]), 50, 14.0 + float(o0[3])), Vector3(9.0 + float(o0[1]), -5, 14.0 + float(o0[3])))
	base = (pl.get_world_3d().direct_space_state.intersect_ray(hq)["position"] as Vector3).y      # the map's ground there
	for b in sc.find_children("*", "BotPlayer", true, false): b.frozen = true; b.global_position = Vector3(-25, base + 0.2, 25)
	# steps_32 at Blender (14, -14) -> game (14, 14): steps rise toward +x up to the deck at x 14..22
	var start := Vector3(9.0 + float(o0[1]), base + 0.2, 14.0 + float(o0[3])); var goal := Vector3(17.5 + float(o0[1]), 0, 14.0 + float(o0[3]))
	pl.global_position = start; pl.velocity = Vector3.ZERO
	for i in 20: await physics_frame
	var maxy := -9.0; var jumps := 0
	for f in 300:
		pl.face(Vector3(goal.x, pl.global_position.y + 1.4, goal.z)); C.move = Vector2(0, -1)
		await physics_frame
		maxy = maxf(maxy, pl.global_position.y)
		if f == 60: root.get_viewport().get_texture().get_image().save_png("/tmp/stair_up.png")
		if Vector2(pl.global_position.x - goal.x, pl.global_position.z - goal.z).length() < 0.5: break
	C.move = Vector2.ZERO
	print("UP the steps: at (%.1f, %.2f) deck top %.2f, reached %s" % [pl.global_position.x, pl.global_position.y, base + 3.2, pl.global_position.y > base + 3.0])
	var bump := 0.0; var lasty: float = pl.global_position.y
	for f in 300:
		pl.face(Vector3(start.x, pl.global_position.y + 1.4, start.z)); C.move = Vector2(0, -1)
		await physics_frame
		if pl.global_position.y > lasty + 0.05: bump += pl.global_position.y - lasty
		lasty = pl.global_position.y
		if Vector2(pl.global_position.x - start.x, pl.global_position.z - start.z).length() < 0.5: break
	C.move = Vector2.ZERO
	print("DOWN: at y %.2f (ground %.2f) hops on the way %.2f m" % [pl.global_position.y, base, bump])
	pl.global_position = Vector3(-25, base + 1.0, -25); pl.velocity = Vector3.ZERO      # (out of the bot's way)
	var b = sc.find_children("*", "BotPlayer", true, false)[0]
	b.frozen = false; b.global_position = start; b.objective = Vector3(goal.x, base + 3.2, goal.z); b._target = null
	var by := -9.0
	for f in 600:
		await physics_frame; b._target = null
		by = maxf(by, b.global_position.y)
		if f % 60 == 0: print("  bot f%d pos %s vel %s floor %s next %s" % [f, b.global_position.snapped(Vector3.ONE * 0.01), b.velocity.snapped(Vector3.ONE * 0.1), b.is_on_floor(), b._agent.get_next_path_position().snapped(Vector3.ONE * 0.1)])
	print("BOT up the steps: highest %.2f (deck %.2f)" % [by, base + 3.2])
	quit()
