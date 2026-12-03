extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	var sc = current_scene
	var nm: Label = null
	for l in sc.find_children("*", "Label", true, false):
		if (l as Label).text.ends_with("›") and (l as Label).position == Vector2(108, 26): nm = l
	print("NAME ", nm.text if nm else "none")
	sc._nick_dialog(nm, Label.new())
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ui_nick.png")
	for c in sc.get_children():
		if c is Control and c.get_child_count() > 0 and c.get_child(0) is ColorRect and c != sc: pass
	var le: LineEdit = sc.find_children("*", "LineEdit", true, false)[0]
	le.text = "꼬마대장"; le.text_submitted.emit(le.text)
	for i in 5: await process_frame
	print("NICK ", Profile.nick())
	root.get_node("Settings").open()
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ui_settings.png")
	Profile.set_nick("SOLDIER_01")
	quit()
