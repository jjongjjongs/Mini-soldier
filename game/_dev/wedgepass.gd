extends SceneTree
## a bot whose path is blocked by something its navmesh does not know (a shut door it cannot open, a box dropped after
## the bake) must not come out on the other side of it: it grinds, gives up / goes round, never through.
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
	me._target = Vector3(-20, 0, -14); me.add_obj("sp_ffa"); me._target = Vector3(20, 0, 14); me.add_obj("sp_ffa")
	var id := me._save()
	me.queue_free()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 1
	change_scene_to_file("res://Deathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 30: await physics_frame
	var sc = current_scene
	sc.player.global_position = Vector3(0, 40, -18); sc.player.set_physics_process(false); sc.player.visible = false
	sc.player.remove_from_group("combatant")
	var bot: BotPlayer = sc.find_children("*", "BotPlayer", true, false)[0]
	# case 1: the steel door held shut; case 2: the wall_door gap plugged by a box the navmesh never saw
	var plug := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1.6, 2.6, 0.5)
	cs.shape = bx; plug.add_child(cs); sc.add_child(plug); plug.global_position = Vector3(16, 1.3, 0)
	for cse in [[Vector3(-12, 0.3, -3), Vector3(-12, 0, 8), "steel door held shut"], [Vector3(16, 0.3, -3), Vector3(16, 0, 8), "gap plugged by a box"]]:
		bot.global_position = cse[0]; bot.velocity = Vector3.ZERO; bot.objective = cse[1]
		var through := ""; var prev := bot.global_position; var minz := 0.0
		for f in 1800:
			Door.all[0].target = 0.0; Door.all[0].open = 0.0; Door.all[0]._apply()
			await physics_frame
			var p := bot.global_position
			if prev.z < 0.0 and p.z >= 0.0 and through == "": through = "f%d at x=%.2f step %.2f m" % [f, p.x, prev.distance_to(p)]
			prev = p
		print("%s: came out on the other side: %s | ends at %s" % [cse[2], through if through != "" else "no", bot.global_position.snapped(Vector3.ONE * 0.1)])
	Workshop.remove(id)
	quit()
