extends SceneTree
## 시안: free angle + tilt in the real editor: a fallen pole, a car leaning on a container, a tilted container to climb,
## a plank-like broken wall, then the player on the leaning container in a match
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"w": 50, "h": 40, "size": 50, "shape": "rect", "floor": "asph", "theme": "city", "objs": []}; me._rebuild()
	var add := func(id: String, x: float, z: float, yaw: float, pitch: float, roll: float) -> void:
		me._target = Vector3(x, 0, z); me.add_obj(id)
		me._setv(4, yaw); me._setv(10, pitch); me._setv(11, roll)
		me._setv(2, snappedf(-MapKit.lowest(me._d["objs"][me._sel]), 0.01))
	add.call("utility_pole", -8, -2, 37, 90, 0)          # fallen pole across the road
	add.call("container", 4, -4, 12, 0, 0)
	add.call("car", 3.5, 0.2, 102, 0, 28)                # car on its side, leaning on the container
	add.call("container", -6, 8, -23, 0, 18)             # leaned 18° along its length, sunk so its low end meets the road: a ramp
	me._setv(2, -1.52)
	add.call("rubble", -6, 11.4, 0, 0, 0)
	add.call("tree_dead", 12, 6, 0, 0, -70)
	add.call("wall_conc", 10, -10, 53, 0, -12)
	add.call("sp_ffa", -15, 12, 0, 0, 0); add.call("sp_ffa", 15, -12, 0, 0, 0)
	me._sel = 2; me._update_sel()
	me._view("3d"); me._target = Vector3(0, 1, 2); me._yaw = 0.55; me._pitch = -0.45; me._dist = 32; me._place_cam()
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/tm_editor.png")
	print("CHECK ", me.check()["ok"])
	var id := me._save()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	# walk up the leaning container (from its low end to its high end)
	var b := Basis.from_euler(Vector3(0, deg_to_rad(-23), deg_to_rad(18)))
	var lowp: Vector3 = Vector3(-6, 0, 8) + b * Vector3(-4.2, 0, 0); var hip: Vector3 = Vector3(-6, 0, 8) + b * Vector3(2.6, 0, 0)
	pl.global_position = Vector3(lowp.x, 1, lowp.z); pl.velocity = Vector3.ZERO
	var maxy := 0.0
	for f in 260:
		pl.face(Vector3(hip.x, pl.global_position.y + 1.4, hip.z)); C.move = Vector2(0, -1)
		await physics_frame; maxy = maxf(maxy, pl.global_position.y)
		if f == 120: root.get_viewport().get_texture().get_image().save_png("/tmp/tm_game.png")
	C.move = Vector2.ZERO
	print("CLIMB leaning container: highest y %.2f" % maxy)
	MapEditor.test_bots = -1
	quit()
