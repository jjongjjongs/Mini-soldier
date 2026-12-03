extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/so_menu.png")
	var s = load("res://sortie.gd").new().setup("폭파미션", "5 vs 5 · 폭탄 설치/해체", "res://BombMode.tscn", "bomb")
	current_scene.add_child(s)
	for i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/so_bomb.png")
	quit()
