extends SceneTree
## 걸어보기 on maps with no deathmatch spawns: (1) only 좀비 출현 + 생존자 시작, (2) nothing placed at all; and
## 바로 플레이 on (1) starts 좀비 서바이벌. Pressed with the editor's own buttons.
var me: Control
func _initialize() -> void: _run()
func open_editor() -> void:
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var hub: Node = load("res://workshop_screen.gd").new(); current_scene.add_child(hub)
	for i in 5: await process_frame
	hub._open_editor("map", "")
	for i in 20: await process_frame
	for c in hub.get_children(): if c.has_method("_gz_geo"): me = c
func btn(text: String) -> Button:
	for b in me.find_children("*", "Button", true, false): if (b as Button).text.begins_with(text): return b
	return null
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	for case in ["zombie", "empty", "zombie_play"]:
		await open_editor()
		if case != "empty":
			me._target = Vector3(5.4, 0, -18.8); me.add_obj("sp_zombie")
			me._target = Vector3(0, 0, 6); me.add_obj("sp_survivor")
			me._target = Vector3(3, 0, 8); me.add_obj("sp_survivor")
		var b := btn("걸어보기" if case != "zombie_play" else "▶ 바로 플레이")
		b.pressed.emit()
		for i in 150: await process_frame
		var sc: Node = current_scene
		var pl: Node3D = sc.get("player")
		print("CASE %s: scene %s, player at %s" % [case, sc.name if sc else "?", pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)) if pl else "-"])
		root.get_viewport().get_texture().get_image().save_png("/tmp/zc/walk_%s.png" % case)
	quit()
