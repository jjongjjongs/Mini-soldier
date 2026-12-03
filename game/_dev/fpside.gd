extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.reset(); C.view_fp = true; C.loadout[0] = "m4"
	change_scene_to_file("res://Training.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = false
	pl.global_position = Vector3(-3, 0.5, 1.5); pl.face(Vector3(-3, 1.4, -20))
	for i in 30: await process_frame
	var v = sc.find_children("*", "ViewModel", true, false)[0]
	var main: Camera3D = v.get_parent()
	var c2 := Camera3D.new(); main.add_child(c2); c2.fov = 30
	var tgt: Vector3 = (v._hand_l.position + v._hand_r.position) * 0.5
	var k := 0
	for off in [Vector3(-0.5, 0.05, -0.1), Vector3(-0.25, 0.12, 0.35), Vector3(0.0, -0.45, -0.05)]:
		c2.position = tgt + off; c2.look_at(main.global_transform * tgt, main.global_transform.basis.y)
		c2.current = true
		for i in 4: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/fps_%d.png" % k); k += 1
	C.view_fp = false; C.save_settings()
	quit()
