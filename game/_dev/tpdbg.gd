extends SceneTree
func _initialize() -> void:
	_run()
func _tris(n: Node) -> String:
	var out := ""
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var t := 0
		for si in m.mesh.get_surface_count():
			var a = m.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX]
			if a: t += (a as PackedInt32Array).size() / 3
		out += "%s:%d:%s " % [m.name, t, m.is_visible_in_tree()]
	return out
func _run() -> void:
	await process_frame; await process_frame
	Profile.equip("body_rookie_b")
	var C = root.get_node("Controls")
	C.reset(); C.view_fp = false
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	print("PLAYER ", _tris(pl._soldier))
	var vm = current_scene.find_children("*", "ViewModel", true, false)
	if vm.size(): print("VMBODY ", _tris(vm[0]._body))
	quit()
