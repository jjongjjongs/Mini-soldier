extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	var k := 0
	for mp in ["bazaar", "cell", "quarter", "harbor", "downtown", "dockside"]:
		C.sel_map = mp; C.reset(); C.view_fp = false
		var sc_path := "res://BombMode.tscn" if mp in ["quarter", "dockside", "facility"] else "res://TeamDeathmatch.tscn"
		change_scene_to_file(sc_path)
		for i in 50: await process_frame
		var sc = current_scene
		for l in sc.find_children("*", "CanvasLayer", true, false): l.visible = false
		sc.set_process(false)
		var cam := Camera3D.new(); sc.add_child(cam); cam.fov = 60; cam.current = true
		var spots: Array = MapPlan.route_spots
		if spots.is_empty(): continue
		var c: Dictionary = spots[0]
		var p: Vector3 = c["p"]; var n: Vector3 = c["n"]; var t: Vector3 = c["t"]
		var steps: int = c["steps"]; var rise: float = c["rise"]
		var mid: Vector3 = p + t * (0.55 * steps) + Vector3(0, rise * 0.45, 0)
		cam.global_position = p - n * 7.0 + t * (steps * 0.55 - 4.0) + Vector3(0, 2.5, 0)
		cam.look_at(mid, Vector3.UP)
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/rs_%d.png" % k); k += 1
	quit()
