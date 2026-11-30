extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	current_scene.add_child(CoopScreen.new())
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/coop_home.png")
	quit()
