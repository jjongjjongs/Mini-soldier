extends SceneTree
## 85 % soldiers, the real way: a deathmatch with one bot -> sizes, standing / crouched eyes; body shot vs head shot
## from first person (head line moved with the size); the bot shoots back (hits the smaller body); screenshots TP + FP
func _initialize() -> void: _run()
func shot(n: String) -> void: root.get_viewport().get_texture().get_image().save_png("/tmp/sz_%s.png" % n)
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var o2 := [["door_steel", 0.0, 0.0, -6.0, 0.0, 1.0, "", 1], ["container", 6.0, 0.0, -8.0, 0.0, 1.0, "", 1], ["crate", -4.0, 0.0, -3.0, 0.0, 1.0, "", 1],
		["sp_ffa", 0, 0, 8, 0, 1.0, "", 0], ["sp_ffa", 0, 0, -14, 0, 1.0, "", 0]]
	var id := Workshop.save_item("map", "크기 시험", {"size": 40, "w": 40, "h": 40, "theme": "city", "objs": o2})
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false; C.loadout = ["m4", "pistol", "knife"]
	MapEditor.test_bots = 1
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var b = sc.find_children("*", "BotPlayer", true, false)[0]
	b.frozen = true; b.global_position = Vector3(0, 0.05, -2); b.velocity = Vector3.ZERO
	pl.global_position = Vector3(1.2, 0.05, 6); pl.velocity = Vector3.ZERO
	for i in 30:
		pl.face(Vector3(0, 1.2, -6)); await physics_frame
	print("PLAYER capsule h %.2f r %.2f, eye %.2f, model scale %.2f" % [pl._shape.height, pl._shape.radius, pl.eye_h, pl._soldier.scale.x])
	shot("tp")
	C.request_crouch() if C.has_method("request_crouch") else null
	for i in 40: await physics_frame
	print("CROUCHED capsule h %.2f eye %.2f" % [pl._shape.height, pl.eye_h])
	C.request_crouch() if C.has_method("request_crouch") else null
	for i in 40: await physics_frame
	# first person: body shot, then head shot (the bot stands still, 8 m away)
	C.view_fp = true
	pl.global_position = Vector3(0, 0.05, 6); pl.velocity = Vector3.ZERO
	for i in 30: pl.face(Vector3(0, 1.0, -2)); await physics_frame
	shot("fp")
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var res := {}
	for part in [["body", 0.85], ["head", 1.45]]:
		b.hp = 100
		var dy: float = float(part[1]) - cam.global_position.y; var dz: float = cam.global_position.z - (-2.0)
		for i in 6:
			pl.face(Vector3(0, 1.0, -2)); pl.aim_pitch = rad_to_deg(atan2(dy, dz)); await process_frame
		C.spread_deg = 0.0; pl._fire_cd = 0.0; pl._bloom = 0.0; pl.aim_pitch = rad_to_deg(atan2(dy, dz))
		pl._shoot(Weapons.get_w(pl._wid()))
		for i in 3: await physics_frame
		res[part[0]] = 100 - int(b.hp)
	print("SHOTS %s: body %d dmg, head %d dmg (x%.1f)" % [pl._wid(), res["body"], res["head"], float(res["head"]) / maxf(1.0, float(res["body"]))])
	# the bot fights back
	C.view_fp = false
	C.hp = 100
	b.hp = 100; b.frozen = false; b._target = pl
	var hp0: int = C.hp
	for i in 400:
		await physics_frame
		if C.hp < hp0 - 30: break
	print("BOT hits the 85%% player: hp %d -> %d" % [hp0, C.hp])
	Workshop.remove(id)
	quit()
