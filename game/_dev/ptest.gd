extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	var C = root.get_node("Controls")
	C.loadout = ["mp5", "pistol", "knife"]; C.reset()
	change_scene_to_file("res://Main.tscn")
	for i in 30: await physics_frame
	C.fire_held = true
	for i in 60: await physics_frame
	C.fire_held = false
	print("mp5 after 1s hold: ", C.ammo, "/", C.ammo_max, " slots=", C.slot_ammo)
	C.request_swap(1)
	for i in 40: await physics_frame
	C.fire_held = true
	for i in 60: await physics_frame
	C.fire_held = false
	print("pistol after 1s hold (semi): ", C.ammo, " weapon=", C.weapon_id, " slots=", C.slot_ammo)
	C.request_swap(0)
	for i in 40: await physics_frame
	print("back to ", C.weapon_id, " ammo ", C.ammo)
	C.request_reload()
	for i in 120: await physics_frame
	print("after reload ", C.ammo)
	quit()
