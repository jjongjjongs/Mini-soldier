extends Node3D
func _all(n):
	var o=[n]
	for c in n.get_children(): o += _all(c)
	return o
func _aabb(n: Node) -> AABB:
	var out := AABB(); var first := true
	for c in _all(n):
		if c is MeshInstance3D:
			var a: AABB = c.global_transform * c.get_aabb()
			out = a if first else out.merge(a); first = false
	return out
func _ready() -> void:
	var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.fov = 35
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-45, 35, 0); add_child(l)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.16, 0.18, 0.21)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.8, 0.85)
	we.environment = e; add_child(we)
	var pre: String = OS.get_cmdline_user_args()[0]
	var d := DirAccess.open("res://_dev/kit")
	var names := []
	for f in d.get_files():
		if f.ends_with(".glb") and f.begins_with(pre): names.append(f)
	names.sort()
	var out := FileAccess.open("/tmp/kit_sizes.txt", FileAccess.WRITE)
	var i := 0
	for nm in names:
		var g: Node3D = (load("res://_dev/kit/" + nm) as PackedScene).instantiate()
		add_child(g)
		await get_tree().process_frame
		var a := _aabb(g)
		out.store_line("%s size=%s pos=%s" % [nm, a.size, a.position])
		var sz := maxf(a.size.x, maxf(a.size.y, a.size.z))
		var c := a.get_center()
		cam.position = c + Vector3(sz * 0.9, sz * 0.75, sz * 1.3)
		cam.look_at(c)
		await get_tree().process_frame; await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/kit/%03d.png" % i)
		g.queue_free(); i += 1
	out.close()
	get_tree().quit()
