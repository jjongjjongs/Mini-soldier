extends SceneTree
## 제작 · 맵: the 점프맵 drawer lists the six new pieces with pictures; place them by tapping, change their settings,
## set the goal's reward tier (capped by the course's difficulty), save, then play the course and finish it
var me: Control
func _initialize() -> void: _run()
func shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ct2/%s.png" % n)
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	var hub: Node = load("res://workshop_screen.gd").new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", "")
	for i in 20: await process_frame
	for c in hub.get_children(): if c.has_method("_gz_geo"): me = c
	var ci: int = me._cat_ids.find("점프맵"); me._cat_box.picked.emit(ci)
	for i in 6: await process_frame
	var new_ids := ["jp_gear", "jp_kill", "jp_spin", "jp_blink", "jp_conv", "jp_pend"]
	print("DRAWER 점프맵 has new: ", new_ids.map(func(i): return me._card_ids.has(i)))
	me._drawer_open = true; me._layout()
	me._cards._x = 0.0
	var first: int = me._card_ids.find("jp_gear")
	if me._cards.has_method("show_item"): me._cards.show_item(first + 4)
	await shot("e1drawer")
	# a course: start, gear, kill pads, spin, blink x2, conveyor + pendulum, two checkpoints, goal, 30 m up and along
	var tap := func(w: Vector3) -> void:
		var sp: Vector2 = me._cam.unproject_position(w) * me.size / Vector2(me._vp.size); me._press(sp, true); me._press(sp, false)
	var lay := [["jp_start", Vector3(0, 0, 20)], ["jp_gear", Vector3(0, 0, 16)], ["jp_kill", Vector3(0, 0, 12)], ["jp_check", Vector3(0, 0, 8)],
		["jp_spin", Vector3(0, 0, 3)], ["jp_blink", Vector3(0, 0, -2)], ["jp_blink", Vector3(0, 0, -5)], ["jp_conv", Vector3(0, 0, -10)], ["jp_pend", Vector3(0, 0, -10)],
		["jp_check", Vector3(0, 0, -15)], ["jp_spin", Vector3(0, 0, -20)], ["jp_kill", Vector3(2, 0, -24)], ["jp_kill", Vector3(-2, 0, -24)], ["jp_gear", Vector3(0, 0, -28)], ["jp_goal", Vector3(0, 0, -33)]]
	me._target = Vector3(0, 0, -6); me._dist = 46; me._yaw = 0.6; me._pitch = -0.9; me._place_cam()
	for i in 4: await process_frame
	for it in lay:
		me._card_pick(me._card_ids.find(it[0])); tap.call(it[1]); me._card_pick(me._card_ids.find(it[0]))
		if me._arm != "": me._arm = ""
	var ids: Array = (me._d["objs"] as Array).map(func(o): return String(o[0]))
	print("PLACED ", ids.size(), " ", ids)
	# settings of a spin bar
	var si: int = ids.find("jp_spin")
	me._sel = si; me._update_sel(); me._right_open = true; me._layout(); me._panel_right()
	for i in 4: await process_frame
	var o: Array = me._d["objs"][si]
	print("SPIN o[8..12] ", o.slice(8, 13))
	me._setv(9, 2.0, true); me._setv(12, 6.0, true); me._setv(8, 1, true)
	print("SPIN after settings ", me._d["objs"][si].slice(8, 13))
	await shot("e2spin")
	# the goal: reward tiers
	var gi: int = ids.find("jp_goal"); me._sel = gi; me._update_sel(); me._panel_right()
	for i in 4: await process_frame
	var dif: Dictionary = JumpPiece.difficulty(me._d["objs"])
	print("DIFFICULTY ", dif)
	var btns: Array = me._right.find_children("*", "Button", true, false).filter(func(b): return "×" in (b as Button).text)
	print("TIER buttons ", btns.map(func(b): return [(b as Button).text.replace("\n", " "), not (b as Button).disabled]))
	me._setv(8, 3, true)
	print("GOAL tier asked 3 -> stored ", me._d["objs"][gi][8])
	await shot("e3goal")
	me._save()
	var wid: String = me.ws_id
	print("SAVED ", wid, " modes ", MapCustom.modes(MapCustom.def_of(wid)))
	# play it: finish after 40 s
	var C = root.get_node("Controls"); C.reset(); C.sel_map = wid
	change_scene_to_file("res://JumpMap.tscn")
	for i in 120: await process_frame
	var jm: Node = current_scene
	print("PLAY pieces ", JumpPiece.all.size(), " cps ", jm._cps.size(), " len %.1f" % jm._course_len)
	await shot("e4play")
	jm._t = 40.0
	jm.player.global_position = jm._goal + Vector3(0, 0.6, 0); jm.player.velocity = Vector3.ZERO
	for i in 20: await physics_frame
	print("FINISH reward ", load("res://missions.gd").last_reward, " done ", jm._done)
	await shot("e5finish")
	quit()
