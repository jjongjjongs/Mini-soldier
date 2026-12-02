extends SceneTree
## the pieces the built-in maps are made of, in 제작 · 맵: the new categories list them (cards with thumbnails), they go
## on a map, and in a match they are solid (walk into the bus / the taxi / the hanok hall: stopped) or not (crosswalk).
func _initialize() -> void: _run()
func shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/kx_%s.png" % n)
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"w": 80, "h": 50, "size": 80, "shape": "rect", "floor": "asph", "theme": "city", "objs": []}
	me._rebuild()
	for c in ["학교", "산사", "도시", "훈련"]:
		print("CAT %s: %s" % [c, MapKit.ids(c).map(func(i): return MapKit.info(i)["name"])])
	var P := {"hanok_hall": Vector3(-25, 0, -8), "school_bus": Vector3(0, 0, -8), "city_car_taxi": Vector3(14, 0, -8), "city_trafficlight": Vector3(22, 0, -8),
		"city_decal_crosswalk": Vector3(14, 0, 8), "paper_target": Vector3(-8, 0, 8), "pine": Vector3(-30, 0, 12), "stone_pagoda": Vector3(-14, 0, 12),
		"basket_hoop": Vector3(4, 0, 10), "city_building_small_1": Vector3(30, 0, 12)}
	for id in P: me._target = P[id]; me.add_obj(id)
	me._target = Vector3(-38, 0, -22); me.add_obj("sp_ffa"); me._target = Vector3(38, 0, 22); me.add_obj("sp_ffa")
	me._sel = -1; me._update_sel()
	me._view("3d"); me._target = Vector3(0, 0, 0); me._dist = 70; me._yaw = 0.2; me._pitch = -0.55; me._place_cam()
	me._cat = "학교"; me._catalog(); await shot("editor_school")
	me._cat = "도시"; me._catalog(); await shot("editor_city")
	var id := me._save(); me.queue_free()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 1
	change_scene_to_file("res://Deathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 240: await physics_frame
	var sc = current_scene; var pl = sc.player
	var bot: BotPlayer = sc.find_children("*", "BotPlayer", true, false)[0]; bot.frozen = true; bot.global_position = Vector3(38, 0.3, 22)
	pl.invuln_t = 999.0
	for t in [["school_bus", Vector3(0, 0.3, -14), Vector3(0, 0, -8)], ["city_car_taxi", Vector3(14, 0.3, -14), Vector3(14, 0, -8)],
			["hanok_hall", Vector3(-25, 0.3, -22), Vector3(-25, 0, -8)], ["city_decal_crosswalk", Vector3(14, 0.3, 3), Vector3(14, 0, 13)]]:
		pl.global_position = t[1]; pl.velocity = Vector3.ZERO
		for f in 150:
			pl.face(Vector3(t[2].x, pl.global_position.y + 1.4, t[2].z)); C.move = Vector2(0, -1)
			await physics_frame
		C.move = Vector2.ZERO
		print("WALK into %-22s from %s -> stopped at %s (centre %s)" % [t[0], t[1], pl.global_position.snapped(Vector3.ONE * 0.1), t[2]])
	pl.global_position = Vector3(0, 0.3, 4); pl.face(Vector3(-10, 2.0, -8))
	for i in 20: await physics_frame
	await shot("match")
	Workshop.remove(id)
	quit()
