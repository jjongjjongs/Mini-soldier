extends SceneTree
## mockup base: the real editor at phone size with a container selected; prints where its centre / axes / ring land on screen
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	var hub := WorkshopScreen.new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", "")
	for i in 20: await process_frame
	var me: MapEditor = null
	for c in hub.get_children(): if c is MapEditor: me = c
	for p in [["wall_brick", Vector3(-6, 0, -4)], ["crate", Vector3(5, 0, 3)], ["sandbags", Vector3(-4, 0, 5)], ["container", Vector3(1, 0, -1)]]:
		me._target = p[1]; me.add_obj(p[0])
	me._target = Vector3(1, 1, -1); me._dist = 16; me._yaw = 0.7; me._pitch = -0.55; me._place_cam()
	me._drawer_open = false; me._right_open = false; me._layout()
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/gz_base.png")
	var cam: Camera3D = me._cam
	var sc: Vector2 = Vector2(root.get_viewport().get_texture().get_size()) / Vector2(me._vp.size)
	var c := Vector3(1, 1.3, -1)
	var P := func(w: Vector3) -> Vector2: return cam.unproject_position(w) * sc
	print("C ", P.call(c)); print("X ", P.call(c + Vector3(4.2, 0, 0))); print("Z ", P.call(c + Vector3(0, 0, 3.2))); print("Y ", P.call(c + Vector3(0, 2.6, 0)))
	var ring := []
	for k in 36: var a := TAU * k / 36.0; ring.append(P.call(Vector3(1 + cos(a) * 4.0, 0.05, -1 + sin(a) * 4.0)))
	print("R ", ring)
	print("TOPL ", P.call(Vector3(1, 2.8, -1)))
	quit()
