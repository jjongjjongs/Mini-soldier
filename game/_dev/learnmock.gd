extends SceneTree
## mockup data for "bots learn the map": a real 6 v 6 bot match on MAP; every death is logged (where the victim fell,
## where the shot came from); then a top-down shot of the map with the camera numbers so the logs can be drawn on it.
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var C = root.get_node("Controls")
	C.sel_map = OS.get_environment("MAP"); C.reset(); C.view_fp = false; C.team_size = 6
	MapEditor.test_bots = 11
	change_scene_to_file("res://TeamDeathmatch.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	var sc = current_scene
	for i in 30: await physics_frame
	sc.player.global_position = Vector3(0, 80, 0); sc.player.set_physics_process(false); sc.player.remove_from_group("combatant")
	var f := FileAccess.open("/tmp/lm_%s.txt" % C.sel_map, FileAccess.WRITE)
	for b in sc.find_children("*", "BotPlayer", true, false):
		var bb: BotPlayer = b
		bb.died.connect(func(att) -> void:
			var ap: Vector3 = (att as Node3D).global_position if att is Node3D and is_instance_valid(att) else Vector3.INF
			f.store_line("%f %f %f %f %d" % [bb.global_position.x, bb.global_position.z, ap.x if ap != Vector3.INF else 9999.0, ap.z if ap != Vector3.INF else 9999.0, bb.team]))
	for i in int(OS.get_environment("FRAMES")) if OS.has_environment("FRAMES") else 10800:
		await physics_frame
		if sc.has_method("_end") and "over" in sc and sc.over: break
	f.close()
	for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = false
	var cam := Camera3D.new(); sc.add_child(cam); cam.current = true
	var b: Rect2 = sc._bounds if "_bounds" in sc else Rect2(-35, -35, 70, 70)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = maxf(b.size.x, b.size.y) * 0.6
	cam.global_position = Vector3(b.get_center().x, 60, b.get_center().y); cam.rotation_degrees = Vector3(-90, 0, 0)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/lm_%s_top.png" % C.sel_map)
	print("CAM %f %f %f" % [b.get_center().x, b.get_center().y, cam.size])
	quit()
