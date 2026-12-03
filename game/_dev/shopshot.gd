extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	change_scene_to_file("res://Main.tscn")
	for i in 40: await process_frame
	var C = root.get_node("Controls")
	C.points = 130; C.atk_lv = 2; C.hp_lv = 1
	for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/shop.png")
	quit()
