extends SceneTree
# 1인칭 grip review: every weapon in the open and right against a wall
const IDS := ["ak", "m4", "mp5", "shotgun", "sniper", "rpk", "pistol", "revolver", "knife"]
func _initialize() -> void:
	_run()
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.view_fp = true; C.sel_map = "range"; C.reset(); C.shop_open = true
	change_scene_to_file("res://Training.tscn")
	for i in 90: await process_frame
	var sc = current_scene; var pl = sc.player
	var b: Rect2 = sc._info["bounds"]
	var spots := {"open": [Vector3(b.position.x + 30, 1, b.position.y + 26), Vector3(b.position.x + 30, 1.5, b.position.y + 10)],
		"wall": [Vector3(b.position.x + 30, 1, b.position.y + 35.3), Vector3(b.position.x + 30, 1.5, b.position.y + 40)]}
	for where in spots:
		for id in IDS:
			C.loadout = [id, "pistol", "knife"]
			pl._equip(0, true)
			pl.global_position = spots[where][0]; pl.velocity = Vector3.ZERO
			pl.face(spots[where][1]); pl.aim_pitch = 0.0
			for i in 45: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/grip_%s_%s.png" % [where, id])
	print("grip done")
	quit()
