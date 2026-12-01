extends SceneTree
## generic "walked through something" detector: every physics frame, each live bot's step (prev -> now, under 3 m, so
## respawns don't count) is ray-cast at knee and chest height against walls / doors / glass; a hit = it went through.
## Maps: MAP=kit (wall line with doors) | MAP=import (two_storey.glb as a map, MS_IMPORT_DIR) | MAP=<built-in sel_map id>
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()   # (harness: compiled before the autoloads)
	var which := OS.get_environment("MAP"); var id := ""
	var C = root.get_node("Controls")
	if which == "kit":
		var me := MapEditor.new(); current_scene.add_child(me)
		for i in 10: await process_frame
		me._d = {"w": 60, "h": 40, "size": 60, "shape": "rect", "floor": "conc", "theme": "city", "objs": []}
		me._rebuild()
		for dd in [["door_steel", -12.0], ["door_wood", 4.0], ["wall_door", 16.0], ["window_wall", -4.0]]:
			me._target = Vector3(dd[1], 0, 0); me.add_obj(dd[0])
		for x in [-28.0, -24.0, -20.0, -16.0, -8.0, 0.0, 8.0, 12.0, 20.0, 24.0, 28.0]:
			me._target = Vector3(x, 0, 0); me.add_obj("wall_conc")
		for x in [-20.0, 0.0, 20.0]:
			me._target = Vector3(x, 0, -14); me.add_obj("sp_ffa"); me._target = Vector3(x, 0, 14); me.add_obj("sp_ffa")
		id = me._save(); me.queue_free()
	elif which == "import":
		var res := ModelLib.load_source(OS.get_environment("MS_IMPORT_DIR") + "/two_storey.glb")
		var mid := String(Workshop.get_item(ModelLib.add(res, "2층 건물", {"height": 0.0, "unit": 1.0, "rx": 0, "ry": 0, "col": "shape", "floor": true}, null))["data"]["mid"])
		var m := MapKit.info(mid); var off: Array = m["off"]
		var ox := -float(off[0]); var oz := -float(off[1])
		var objs := [[mid, ox, 0.05, oz, 0.0, 1.0, "", 1]]
		for p in [[-3.0, 0.45, 1.0], [-1.0, 0.45, -1.0], [-20.0, 0.25, -20.0], [20.0, 0.25, 20.0], [20.0, 0.25, -20.0], [-20.0, 0.25, 20.0]]:
			objs.append(["sp_ffa", p[0] + ox, p[1], p[2] + oz, 0.0, 1.0, "", 0])
		id = Workshop.save_item("map", "pass", {"size": 60, "w": 60, "h": 60, "theme": "city", "as_is": true, "models": {mid: m}, "objs": objs})
	else:
		id = which
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 11
	change_scene_to_file("res://Deathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 30: await physics_frame
	var sc = current_scene
	sc.player.global_position = Vector3(0, 60, 0); sc.player.set_physics_process(false); sc.player.remove_from_group("combatant")
	var prev := {}; var bad := []; var space: PhysicsDirectSpaceState3D = sc.get_world_3d().direct_space_state
	var frames := int(OS.get_environment("FRAMES")) if OS.has_environment("FRAMES") else 4800
	for f in frames:
		await physics_frame
		var bots: Array = sc.find_children("*", "BotPlayer", true, false)
		var ex := bots.map(func(b): return b.get_rid()); ex.append(sc.player.get_rid())
		for b in bots:
			var p: Vector3 = b.global_position
			if prev.has(b) and b.alive and prev[b].distance_to(p) < 3.0 and prev[b].distance_to(p) > 0.001:
				for h in [0.5, 1.2]:
					var q := PhysicsRayQueryParameters3D.create(prev[b] + Vector3(0, h, 0), p + Vector3(0, h, 0)); q.collision_mask = 3; q.exclude = ex
					var r := space.intersect_ray(q)
					if not r.is_empty():
						var col: Node = r["collider"]
						bad.append("f%d %s through %s/%s at %s, step %.2f m, floor %s, tries %d, side %.2f" % [f, b.name, col.get_parent().name, col.name, (r["position"] as Vector3).snapped(Vector3.ONE * 0.01), prev[b].distance_to(p), b.is_on_floor(), b._tries, b._side_t])
						break
			prev[b] = p
	print("[%s] steps through something: %d" % [which, bad.size()])
	for s in bad.slice(0, 25): print("  ", s)
	if which in ["kit", "import"]: Workshop.remove(id)
	quit()
