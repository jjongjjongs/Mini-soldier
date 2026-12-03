extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 30: await process_frame
	var C = root.get_node("Controls")
	var p = null
	for n in root.get_tree().get_nodes_in_group("combatant"):
		if n.has_method("_set_crouch"): p = n
	p.aim_pitch = 10.0
	C.request_crouch()
	for i in 10: await process_frame
	C.nade_aiming = true
	for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nade_aim.png")
	C.request_throw()
	for i in 25: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nade_fly.png")
	for i in 150: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/nade_boom.png")
	print("grenades left:", C.grenades, " crouched:", p.crouched)
	quit()
