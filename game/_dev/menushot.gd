extends SceneTree
## menu backdrop without the right-hand mode list (for lobby mockups)
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 60: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/menu_now.png")
	for c in current_scene.get_children():
		if c is Control and c.anchor_left == 1.0 and c.offset_left == -600: c.visible = false
	for i in 5: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/menu_bare.png")
	quit()
