extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var ed := EffectEditor.new(); current_scene.add_child(ed)
	ed._d.merge({"type": "wfx", "shape": OS.get_cmdline_user_args()[0], "c1": "#ff6a1a", "c2": "#ffe14d", "n": 1.5}, true); ed._build(); ed._dirty = 0.01
	for i in 100: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/fxed.png")
	quit()
