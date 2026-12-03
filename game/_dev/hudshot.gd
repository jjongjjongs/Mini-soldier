extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	change_scene_to_file("res://HudEditor.tscn")
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/hud_ed.png")
	change_scene_to_file("res://Menu.tscn")
	for i in 20: await process_frame
	root.get_node("Settings").open()
	for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/settings.png")
	quit()
