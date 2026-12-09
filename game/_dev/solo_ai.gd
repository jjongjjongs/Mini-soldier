extends SceneTree
## 싱글 서바이벌 + AI 대원 through the real path: Menu -> 싱글 -> 웨이브 서바이벌 -> AI 3명 / 베테랑 -> 1·3인칭 -> 출격
## args: tp|fp  out-prefix
var view := "tp"
var out := "/tmp/soloai"
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: view = a[0]
	if a.size() > 1: out = a[1]
	_run()
func _btn(n: Node, txt: String) -> BaseButton:
	for c in n.find_children("*", "BaseButton", true, false):
		if c is Button and (c as Button).text.begins_with(txt): return c
		for l in c.find_children("*", "Label", true, false):
			if (l as Label).text == txt: return c
	return null
func _so(single: Node) -> Node:
	return single.get_children().filter(func(c): return c is SortieScreen and not c.is_queued_for_deletion())[0]
func _shot(n: String) -> void:
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, n])
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls"); var Net = root.get_node("Net")
	C.ai_mates = 0
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	var menu := current_scene
	_btn(menu, "싱글 플레이 ›").pressed.emit()
	await process_frame
	var single: Node = menu.get_children().filter(func(c): return c is SingleScreen)[0]
	_btn(single, "웨이브 서바이벌").pressed.emit()
	for i in 5: await process_frame
	await _shot("sortie0")
	_btn(_so(single), "3명").pressed.emit()
	for i in 3: await process_frame
	var vb: Array = _so(single).find_children("*", "Button", true, false).filter(func(b): return b.find_children("*", "Label", true, false).any(func(l): return l.text == "베테랑"))
	vb[-1].pressed.emit()        # the AI 난이도 row (the first 베테랑 is 좀비 강도)
	for i in 3: await process_frame
	_btn(_so(single), "1인칭" if view == "fp" else "3인칭").pressed.emit()
	for i in 3: await process_frame
	await _shot("sortie3")
	print("UI ai_mates=", C.ai_mates, " ai_diff=", C.ai_diff, " view_fp=", C.view_fp)
	_btn(_so(single), "출격 ›").pressed.emit()
	for i in 120: await process_frame
	var bots := get_nodes_in_group("coop_ai")
	print("MATCH scene=", current_scene.scene_file_path, " solo=", Net.solo, " host=", Net.is_host(), " count=", Net.count(), " coop_ai=", bots.size(), " diffs=", bots.map(func(b): return b.diff))
	for i in 240: await process_frame
	await _shot("match")
	# pause really pauses in solo
	root.get_node("Pause")._open()
	await process_frame
	print("PAUSE paused=", paused)
	await _shot("pause")
	root.get_node("Pause")._resume()
	await process_frame
	# downed -> an AI mate comes to revive
	Net.game.player_fell()
	print("DOWNED downed=", Net.game.downed)
	var t := 0; var t0 := Time.get_ticks_msec()
	while Net.game.downed and t < 1500:
		await process_frame; t += 1
	print("REVIVE downed=", Net.game.downed, " after frames=", t, " ms=", Time.get_ticks_msec() - t0, " alive=", current_scene.player.alive)
	await _shot("revived")
	# 다시 시작 (result) -> same settings again
	Net.solo_restart()
	for i in 120: await process_frame
	print("RESTART solo=", Net.solo, " coop_ai=", get_nodes_in_group("coop_ai").size())
	root.get_node("Pause")._to_menu()
	for i in 40: await process_frame
	print("MENU scene=", current_scene.scene_file_path, " net active=", Net.active(), " coop screen=", current_scene.get_children().filter(func(c): return c is CoopScreen).size())
	quit()
