extends SceneTree
## co-op looks: the client wears scout / jungle skin / flame aura / gold-ish finish (in memory only);
## the host must see the same on its teammate. Screens: the client's own soldier (3rd person) and the host's view of it.
var role := "host"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/cskin_%s_%s.png" % [role, n])
func _run() -> void:
	role = OS.get_cmdline_user_args()[0]
	await process_frame
	var Net = root.get_node("Net"); var C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	C.view_fp = false; C.zloadout = ["m4", "pistol", "knife"]; C.loadout = ["m4", "pistol", "knife"]
	if role == "client":
		var d: Dictionary = Profile._d
		d["equip"]["body"] = "body_scout"; d["equip"]["skin_scout"] = "skin_scout_jungle"; d["equip"]["cfx"] = "cfx_flame"; d["equip"]["wfx"] = "wfx_frost"
		d["equip"]["suit"] = "suit_crimson"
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
		if f == 180: await _shot("look")
	quit()
