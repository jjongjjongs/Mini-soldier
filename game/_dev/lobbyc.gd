extends SceneTree
## 로비 C안, the real path: Menu -> 싱글 card -> each mode (tabs) / Menu -> 멀티 card -> make a room (co-op, team) 
## usage: godot --resolution WxH -s _dev/lobbyc.gd -- <out prefix>
func _initialize() -> void:
	_run()
func _shot(n: String) -> void:
	var pre: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/lc"
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, n]); print("SHOT ", n)
func _press(b: BaseButton) -> void:
	b.pressed.emit()
func _find_btn(n: Node, txt: String) -> BaseButton:
	for c in n.find_children("*", "BaseButton", true, false):
		if c is Button and (c as Button).text.begins_with(txt): return c
		for l in c.find_children("*", "Label", true, false):
			if (l as Label).text == txt: return c
	return null
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 50: await process_frame
	_shot("menu")
	var menu := current_scene
	_press(_find_btn(menu, "싱글 플레이 ›"))
	for i in 10: await process_frame
	_shot("single")
	var single: Node = menu.get_children().filter(func(c): return c is SingleScreen)[0]
	_press(_find_btn(single, "웨이브 서바이벌"))
	for i in 15: await process_frame
	_shot("s_survival")
	for k in ["데스매치", "팀 데스매치", "폭파미션", "훈련", "미니게임"]:
		var so: Node = single.get_children().filter(func(c): return c is SortieScreen and not c.is_queued_for_deletion())[0]
		_press(_find_btn(so, k))
		for i in 15: await process_frame
		_shot("s_" + k)
	# back to single, back to the lobby
	for c in single.get_children(): if c is SortieScreen: c.queue_free()
	single.queue_free()
	for i in 5: await process_frame
	_press(_find_btn(menu, "방 만들기 · 참가 ›"))
	for i in 10: await process_frame
	var Net = root.get_node("Net")
	Net.rooms["10.0.0.9"] = {"name": "민수 의 방", "map": "downtown", "diff": "reg", "waves": 10, "mode": "tdm", "count": 3, "playing": false, "t": Time.get_ticks_msec() + 60000}
	Net.rooms["10.0.0.8"] = {"name": "지훈 의 방", "map": "school", "diff": "reg", "waves": 10, "mode": "coop", "count": 2, "playing": false, "t": Time.get_ticks_msec() + 60000}
	Net.rooms_changed.emit()
	for i in 5: await process_frame
	_shot("multi")
	var cs: Node = menu.get_children().filter(func(c): return c is CoopScreen)[0]
	_press(_find_btn(cs, "＋ 협동 서바이벌 방 만들기"))
	for i in 20: await process_frame
	Net.add_bot(0)
	for i in 10: await process_frame
	_shot("room_coop")
	Net.set_opt("mode", "tdm")
	for i in 10: await process_frame
	Net.add_bot(1)
	for i in 10: await process_frame
	_shot("room_tdm")
	Net.set_opt("mode", "dm")
	for i in 10: await process_frame
	_shot("room_dm")
	Net.leave()
	quit()
