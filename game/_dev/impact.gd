extends SceneTree
## Hit sounds real path: sortie -> survival match (third person) -> fire the equipped rifle (Controls.fire_held) at
## a zombie body / head, a frozen zombie, and each boss from the front / back; print which impact sound played.
## usage: godot ... -s _dev/impact.gd -- <outdir> [fp]
var out := "/tmp/imp"
func _initialize() -> void: _run()
func _press(C) -> void:
	C.fire_held = true
	for k in 2: await physics_frame
	C.fire_held = false
	for k in 12: await physics_frame
func _heard() -> String:
	var S = root.get_node("Sfx"); var got := []
	for p in S._pool:
		if p.playing and p.stream and String(p.stream.resource_path).contains("hit_"): got.append(String(p.stream.resource_path).get_file().get_basename() + " %.1fdB" % p.volume_db)
		elif p.playing and p.stream == S._bank.get("hit"): got.append("OLD-BEEP")
	return ", ".join(got)
func _run() -> void:
	if OS.get_cmdline_user_args().size() > 0: out = OS.get_cmdline_user_args()[0]
	await process_frame
	DirAccess.make_dir_recursive_absolute(out)
	var C = root.get_node("Controls")
	var S = root.get_node("Sfx")
	print("LOADED ", S.FILES.filter(func(n): return S._bank.has(n)).size(), "/", S.FILES.size())
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var so = load("res://sortie.gd").new().setup("웨이브 서바이벌", "PvE · 좀비 방어", "res://Main.tscn", "survival")
	current_scene.add_child(so)
	for i in 10: await process_frame
	C.sel_map = "reststop"; C.view_fp = "fp" in OS.get_cmdline_user_args()
	so._launch()
	for i in 60: await process_frame
	var pl = current_scene.player
	for w in current_scene.find_children("*", "WaveManager", true, false): w.process_mode = Node.PROCESS_MODE_DISABLED
	for u in current_scene.find_children("*", "UpgradeShop", true, false): u.visible = false; u.process_mode = Node.PROCESS_MODE_DISABLED
	C.prep_left = -1.0; C.shop_open = false
	for z in current_scene.get_tree().get_nodes_in_group("zombie"): z.queue_free()
	C.loadout[0] = "m4"; pl._equip(0, true)
	for k in 20: await physics_frame
	for k in 150: await physics_frame
	print("HOLDING ", C.weapon_id, " ammo ", C.ammo, " reloading ", C.reloading)
	var arena: Node = pl.get_parent()
	var cases := [["zombie", "body", false, ""], ["zombie", "head", false, ""], ["zombie", "body", false, "frozen"],
		["armor", "body", false, ""], ["armor", "body", true, ""], ["brute", "body", false, ""], ["brute", "body", true, ""],
		["fire", "body", false, ""], ["fire", "body", true, ""], ["scream", "head", false, ""], ["scream", "body", true, ""]]
	for c in cases:
		var z: Zombie = Zombie.new() if c[0] == "zombie" else WaveManager.make_boss(c[0])
		z.player = null; arena.add_child(z)
		await physics_frame
		z.set_physics_process(false); z.hp = 99999.0
		pl.aim_pitch = 0.0
		for k in 3: await physics_frame
		var cam := root.get_viewport().get_camera_3d()
		var f := -cam.global_transform.basis.z
		var hit_y: float = (Soldier.head_line(z) + 0.15) if c[1] == "head" else Soldier.head_line(z) * 0.6
		var at: Vector3 = cam.global_position + f * 7.0
		z.global_position = at - Vector3(0, hit_y, 0)
		var face: Vector3 = pl.global_position; face.y = z.global_position.y
		z.look_at(face, Vector3.UP)                                  # -Z (front) toward the player
		if c[2]: z.rotate_y(PI)                                      # turned away
		if c[3] == "frozen": z._frozen_t = 5.0
		for k in 3: await physics_frame
		C.ammo = maxi(C.ammo, 10); C.reloading = false
		S.last_impact = "-"; S.log_on = true; S.heard.clear()
		await _press(C)
		var first: String = S.last_impact
		if c[0] != "zombie":                                     # keep firing ~3 s: how often does the boss cry out?
			for k in 12: C.ammo = 10; await _press(C)
		var hurts: Array = S.heard.filter(func(n): return String(n).contains("hurt"))
		S.last_impact = first + "  hurt:" + str(hurts)
		print("%-7s %-5s %-6s %-6s -> %s  hp %d  y %.2f hl %.2f" % [c[0], c[1], "back" if c[2] else "front", c[3], S.last_impact + "  " + _heard(), z.hp, z.global_position.y, Soldier.head_line(z)])
		if c[0] == "armor" and not c[2]: root.get_viewport().get_texture().get_image().save_png(out + "/armor_front.png")
		z.queue_free()
		for k in 20: await physics_frame
	quit()
