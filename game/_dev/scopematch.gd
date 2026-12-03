extends SceneTree
# where does the crosshair point before / after scoping? (3rd person)
func _initialize() -> void:
	_run()
func _hit(cam: Camera3D) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_transform.basis.z * 300.0)
	var h := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return h["position"] if h else Vector3.INF
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.view_fp = false; C.sel_map = "downtown"; C.reset(); C.loadout = ["sniper", "pistol", "knife"]; C.sniper_hold = true
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	for b in sc._bots: b.set_physics_process(false); b.global_position = Vector3(0, -40, 0)
	pl._equip(0, true)
	pl.global_position = Vector3(-17, 1, -0.5); pl.face(Vector3(20, 4, 3))
	pl.invuln_t = 999.0
	for i in 30: await process_frame
	var cam: Camera3D = get_root().get_viewport().get_camera_3d()
	var a := _hit(cam)
	C.scoped = true
	for i in 40: await process_frame
	var b2 := _hit(cam)
	C.scoped = false
	for i in 40: await process_frame
	var c := _hit(cam)
	print("before ", a, " scoped ", b2, " after ", c, "  dist=", snappedf(a.distance_to(cam.global_position), 0.1), " err_in=", snappedf(a.distance_to(b2), 0.01), " err_out=", snappedf(a.distance_to(c), 0.01))
	C.loadout = ["m4", "pistol", "knife"]; C.save_settings()
	quit()
