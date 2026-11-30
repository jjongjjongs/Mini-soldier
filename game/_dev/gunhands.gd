extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var ed := GunEditor.new(); current_scene.add_child(ed)
	for i in 5: await process_frame
	ed._hands = true; ed._rebuild()
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/gunhands.png")
	quit()
