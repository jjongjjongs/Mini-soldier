extends SceneTree
## 점프맵 mode on a 제작 · 맵 course, the real way: editor (start on a 3 m pillar, bounce pad, moving pad, crumbling pad,
## checkpoint, goal, all 3 m up) -> 점검 lines -> save -> 출격 준비 (미니게임) lists it -> JumpMap.tscn with it:
## timer starts off the start pad, the bounce pad throws, the moving pad carries, the crumbling pad drops you, the
## ground counts as a fall (back to the checkpoint), the goal finishes with a best time.
func _initialize() -> void: _run()
func shot(n: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/jm2_%s.png" % n)
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd"]: (load(sp) as GDScript).reload()
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"w": 40, "h": 50, "size": 50, "shape": "rect", "floor": "grass", "theme": "city", "objs": []}
	me._rebuild()
	var put := func(id: String, p: Vector3) -> void:
		me._target = Vector3(p.x, 0, p.z); me.add_obj(id); me._setv(2, p.y, true)
	put.call("jp_pil_30", Vector3(0, 0, 10)); put.call("jp_start", Vector3(0, 3.1, 10))
	put.call("jp_bounce", Vector3(0, 3.0, 4)); put.call("jp_sq_30", Vector3(0, 7.0, 0))
	put.call("jp_move", Vector3(-6, 3.0, 4))
	put.call("jp_crumble", Vector3(6, 3.0, 4))
	put.call("jp_check", Vector3(0, 3.0, -4)); put.call("jp_goal", Vector3(0, 3.0, -10))
	me._sel = -1; me._update_sel()
	for m in me._mode_lines(): print("MODE %s %s (%s)" % [m[0], "OK" if m[1] else "no", m[2]])
	me._view("3d"); me._target = Vector3(0, 3, 0); me._dist = 30; me._yaw = 0.7; me._pitch = -0.6; me._place_cam()
	await shot("editor")
	var id := me._save(); me.queue_free()
	var listed := SortieScreen.maps_for("minigame").filter(func(m): return m["id"] == id)
	print("SORTIE 미니게임 lists it: ", not listed.is_empty(), " tag ", listed.map(func(m): return m["tag"]))
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset()
	change_scene_to_file("res://JumpMap.tscn")
	while current_scene == null or current_scene.name == "Menu": await process_frame
	for i in 120: await physics_frame
	var sc = current_scene; var pl = sc.player
	print("MODE custom %s | start %s | checkpoints %d | goal %s | ground counts as a fall %s" % [sc._custom == id, (sc._cps[0][0] as Vector3).snapped(Vector3.ONE * 0.1), sc._cps.size() - 1, sc._goal.snapped(Vector3.ONE * 0.1), sc._ground_fall])
	print("ON START: player at %s, timer %.1f" % [pl.global_position.snapped(Vector3.ONE * 0.1), sc._t])
	await shot("start")
	# 1. bounce: drop onto the pad
	pl.global_position = Vector3(0, 4.5, 4); pl.velocity = Vector3.ZERO
	var top := 0.0
	for f in 120:
		await physics_frame; top = maxf(top, pl.global_position.y)
	print("BOUNCE: dropped from 4.5 -> rose to %.2f (pad top 3.36)" % top)
	# 2. moving pad: stand on it, does it carry you?
	var mv: JumpPiece = JumpPiece.all.filter(func(p): return p.id == "jp_move")[0]
	pl.global_position = mv._body.global_position + Vector3(0, 0.9, 0); pl.velocity = Vector3.ZERO
	var x0: float = pl.global_position.x; var xs := []
	for f in 150:
		await physics_frame
		if f % 30 == 0: xs.append(snappedf(pl.global_position.x - x0, 0.1))
	print("MOVING PAD: player x offset over 2.5 s %s, still on it %s" % [xs, pl.global_position.y > 2.8])
	# 3. crumbling pad
	var cr: JumpPiece = JumpPiece.all.filter(func(p): return p.id == "jp_crumble")[0]
	pl.global_position = cr.global_position + Vector3(0, 1.0, 0); pl.velocity = Vector3.ZERO
	var fell_at := -1.0
	for f in 180:
		await physics_frame
		if fell_at < 0 and pl.global_position.y < cr.global_position.y - 0.5: fell_at = f / 60.0
	print("CRUMBLE: fell through after %.2f s, pad state %d, falls counted %d" % [fell_at, cr._state, sc._falls])
	for f in 300: await physics_frame
	print("CRUMBLE: back after %.1f s: state %d visible %s" % [GONE_S, cr._state, cr._body.visible])
	# 4. checkpoint, then the ground -> back to the checkpoint
	pl.global_position = Vector3(0, 4.0, -4); pl.velocity = Vector3.ZERO
	for f in 40: await physics_frame
	print("CHECKPOINT: reached %s (cp %d)" % [sc._reached, sc._cp])
	pl.global_position = Vector3(8, 1.0, -4); pl.velocity = Vector3.ZERO
	for f in 60: await physics_frame
	print("GROUND: falls %d, put back at %s" % [sc._falls, pl.global_position.snapped(Vector3.ONE * 0.1)])
	# 5. goal
	pl.global_position = Vector3(0, 4.0, -10); pl.velocity = Vector3.ZERO
	for f in 40: await physics_frame
	print("GOAL: done %s time %.1f best saved %.1f" % [sc._done, sc._t, float(Profile._d.get("best_jump_" + id, 0.0))])
	await shot("finish")
	Workshop.remove(id)
	quit()
const GONE_S := 5.0
