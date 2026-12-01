extends SceneTree
## imported models get trimesh colliders (create_trimesh_collision): a wall that is a single plane, or a very thin box,
## pushed into by a soldier-sized capsule (front and back, head-on and sliding at 30°) for 4 s: does it come out the other side?
func _initialize() -> void: _run()
func _body() -> CharacterBody3D:
	var b := CharacterBody3D.new(); var c := CollisionShape3D.new(); var cs := CapsuleShape3D.new()
	cs.radius = 0.34; cs.height = 1.83; c.shape = cs; c.position.y = 0.915; b.add_child(c); StepUp.setup(b)
	return b
func _run() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var fl := StaticBody3D.new(); var fc := CollisionShape3D.new(); var fb := BoxShape3D.new(); fb.size = Vector3(80, 0.2, 80); fc.shape = fb; fl.add_child(fc); fl.position.y = -0.1; w.add_child(fl)
	var kinds := {"plane (one face)": null, "box 2 cm": 0.02, "box 10 cm": 0.10, "box 20 cm": 0.20}
	for k in kinds:
		var mi := MeshInstance3D.new()
		if kinds[k] == null:
			var pm := QuadMesh.new(); pm.size = Vector2(60, 3); mi.mesh = pm; mi.position = Vector3(0, 1.5, 0)   # faces +z
		else:
			var bm := BoxMesh.new(); bm.size = Vector3(60, 3, kinds[k]); mi.mesh = bm; mi.position = Vector3(0, 1.5, 0)
		w.add_child(mi); mi.create_trimesh_collision()
		for sidev in [[1.0, "front"], [-1.0, "back"]]:
			for ang in [0.0, 30.0, 70.0]:
				var b := _body(); w.add_child(b); b.global_position = Vector3(0, 0.05, 1.5 * sidev[0])
				var dir := Vector3(0, 0, -sidev[0]).rotated(Vector3.UP, deg_to_rad(ang))
				for f in 240:
					b.velocity = Vector3(dir.x * 5.0, b.velocity.y - 20.0 / 60.0, dir.z * 5.0)
					StepUp.step(b, 1.0 / 60.0); b.move_and_slide()
					await physics_frame
				var through := signf(b.global_position.z) != signf(sidev[0])
				print("%-18s %-5s %2d°: %s (z %.2f)" % [k, sidev[1], int(ang), "THROUGH" if through else "held", b.global_position.z])
				b.queue_free()
		mi.queue_free()
		await physics_frame
	quit()
