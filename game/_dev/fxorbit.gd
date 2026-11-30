extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var ed := EffectEditor.new(); current_scene.add_child(ed)
	ed._d.merge({"type": "wfx", "shape": "fire", "at": "muzzle", "c1": "#ff3b3b", "c2": "#9ad8ff", "n": 2.0}, true); ed._build(); ed._dirty = 0.01
	for i in 60: await process_frame
	var n := 0
	for v in ["앞", "옆", "뒤", "위"]:
		for b in ed.find_children("*", "Button", true, false): if b.text == v: b.pressed.emit()
		for i in 12: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/orb_%d.png" % n); n += 1
	var e := InputEventMouseMotion.new(); e.relative = Vector2(120, 40); e.button_mask = MOUSE_BUTTON_MASK_LEFT
	ed._drag(e)
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/orb_4.png")
	quit()
