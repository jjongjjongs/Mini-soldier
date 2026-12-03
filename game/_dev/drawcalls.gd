extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	for m in ["downtown", "bazaar", "cell", "harbor", "dockside", "facility", "quarter"]:
		root.get_node("Controls").sel_map = m
		paused = false
		change_scene_to_file("res://TeamDeathmatch.tscn")
		for i in 60: await process_frame
		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var ob := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		var pr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print(m, " draw=", dc, " objects=", ob, " prims=", pr)
	quit()
