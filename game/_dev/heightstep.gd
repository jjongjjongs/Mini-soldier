extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me.add_obj("crate")
	for i in 3: await process_frame
	for t in ["+.05", "+.05", "+.05", "+.5", "-.05", "+.1", "+.1"]:
		for b in me.find_children("*", "Button", true, false):
			if (b as Button).text == t and (b as Button).is_visible_in_tree():
				(b as Button).pressed.emit(); break
		for i in 2: await process_frame
	print("OBJ ", me._d["objs"][0].slice(1, 4))
	for i in 5: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/hs.png")
	quit()
