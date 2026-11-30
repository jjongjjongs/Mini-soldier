extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	var ws := WorkshopScreen.new(); current_scene.add_child(ws)
	for i in 5: await process_frame
	ws._sel = Workshop.items("map")[0]["id"]; ws._refresh()
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mc_hub.png")
	ws.queue_free()
	var s := SortieScreen.new(); s.kind = "dm"; current_scene.add_child(s)
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mc_sortie.png")
	s.queue_free()
	var me := MapEditor.new(); me.ws_id = Workshop.items("map")[0]["id"]; current_scene.add_child(me)
	for i in 30: await process_frame
	me._cat = "차량"; me._catalog(); me._view("top")
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mc_editor.png")
	quit()
