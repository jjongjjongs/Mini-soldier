extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	var runs = [["downtown", "res://TeamDeathmatch.tscn"], ["oldtown", "res://BombMode.tscn"], ["bazaar", "res://Main.tscn"]]
	var k := 0
	for r in runs:
		C.sel_map = r[0]; C.reset()
		change_scene_to_file(r[1])
		for i in 200: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/rd_%d.png" % k)
		for n in current_scene.find_children("*", "Control", true, false):
			if n is Radar:
				n._vp.get_texture().get_image().save_png("/tmp/rdmap_%d.png" % k)
				var vc = n._vp.get_camera_3d()
				print("player=", n.player.global_position, " yaw=", rad_to_deg(n.player.rotation.y), " center=", n._mat.get_shader_parameter("center"), " bounds=", n.bounds, " rect=", n._map_rect.size, " ", n._map_rect.position)
				print("vp cam=", vc, " xf=", vc.global_transform if vc else null, " size=", n._vp.size, " own=", n._vp.own_world_3d)
		k += 1
	quit()
