extends SceneTree
## bots must never come out through a wall or a shut door: a wall line at z = 0 with doors in it, 6 v 6 deathmatch bots
## on both sides fight for a while; every frame each bot's step is checked: crossing z = 0 outside a door gap = through
## the wall; through a gap whose door is shut = through the door. Prints how it happened (one-frame jump or a push).
const DOORS := [["door_steel", -12.0], ["door_wood", 4.0], ["wall_door", 16.0]]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"w": 60, "h": 40, "size": 60, "shape": "rect", "floor": "conc", "theme": "city", "objs": []}
	me._rebuild()
	for dd in DOORS:
		me._target = Vector3(dd[1], 0, 0); me.add_obj(dd[0])
	for x in [-28.0, -24.0, -20.0, -16.0, -8.0, -4.0, 0.0, 8.0, 12.0, 20.0, 24.0, 28.0]:
		me._target = Vector3(x, 0, 0); me.add_obj("wall_conc")
	for x in [-20.0, 0.0, 20.0]:
		me._target = Vector3(x, 0, -14); me.add_obj("sp_ffa"); me._target = Vector3(x, 0, 14); me.add_obj("sp_ffa")
	var id := me._save()
	me.queue_free()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 11
	change_scene_to_file("res://Deathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 30: await physics_frame
	var sc = current_scene
	sc.player.global_position = Vector3(0, 30, -18); sc.player.set_physics_process(false)   # (out of the way)
	var gaps := []
	for d in Door.all: gaps.append([d.global_position.x, d])
	gaps.append([16.0, null])
	var prev := {}
	var bad := []
	var frames := int(OS.get_environment("FRAMES")) if OS.has_environment("FRAMES") else 4800
	for f in frames:
		await physics_frame
		for b in sc.find_children("*", "BotPlayer", true, false):
			var p: Vector3 = b.global_position
			if prev.has(b) and b.alive:
				var q: Vector3 = prev[b]
				if signf(q.z) != signf(p.z) and q.distance_to(p) < 3.0:
					var t := q.z / (q.z - p.z); var x := lerpf(q.x, p.x, t)
					var kind := "wall"
					for g in gaps:
						if absf(x - float(g[0]) + 0.0) < 0.75:
							kind = "gap"
							if g[1] != null and g[1].open < 0.35 and not g[1].broken: kind = "shut door (open %.2f)" % g[1].open
					if kind != "gap":
						bad.append("f%d %s x=%.2f step %.2f m (%s) wedge tries %d" % [f, kind, x, q.distance_to(p), "JUMP" if q.distance_to(p) > 0.4 else "push", b._tries])
			prev[b] = p
	print("CROSSINGS through walls / shut doors: %d" % bad.size())
	for s in bad.slice(0, 30): print("  ", s)
	Workshop.remove(id)
	quit()
