extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.reset(); C.view_fp = true; C.loadout[0] = "sniper"
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	pl.global_position = Vector3(-3, 0.5, 1.5); pl.face(Vector3(-3, 1.4, -20))
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/gun_fp.png")
	for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = false
	var vm = sc.find_children("*", "ViewModel", true, false)
	var v = vm[0]
	var camn: Camera3D = v.get_parent()
	for h in [v._hand_r, v._hand_l]:
		var meshes = h.find_children("*", "MeshInstance3D", true, false)
		print("HAND vis ", h.visible, " pos_cam ", h.position, " meshes ", meshes.size(), " aabb ", (meshes[0] as MeshInstance3D).get_aabb() if meshes.size() > 0 else "-", " onscreen ", camn.unproject_position(h.global_position))
	print("VM ", vm.size(), " soldier visible ", pl._soldier.visible if pl._soldier else "none")
	for i in 5: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/fp_sniper.png")
	C.view_fp = false; C.save_settings()
	quit()
