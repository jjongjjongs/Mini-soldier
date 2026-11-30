extends SceneTree
## 3rd-batch objects the real way: editor (wires between poles), then a match: chain-link fence stops walking but not shots /
## a bot's sight, bush is walk-in, wide ramp, bots on the map
const OBJS := [["sandbags", -30, -30, 0], ["sandbag_corner", -22, -30, 0], ["sandbag_ring", -12, -30, 0], ["barrier_arm", 0, -30, 0],
	["hedgehog", 8, -30, 0], ["pallets", 14, -30, 0], ["dumpster", 20, -30, 0], ["bus_stop", 28, -30, 0], ["fuel_canopy", -26, -14, 0],
	["chain_fence", 0, 0, 0], ["chain_fence", 4, 0, 0], ["wall_broken", 12, -14, 0], ["ramp_wide", 26, -14, 0], ["road_marks", -8, 14, 0],
	["manhole", -8, 14, 0], ["vending", 4, 14, 0], ["traffic_light", 10, 14, 0], ["billboard", 18, 14, 0], ["mailbox", 24, 14, 0],
	["scaffold", 30, 14, 0], ["tree_leafy", -28, 28, 0], ["bush", -18, 28, 0], ["rocks", -10, 28, 0],
	["utility_pole", -30, 36, 0], ["utility_pole", -10, 36, 0], ["utility_pole", 10, 37, 0], ["utility_pole", 28, 33, 0]]
const SPOTS := [["sp_ffa", 2, 0, -6], ["sp_ffa", 2, 0, 6], ["sp_ffa", 26, 1.6, -11], ["sp_ffa", -18, 0, 28]]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var objs := []
	for o in OBJS: objs.append([o[0], o[1], 0.0, o[2], o[3], 1.0, "", MapKit.default_mode(o[0])])
	for s in SPOTS: objs.append([s[0], s[1], s[2], s[3], 0.0, 1.0, "", 0])
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"size": 80, "theme": "city", "objs": objs}; me._rebuild(); me._name.text = "3차 오브젝트 시험"
	print("CHECK ", me.check()["ok"], " wires ", me._wires.get_child_count())
	me._view("3d"); me._target = Vector3(0, 0, 0); me._dist = 75.0; me._place_cam()
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mk3_editor.png")
	me._target = Vector3(0, 6, 36); me._dist = 40.0; me._pitch = -0.3; me._yaw = 0.0; me._place_cam()
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mk3_wires.png")
	var id := me._save()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var walk := func(a: Vector3, b: Vector3, frames: int) -> Vector3:
		pl.global_position = a; pl.velocity = Vector3.ZERO
		for f in frames:
			pl.face(Vector3(b.x, pl.global_position.y + 1.4, b.z)); C.move = Vector2(0, -1)
			await physics_frame
			if Vector2(pl.global_position.x - b.x, pl.global_position.z - b.z).length() < 0.6: break
		C.move = Vector2.ZERO
		return pl.global_position
	var e1: Vector3 = await walk.call(Vector3(1, 1, -5), Vector3(1, 1, 5), 150)
	print("FENCE walk from z=-5 to 5 -> stopped at z=%.2f" % e1.z)
	var sp: PhysicsDirectSpaceState3D = sc.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(1, 1.4, -5), Vector3(1, 1.4, 5)); q.collision_mask = 1; q.exclude = [pl.get_rid()]
	print("FENCE shot ray (player / bot mask 1) hit: ", not sp.intersect_ray(q).is_empty())
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(1, 1.4, -5), Vector3(1, 1.4, 5)); q2.exclude = [pl.get_rid()]
	print("FENCE body-mask ray hit: ", not sp.intersect_ray(q2).is_empty())
	var e2: Vector3 = await walk.call(Vector3(-18, 1, 23), Vector3(-18, 1, 28), 100)
	print("BUSH walk in -> z=%.2f" % e2.z)
	var e3: Vector3 = await walk.call(Vector3(18, 1, -14), Vector3(27, 1, -14), 140)
	print("RAMP top y=%.2f" % e3.y)
	await walk.call(Vector3(1, 1, -4), Vector3(1, 1, 3), 40)
	pl.face(Vector3(1, 1.4, 10))
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mk3_fence.png")
	MapEditor.test_bots = -1
	C.sel_map = id; C.reset()
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 30: await process_frame
	sc = current_scene
	var bots := sc.find_children("*", "BotPlayer", true, false)
	var p0 := bots.map(func(b): return (b as Node3D).global_position)
	for i in 600: await physics_frame
	var moved := 0
	for k in bots.size(): if is_instance_valid(bots[k]) and (bots[k] as Node3D).global_position.distance_to(p0[k]) > 3.0: moved += 1
	print("BOTS ", bots.size(), " moved ", moved, " intel ", MapIntel.points.size())
	root.get_viewport().get_texture().get_image().save_png("/tmp/mk3_play.png")
	quit()
