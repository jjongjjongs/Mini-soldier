extends SceneTree
## q2ray.gd -- x,y,z0,z1 ... : vertical ray from z0 to z1 at plan (x, y); prints the hit height
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "quarter"; C.team_size = 5
	change_scene_to_file("res://BombMode.tscn")
	for i in 200: await physics_frame
	var sp: PhysicsDirectSpaceState3D = current_scene.get_world_3d().direct_space_state
	for a in OS.get_cmdline_user_args():
		var v := a.split(",")
		var x := float(v[0]) - 56.0; var z := float(v[1]) - 50.0
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, float(v[2]), z), Vector3(x, float(v[3]), z)); q.collision_mask = 1; q.hit_from_inside = true
		var h: Dictionary = sp.intersect_ray(q)
		print(a, " -> ", "none" if h.is_empty() else str(snappedf((h.position as Vector3).y, 0.01)))
	quit()
