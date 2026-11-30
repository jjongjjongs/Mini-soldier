extends SceneTree
## the multiplayer room on both phones: host picks 팀 데스매치, adds AI, a client joins; + the bot difficulty picker
var role := "host"
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/room_%s_%s.png" % [role, n])
func _run() -> void:
	role = OS.get_cmdline_user_args()[0]
	await process_frame
	var Net = root.get_node("Net")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var cs := CoopScreen.new(); current_scene.add_child(cs)
	for i in 10: await process_frame
	if role == "host":
		Net.host_room()
		Net.set_opt("mode", "tdm"); Net.add_bot(0); Net.add_bot(1); Net.add_bot(1)
		var t := 0
		while Net.lobby.size() < 2 and t < 900: await process_frame; t += 1
		for i in 60: await process_frame
		await _shot("tdm")
		cs._diff_popup(); await _shot("diff")
		for i in 120: await process_frame
	else:
		for i in 60: await process_frame
		Net.join("127.0.0.1")
		for i in 120: await process_frame
		await _shot("tdm")
	quit()
