extends SceneTree
## tap fire for 6 s with the 폭발 석궁 and with the pistol: shots fired, auto reloads
var C
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	var P = load("res://profile.gd"); P._load(); if not P.owns("zw_xbow"): P._d["owned"].append("zw_xbow")
	for wid in ["xbow", "pistol"]:
		C.reset(); C.view_fp = false
		if wid == "xbow": C.set_zmode(true); C.loadout[0] = "xbow"; C.weapon_id = "xbow"     # 좀비 모드 장비: 폭발 석궁 (bought)
		else: C.set_zmode(false); C.loadout[0] = "m4"; C.loadout[1] = "pistol"
		change_scene_to_file("res://Main.tscn" if wid == "xbow" else "res://Training.tscn")
		for i in 60: await process_frame
		var pl: Node3D = current_scene.player
		if wid == "pistol": pl._equip(1, true); pl.global_position = Vector3(-3, 0.5, 4); pl.face(Vector3(-3, 1.4, -20))
		print(wid, " scene ", current_scene.name, " weapon ", C.weapon_id)
		for i in 20: await physics_frame
		print(wid, " mag ", C.ammo, "/", C.ammo_max)
		var shots := 0; var reloads := 0; var last: int = C.ammo; var was_rel := false
		var t0 := Time.get_ticks_msec()
		var k := 0
		while Time.get_ticks_msec() - t0 < 6000:
			C.fire_held = (k % 10) < 3; k += 1
			await physics_frame
			if C.ammo < last: shots += last - C.ammo
			last = C.ammo
			if C.reloading and not was_rel: reloads += 1
			was_rel = C.reloading
		C.fire_held = false
		print(wid, " in 6 s: shots ", shots, " auto reloads ", reloads, " ammo now ", C.ammo)
	quit()
