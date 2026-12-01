extends SceneTree
## spawns placed against a wall / under something low are moved to the nearest spot a soldier fits, on the same floor
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var res := ModelLib.load_source(OS.get_environment("MS_IMPORT_DIR") + "/low_hall.glb")
	var mid := String(Workshop.get_item(ModelLib.add(res, "낮은 홀", {"height": 0.0, "unit": 1.0, "rx": 0, "ry": 0, "col": "shape", "floor": true}, null))["data"]["mid"])
	ModelLib.map_meta = {}
	var m := MapKit.info(mid); var off: Array = m["off"]
	var ox := -float(off[0]); var oz := -float(off[1])
	var me := MapEditor.new(); me.markers_only = true; current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"size": 60, "w": 60, "h": 60, "theme": "city", "as_is": true, "models": {mid: m},
		"objs": [[mid, ox, 0.05, oz, 0.0, 1.0, "", 1], ["crate", 4.0 + ox, 0.25, 4.0 + oz, 0.0, 1.0, "", 1]]}
	me._rebuild()
	for i in 5: await physics_frame
	for t in [["hall middle", Vector3(-6, 0.25, 0)], ["touching the hall wall", Vector3(-11.9, 0.25, 0)], ["on the crate (1.2 m, ceiling 2.4)", Vector3(4, 1.45, 4)]]:
		var w: Vector3 = (t[1] as Vector3) + Vector3(ox, 0, oz)
		var n0: int = me._d["objs"].size()
		me._put_marker("sp_red", w)
		if me._d["objs"].size() == n0: print("%s: put (%.1f, %.2f, %.1f) -> not placed (no room to stand)" % [t[0], w.x, w.y, w.z]); continue
		var o: Array = me._d["objs"][-1]
		print("%s: put (%.1f, %.2f, %.1f) -> (%.1f, %.2f, %.1f)" % [t[0], w.x, w.y, w.z, float(o[1]), float(o[2]), float(o[3])])
	var sp: PhysicsDirectSpaceState3D = me._world.get_world_3d().direct_space_state
	var up := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(4 + ox, 1.5, 4 + oz), Vector3(4 + ox, 20, 4 + oz)))
	var dn := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(4 + ox, 20, 4 + oz), Vector3(4 + ox, -1, 4 + oz)))
	print("OVER the crate: up-ray hits ", up.get("position"), " down-ray from 20 hits ", dn.get("position"))
	for mask in [1, 3, 0xFFFFFFFF]:
		var sq := PhysicsShapeQueryParameters3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.34; cap.height = 1.83; sq.shape = cap; sq.collision_mask = mask
		sq.transform = Transform3D(Basis(), Vector3(4 + ox, 1.45 + 0.975, 4 + oz))
		var hits := sp.intersect_shape(sq, 8)
		print("SHAPE mask %d -> %s" % [mask, hits.map(func(h): return [h["collider"].name if h["collider"] else "", (h["collider"] as Node).get_parent().name if h["collider"] else ""])])
	var bad: Array = await me.stand_check()
	print("STAND CHECK after auto-fit: ", bad.map(func(x): return x[1]))
	quit()
