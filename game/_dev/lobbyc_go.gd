extends SceneTree
## 로비 C안: 출격 from the new single screen (team deathmatch) and from a host room with "빈 자리 AI로 채우고 시작"
func _initialize() -> void:
	_run()
func _btn(n: Node, txt: String) -> BaseButton:
	for c in n.find_children("*", "BaseButton", true, false):
		if c is Button and (c as Button).text.begins_with(txt): return c
		for l in c.find_children("*", "Label", true, false):
			if (l as Label).text == txt: return c
	return null
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	var menu := current_scene
	_btn(menu, "싱글 플레이 ›").pressed.emit()
	await process_frame
	var single: Node = menu.get_children().filter(func(c): return c is SingleScreen)[0]
	_btn(single, "팀 데스매치").pressed.emit()
	for i in 5: await process_frame
	var so: Node = single.get_children().filter(func(c): return c is SortieScreen)[0]
	_btn(so, "3 vs 3").pressed.emit()
	for i in 3: await process_frame
	so = single.get_children().filter(func(c): return c is SortieScreen and not c.is_queued_for_deletion())[0]
	_btn(so, "출격 ›").pressed.emit()
	for i in 60: await process_frame
	print("SINGLE scene=", current_scene.scene_file_path, " team_size=", root.get_node("Controls").team_size, " bots=", get_nodes_in_group("bots").size())
	root.get_viewport().get_texture().get_image().save_png("/tmp/lcgo_single.png")
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	menu = current_scene
	_btn(menu, "방 만들기 · 참가 ›").pressed.emit()
	await process_frame
	var cs: Node = menu.get_children().filter(func(c): return c is CoopScreen)[0]
	_btn(cs, "팀 데스매치").pressed.emit()
	for i in 3: await process_frame
	_btn(cs, "＋ 팀 데스매치 방 만들기").pressed.emit()
	for i in 10: await process_frame
	var Net = root.get_node("Net")
	print("ROOM mode=", Net.settings["mode"], " fill=", Net.settings.get("fill", true), " tsize=", Net.settings.get("tsize", 4))
	_btn(cs, "출격 ›").pressed.emit()
	await process_frame
	print("ROOM bots after fill=", Net.settings["bots"].size(), " (want 7 = 4v4 minus me)")
	for i in 80: await process_frame
	print("ROOM scene=", current_scene.scene_file_path, " bots in match=", get_nodes_in_group("bots").size())
	root.get_viewport().get_texture().get_image().save_png("/tmp/lcgo_room.png")
	Net.leave()
	quit()
