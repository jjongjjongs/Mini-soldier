extends SceneTree
## 제작 · 맵 catalogue, category 다리: open the editor the real way, tap the 다리 chip, tap every card (each piece goes on
## the map), screenshot; then play-check the pieces are solid where they should be (a body dropped on the deck stands
## on it; one walked into the flood barrier stops).
func _initialize() -> void: _run()
func shot(n: String) -> void:
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/bridge/kit_%s.png" % n)
func tap(c: Control, at: Vector2) -> void:
	var p := root.get_final_transform() * (c.get_global_transform_with_canvas() * at)
	for pr in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pr; e.position = p; e.global_position = p; root.push_input(e)
		await process_frame
func _run() -> void:
	root.size = Vector2i(2000, 923)
	DirAccess.make_dir_recursive_absolute("/tmp/bridge")
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", "")
	for i in 20: await process_frame
	var me: MapEditor = null
	for c in hub.get_children(): if c is MapEditor: me = c
	var idx: int = me._cat_ids.find(OS.get_environment("CAT") if OS.has_environment("CAT") else "다리")
	print("category 다리 index ", idx)
	me._cat_box._x = 0.0
	var chip: Control = me._cat_box.row.get_child(idx)
	me._cat_box._x = clampf(chip.position.x - 300.0, 0.0, 99999.0); me._cat_box.row.position.x = -me._cat_box._x
	await process_frame
	await tap(me._cat_box, chip.position + chip.size * 0.5 - Vector2(me._cat_box._x, 0))
	print("TAP 다리 -> category ", me._cat, " cards ", me._card_ids)
	await shot("cards" + (OS.get_environment("CAT") if OS.has_environment("CAT") else ""))
	if OS.has_environment("CAT"): quit(); return
	var n0: int = me._d["objs"].size()
	for k in me._card_ids.size():
		var c: Control = me._cards.row.get_child(k)
		me._cards._x = clampf(c.position.x - 200.0, 0.0, 99999.0); me._cards.row.position.x = -me._cards._x
		await process_frame
		await tap(me._cards, c.position + c.size * 0.5 - Vector2(me._cards._x, 0))
		var o: Array = me._d["objs"][me._d["objs"].size() - 1]
		o[1] = -24.0 + (k % 4) * 14.0; o[3] = -12.0 + (k / 4) * 14.0      # spread them out to look at
		me._refresh_obj(me._d["objs"].size() - 1, true)
	print("placed ", me._d["objs"].size() - n0, " pieces: ", me._d["objs"].slice(n0).map(func(o): return o[0]))
	await shot("placed")
	# solid check, in a plain world: each piece made the way a match makes it (MapKit.make), a ray down onto it
	var w := Node3D.new(); root.add_child(w)
	for id in ["bridge_deck", "bridge_end", "bridge_pier", "bridge_span", "bridge_stair", "bridge_flood", "bridge_rock", "bridge_trailer", "bridge_helipad", "bridge_campfire"]:
		var o := [id, 0, 0, 0, 0, 1, "", MapKit.default_mode(id)]
		var n := MapKit.make(o); w.add_child(n); n.position = Vector3(1000 + randf() * 0, 0, 0)
		for i in 3: await physics_frame
		var inf := MapKit.info(id); var off: Array = inf.get("off", [0, 0])
		var sp := w.get_world_3d().direct_space_state
		var from := n.position + Vector3(float(off[0]), 30, float(off[1]))
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 60, 0)))
		print("SOLID %-16s %-14s top hit %s" % [id, inf["name"], ("y %.2f" % h["position"].y) if h else "none"])
		n.queue_free(); await physics_frame
	quit()
