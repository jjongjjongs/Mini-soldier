extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var ss := SortieScreen.new(); ss.kind = "dm"; current_scene.add_child(ss)
	for i in 10: await process_frame
	for sc in ss.find_children("*", "ScrollContainer", true, false):
		(sc as ScrollContainer).scroll_vertical = 100000; (sc as ScrollContainer).scroll_horizontal = 100000
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/gt_card.png")
	quit()
