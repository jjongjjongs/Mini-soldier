extends SceneTree
## training: machete / axe / chainsaw on a dummy and a paper target (real swing path), and the flash bang
## looking at it vs back turned
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	root.size = Vector2i(1600, 738)
	var C = root.get_node("Controls"); var FX = root.get_node("Fx")
	C.reset(); C.view_fp = false; C.loadout = ["m4", "pistol", "knife"]
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	pl.invuln_t = 999.0
	var dummy: Node3D = sc.find_children("*", "TrainingDummy", true, false)[0]
	var tgt: Node3D = sc.find_children("*", "PopupTarget", true, false)[0]
	for id in ["machete", "axe", "chainsaw", "knife"]:
		C.loadout[2] = id; pl._equip(2, true)
		for i in 30: await physics_frame
		for t in [dummy, tgt]:
			var d: Vector3 = t.global_position
			pl.global_position = d + Vector3(0, 0.3, 1.3); pl.face(Vector3(d.x, 1.0, d.z))
			for i in 10: await physics_frame
			var before := str(t.get("hp")) + "/" + str(t.get("_last_dmg")) + "/" + str(t.get("_dmg_total"))
			var h0: int = C.hits
			C.fire_held = true
			for i in 50: await physics_frame
			C.fire_held = false
			for i in 40: await physics_frame
			print("MELEE %s on %s hits +%d  state %s -> %s" % [id, t.get_class() if t.get_script() == null else t.get_script().get_global_name(), C.hits - h0, before, str(t.get("hp")) + "/" + str(t.get("_last_dmg")) + "/" + str(t.get("_dmg_total"))])
	# flash: looking at it, then back turned
	C.view_fp = true
	for back in [false, true]:
		FX._flash_t = 0.0
		pl.global_position = Vector3(0, 0.3, 15); pl.face(Vector3(0, 1.0, 25) if back else Vector3(0, 1.0, 5))
		for i in 10: await physics_frame
		var g := Grenade.spawn(sc, Vector3(0, 1.0, 9), Vector3.ZERO, null, "flash")
		for i in 110: await physics_frame
		print("FLASH back_turned=%s white %.2f" % [back, FX._flash.color.a])
	quit()
