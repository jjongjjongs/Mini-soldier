extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	root.get_node("Controls").sel_map = OS.get_cmdline_user_args()[0]
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 60: await process_frame
	print("draw calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " vmem MB=", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	quit()
