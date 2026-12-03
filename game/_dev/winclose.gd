extends SceneTree
func _initialize() -> void:
	_run()
func _shot(n: String) -> void:
	for i in 5: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/wc_%s.png" % n)
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "downtown"; C.reset(); C.view_fp = false
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene
	for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = false
	sc.set_process(false)
	for m in sc.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh and (mi.name == "Windows" or mi.name == "Detail"):
			for si in mi.mesh.get_surface_count():
				var mt = mi.mesh.surface_get_material(si)
				print("MAT ", mi.name, " ", mt.resource_name if mt else "null", " override ", mi.get_surface_override_material(si) != null)
	var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 50; cam.current = true
	var sp := root.get_world_3d().direct_space_state
	var base: Vector3 = sc.player.global_position + Vector3(0, 1.0, 0)
	var k := 0
	for yaw in [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]:
		var dir := Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(base, base + dir * 40))
		if not h: continue
		var wall: Vector3 = h["position"]
		var nrm: Vector3 = h["normal"]
		var side := nrm.cross(Vector3.UP)
		for v in [[5.0, 2.0, 1.7], [6.0, -2.0, 5.0]]:
			cam.global_position = wall + nrm * v[0] + side * v[1] + Vector3(0, v[2] - wall.y, 0)
			cam.look_at(wall + Vector3(0, v[2] + 0.3 - wall.y, 0), Vector3.UP)
			await _shot("%d" % k); k += 1
	quit()
