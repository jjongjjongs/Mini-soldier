extends SceneTree
## 제작 screens at a wide phone's width (S26 Ultra ~ 1560 x 720 after stretch)
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	var ws := WorkshopScreen.new(); current_scene.add_child(ws)
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/wide_hub.png")
	var n := 0
	for ed in [SkinEditor.new(), EffectEditor.new(), GunEditor.new(), MapEditor.new()]:
		ws.add_child(ed)
		for i in 40: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/wide_%d.png" % n); n += 1
		ed.queue_free()
		for i in 3: await process_frame
	quit()
