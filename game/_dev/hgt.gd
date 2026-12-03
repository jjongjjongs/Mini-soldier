extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	for b in ["mini", "mini_v3", "mini_swat", "mini_zombie"]:
		var s := Soldier.new(); s.body = b; root.add_child(s); s.setup(Color.RED)
		for f in 3: await process_frame
		var top := -9.0
		for mi in s.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if not m.is_visible_in_tree() or m.mesh == null: continue
			var bx: AABB = m.global_transform * m.get_aabb()
			top = maxf(top, bx.end.y)
		var sk: Skeleton3D = s._tgt
		var hy := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))).origin.y
		print(b, " top=", top, " headbone=", hy)
		s.queue_free()
	quit()
