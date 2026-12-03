extends SceneTree
func _initialize() -> void:
	_run()
func _cnt(n: Node, acc: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		acc[0] += 1; acc[1] += (n as MeshInstance3D).mesh.get_surface_count()
		var m: Mesh = (n as MeshInstance3D).mesh
		for i in m.get_surface_count(): acc[2] += m.surface_get_array_len(i)
	for c in n.get_children(): _cnt(c, acc)
func _run() -> void:
	await process_frame; await process_frame
	root.get_node("Controls").sel_map = "downtown"
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 10: await process_frame
	var nav: Node = null
	for c in current_scene.get_children():
		if c is NavigationRegion3D: nav = c
	var by := {}
	for c in nav.get_children():
		var key: String = c.scene_file_path.get_file() if c.scene_file_path != "" else c.get_class()
		var acc := [0, 0, 0]
		_cnt(c, acc)
		if not by.has(key): by[key] = [0, 0, 0, 0]
		by[key][0] += 1; by[key][1] += acc[0]; by[key][2] += acc[1]; by[key][3] += acc[2]
	var keys := by.keys()
	keys.sort_custom(func(a, b): return by[a][2] > by[b][2])
	for k in keys.slice(0, 18):
		print(k, " n=", by[k][0], " meshes=", by[k][1], " surfaces=", by[k][2], " verts=", by[k][3])
	quit()
