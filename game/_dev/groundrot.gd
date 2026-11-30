extends SceneTree
## 모양 회전: each shape at 0 / 90 / 180 / 270 in the real editor (top view), then a match on one turned map
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 15: await process_frame
	me._d = {"w": 80, "h": 60, "size": 80, "shape": "L", "floor": "grass", "theme": "city", "objs": [["sp_ffa", 30, 0, -20, 0, 1.0, "", 0], ["sp_ffa", 30, 0, 20, 0, 1.0, "", 0], ["sp_ffa", -30, 0, -20, 0, 1.0, "", 0]]}
	me._rebuild(); me._view("top")
	var k := 0
	for sh in ["L", "U"]:
		me._ground_set("shape", sh)
		for r in 4:
			for b in me.find_children("*", "Button", true, false):
				if (b as Button).text.begins_with("↻") and k % 4 != 0: (b as Button).pressed.emit(); break
			for i in 8: await process_frame
			print("SHAPE ", sh, " rot ", me._d.get("rot", 0), " check ", me.check()["ok"])
			root.get_viewport().get_texture().get_image().save_png("/tmp/gr_%d.png" % k); k += 1
	quit()
