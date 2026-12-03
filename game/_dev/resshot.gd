extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.reset()
	change_scene_to_file("res://Main.tscn")
	for i in 40: await process_frame
	C.wave = 5; C.kills = 66; C.headshots = 45; C.run_time = 262.0
	C.end_run(true)
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/res.png")
	quit()
