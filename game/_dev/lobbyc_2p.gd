extends SceneTree
## two instances: -- host  (makes a team room, waits) / -- guest (joins 127.0.0.1, shows its room, readies)
func _initialize() -> void:
	_run()
func _run() -> void:
	var role: String = OS.get_cmdline_user_args()[0]
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var Net = root.get_node("Net")
	var cs = load("res://coop_screen.gd").new(); current_scene.add_child(cs)
	for i in 5: await process_frame
	if role == "host":
		cs._new_mode = "tdm"; Net.host_room(); Net.set_opt("mode", "tdm"); cs._show_room()
		for i in 600:
			await process_frame
			if Net.lobby.size() > 1 and i % 60 == 0: print("HOST sees ", Net.lobby.size(), " ready=", Net.all_ready())
		root.get_viewport().get_texture().get_image().save_png("/tmp/lc2_host.png")
	else:
		for i in 60: await process_frame
		Net.join("127.0.0.1")
		for i in 120: await process_frame
		print("GUEST page=", cs._page, " mode=", Net.settings.get("mode"))
		root.get_viewport().get_texture().get_image().save_png("/tmp/lc2_guest.png")
		cs._ready_me = true; Net.set_ready(true)
		for i in 60: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/lc2_guest_ready.png")
	Net.leave()
	quit()
