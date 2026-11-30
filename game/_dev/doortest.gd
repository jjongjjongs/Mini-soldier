extends SceneTree
## doors the real way: editor (opening per door) -> match: shut steel door stops you, the action button opens it, the wooden door
## is shot down with the rifle, the gate stops you but not shots, the glass door opens by itself, a half shutter = crouch,
## then bots on the map open doors
# row of doors along x at z = 0, each in its own wall; walls between them close the line
const DOORS := [["door_steel", -24, 0.0], ["door_wood", -16, 0.34], ["door_double", -6, 0.5], ["door_shutter", 6, 0.5], ["door_gate", 18, 0.0], ["door_auto", 30, 0.0]]
func _initialize() -> void: _run()
func _btn(host: Node, txt: String) -> Button:
	for b in host.find_children("*", "Button", true, false):
		if (b as Button).text == txt and (b as Button).is_visible_in_tree(): return b
	return null
func _shot(n: String) -> void:
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/dt_%s.png" % n)
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"w": 90, "h": 50, "size": 90, "shape": "rect", "floor": "conc", "theme": "city", "objs": []}
	me._rebuild()
	for dd in DOORS:
		me._target = Vector3(dd[1], 0, 0); me.add_obj(dd[0])
		if float(dd[2]) > 0.0: me._setv(8, float(dd[2]), true)
	me._sel = 2; me._setv(9, 0.0, true)                        # 양문: right leaf shut
	for x in [-44, -40, -36, -32, -20, -12, -2, 2, 12, 24, 36, 40, 44]:
		me._target = Vector3(x, 0, 0); me.add_obj("wall_conc")
	me._target = Vector3(0, 0, -15); me.add_obj("sp_red"); me._target = Vector3(0, 0, 15); me.add_obj("sp_blue")
	me._target = Vector3(-30, 0, -15); me.add_obj("sp_red"); me._target = Vector3(30, 0, 15); me.add_obj("sp_blue")
	me._sel = 1; me._update_sel()
	print("CHECK ", me.check()["ok"])
	me._view("3d"); me._target = Vector3(0, 1, 0); me._yaw = 0.25; me._pitch = -0.35; me._dist = 46; me._place_cam()
	await _shot("editor")
	var id := me._save()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false; C.loadout[0] = "m4"
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	print("DOORS in match ", Door.all.size())
	var walk := func(a: Vector3, b: Vector3, frames: int) -> Vector3:
		if a != Vector3.INF: pl.global_position = a; pl.velocity = Vector3.ZERO
		for f in frames:
			pl.face(Vector3(b.x, pl.global_position.y + 1.4, b.z)); C.move = Vector2(0, -1)
			await physics_frame
		C.move = Vector2.ZERO
		return pl.global_position
	# 1. steel door shut: blocked; action button opens it; through
	var e: Vector3 = await walk.call(Vector3(-24, 1, -4), Vector3(-24, 1, 4), 90)
	print("STEEL shut: stopped at z=%.2f  label '%s'" % [e.z, C.act_label])
	C.act_held = true
	for i in 3:
		await process_frame
	C.act_held = false
	for i in 60: await physics_frame
	e = await walk.call(Vector3.INF, Vector3(-24, 1, 4), 90)
	print("STEEL opened (target %.1f): now z=%.2f" % [Door.all[0].target, e.z])
	await _shot("steel")
	# 2. wooden door: shoot it down with the rifle (the real fire path)
	pl.global_position = Vector3(-16, 0.5, -5); pl.face(Vector3(-15.8, 1.2, 0.2))
	var shots0: int = C.shots
	for f in 240:
		C.fire_held = true; await physics_frame
		if Door.all[1].broken: break
	C.fire_held = false
	print("WOOD broken %s after %d shots, hp %d" % [Door.all[1].broken, C.shots - shots0, Door.all[1].hp])
	await _shot("wood")
	# 3. gate shut: stops you, not shots
	e = await walk.call(Vector3(18, 1, -4), Vector3(18, 1, 4), 90)
	var q := PhysicsRayQueryParameters3D.create(Vector3(18.5, 1.2, -3), Vector3(18.5, 1.2, 3)); q.collision_mask = 1; q.exclude = [pl.get_rid()]
	print("GATE: stopped z=%.2f, shot ray blocked %s" % [e.z, not sc.get_world_3d().direct_space_state.intersect_ray(q).is_empty()])
	# 4. glass auto door
	e = await walk.call(Vector3(30, 1, -6), Vector3(30, 1, 5), 150)
	print("AUTO: through to z=%.2f (open %.2f)" % [e.z, Door.all[5].open])
	await _shot("auto")
	# 5. half shutter: standing blocked, crouched through
	e = await walk.call(Vector3(6, 1, -4), Vector3(6, 1, 4), 90)
	print("SHUTTER half standing: z=%.2f" % e.z)
	pl._set_crouch(true)
	e = await walk.call(Vector3.INF, Vector3(6, 1, 4), 160)
	pl._set_crouch(false)
	print("SHUTTER half crouched: z=%.2f" % e.z)
	await _shot("shutter")
	# 6. bots open doors
	MapEditor.test_bots = -1
	C.sel_map = id; C.reset()
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 30: await process_frame
	sc = current_scene; sc.player.global_position = Vector3(0, 30, -20)
	var opened := {}
	var crossed := 0
	for f in 1800:
		await physics_frame
		for i in Door.all.size(): if is_instance_valid(Door.all[i]) and Door.all[i].target > 0.5: opened[i] = true
	for b in sc.find_children("*", "BotPlayer", true, false): if is_instance_valid(b) and (b as Node3D).global_position.z * (1 if b.team == 1 else -1) < 0: crossed += 1
	print("BOTS opened doors ", opened.keys(), " bots on the far side ", crossed)
	await _shot("bots")
	MapEditor.test_bots = -1
	quit()
