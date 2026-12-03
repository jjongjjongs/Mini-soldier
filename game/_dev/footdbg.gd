extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	var s := Soldier.new(); root.add_child(s); s.setup(Color.RED)
	s.set_process(false)
	s._ap.play("Sprint")
	var sk: Skeleton3D = s._tgt
	for t in [0.15, 0.45]:
		s._ap.seek(t, true); s._retarget()
		for n in ["Foot.L", "Foot.R"]:
			var f := sk.find_bone(n); var e := sk.find_bone(n + "_end")
			var g := sk.get_bone_global_pose(f)
			var up := (sk.global_transform.basis.inverse() * Vector3.UP).normalized()
			var toe := (sk.get_bone_global_pose(e).origin - g.origin).normalized()
			print(t, " ", n, " parent ", sk.get_bone_name(sk.get_bone_parent(e)), " toe ", toe.snapped(Vector3.ONE * 0.01), " up ", up.snapped(Vector3.ONE*0.01), " bone axes x ", g.basis.x.normalized().snapped(Vector3.ONE*0.01), " y ", g.basis.y.normalized().snapped(Vector3.ONE*0.01), " z ", g.basis.z.normalized().snapped(Vector3.ONE*0.01), " feet ", s._feet)
	quit()
