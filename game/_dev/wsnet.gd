extends SceneTree
## co-op looks: the client wears scout / jungle skin / flame aura / gold-ish finish (in memory only);
## the host must see the same on its teammate. Screens: the client's own soldier (3rd person) and the host's view of it.
var role := "host"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/wsnet_%s_%s.png" % [role, n])
func _run() -> void:
	role = OS.get_cmdline_user_args()[0]
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = false; C.zloadout = ["m4", "pistol", "knife"]; C.loadout = ["m4", "pistol", "knife"]
	if role == "client":
		var d: Dictionary = Profile._d
		# a 제작 skin that exists only in this phone's memory: the host can only see it through the lobby entry
		Workshop._loaded = true
		Workshop._items = [{"id": "ws_net_test", "kind": "skin", "name": "핑크 디지털", "t": 1, "data": {"body": "scout", "parts": {
			"R_Uniform": {"c": "#e87aa0", "c2": "#ffffff", "p": 2, "s": 1.0}, "R_Gear": {"c": "#3c6fd8"}, "R_Helmet": {"c": "#f0c040"}}}},
			{"id": "ws_net_fx", "kind": "effect", "name": "별 꼬리", "t": 2, "data": {"type": "cfx", "shape": "star", "at": "body", "c1": "#ffe14d", "c2": "#ff5fa8", "size": 1.6, "n": 2.0}}]
		d["equip"]["cfx"] = "ws_net_fx"
		Workshop._items.append({"id": "ws_net_gun", "kind": "gun", "name": "드럼 소총", "t": 3, "data": {"base": "rpk", "c_main": "#e0543e", "c_acc": "#f0c040",
			"parts": {"rc": "rc_heavy", "hg": "hg_long", "mz": "mz_supp", "st": "st_skeleton", "sg": "sg_holo", "mg": "mg_drum", "fg": "fg_vert"}}})
		C.zloadout[0] = "ws_net_gun"; C.loadout[0] = "ws_net_gun"
		if not "body_scout" in d["owned"]: d["owned"].append("body_scout")
		d["equip"]["body"] = "body_scout"; d["equip"]["skin_scout"] = "ws_net_test"
	if role == "host":
		Net.host_room()
		var t := 0
		while not (Net.lobby.size() >= 2 and Net.all_ready()) and t < 1800: await process_frame; t += 1
		Net.start_match()
	else:
		for i in 60: await process_frame
		Net.join("127.0.0.1")
		var t := 0
		while Net.lobby.size() < 2 and t < 900: await process_frame; t += 1
		Net.set_ready(true)
	var t2 := 0
	while not (current_scene and current_scene.name == "Main") and t2 < 900: await process_frame; t2 += 1
	for i in 90: await process_frame
	var sc = current_scene; var pl = sc.player
	for u in sc.find_children("*", "UpgradeShop", true, false): u.process_mode = Node.PROCESS_MODE_DISABLED; u.visible = false
	for n in sc.find_children("*", "Node", true, false):
		if n is WaveManager: n.process_mode = Node.PROCESS_MODE_DISABLED
	# client walks a little (moving-only effects), host looks at it from the front
	for f in 240:
		if role == "client": C.move = Vector2(0, -0.6) if (f / 60) % 2 == 0 else Vector2(0, 0.6)
		if role == "host" and Net.game.puppets.size():
			var rp = Net.game.puppets.values()[0]
			var cam := Camera3D.new() if f == 120 else null
			if cam:
				sc.add_child(cam); cam.fov = 45; cam.current = true
				cam.global_position = rp.global_position + rp.global_transform.basis.z * -3.5 + Vector3(0, 1.6, 0)
				cam.look_at(rp.global_position + Vector3(0, 1.1, 0))
		await physics_frame
		if f == 180:
			if role == "host": print("HOST sees teammate skin keys ", Net.game.puppets.values()[0]._body.skin.keys(), " local item? ", not Workshop.get_item("ws_net_test").is_empty(), " fx defs ", FxCos.defs.keys(), " cfx node ", Net.game.puppets.values()[0]._body.find_children("CharFx", "", true, false).size(), " gun ", Net.game.puppets.values()[0]._body.weapon, " custom model ", Net.game.puppets.values()[0]._body._wmodel.name, " gun defs ", GunKit.defs.keys())
			await _shot("look")
	quit()
