extends SceneTree
## 점프맵 2 「시계탑」 through the real menus: 미니게임 sortie -> 시계탑 -> JumpMap. Checks every jump on the way
## (gap / rise), then each gimmick with the real player: cog carries you, red strip -> checkpoint, bar / weight knock you,
## blink drops you, belt pushes you back; then finishing pays 60 + 150 (+100 no fall).
var C
func _initialize() -> void: _run()
func shot(n: String, w := 8) -> void:
	for i in w: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/ct2/%s.png" % n)
func _run() -> void:
	root.size = Vector2i(2000, 923)
	await process_frame
	C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 40: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	var P = load("res://profile.gd"); P._load(); P._d.erase("best_jump2"); P._d.erase("jump2_clean"); P.save()
	var so: Node = load("res://sortie.gd").new().setup("미니게임", "점프맵", "res://JumpMap.tscn", "minigame")
	current_scene.add_child(so)
	for i in 10: await process_frame
	C.sel_map = "jump2"; so._refresh()
	for i in 6: await process_frame
	print("SORTIE maps ", so._maps().map(func(m): return m["name"]), " summary '", so._summary.text, "'")
	await shot("0sortie")
	change_scene_to_file("res://JumpMap.tscn")
	for i in 60: await process_frame
	var jm: Node = current_scene; var pl: CharacterBody3D = jm.player
	print("COURSE cps ", jm._cps.size(), " goal ", jm._goal, " pieces ", JumpPiece.all.size())
	# every jump: edge gap and rise
	var path: Array = jm._t2_path; var worst_gap := 0.0; var worst_rise := 0.0; var bad := []
	for i in range(1, path.size()):
		var a: Array = path[i - 1]; var b: Array = path[i]
		var d := Vector2((b[0] as Vector3).x - (a[0] as Vector3).x, (b[0] as Vector3).z - (a[0] as Vector3).z).length()
		var gap := d - float(a[1]) - float(b[1]); var rise := (b[0] as Vector3).y - (a[0] as Vector3).y
		if a[2] == "jp_start" or b[2] == "jp_goal": continue      # (the start sits on its big pad; the goal is a walk on the roof)
		worst_gap = maxf(worst_gap, gap); worst_rise = maxf(worst_rise, rise)
		if gap > 2.3 or rise > 1.0: bad.append([i, a[2], b[2], "%.2f" % gap, "%.2f" % rise])
	print("JUMPS ", path.size() - 1, " worst gap %.2f m, worst rise %.2f m, too far: %s" % [worst_gap, worst_rise, bad])
	await shot("1start", 20)
	var find := func(id: String) -> JumpPiece:
		for p in JumpPiece.all: if p.id == id: return p
		return null
	# cog: stand on it 2 s
	var g: JumpPiece = find.call("jp_gear")
	pl.global_position = g.global_position + Vector3(1.0, 0.8, 0); pl.velocity = Vector3.ZERO
	for i in 20: await physics_frame
	var g0 := pl.global_position
	for i in 120: await physics_frame
	print("GEAR rode %.2f m in 2 s (still on: %s)" % [Vector2(pl.global_position.x - g0.x, pl.global_position.z - g0.z).length(), pl.global_position.y > g.global_position.y])
	# red strip
	jm._cp = 1
	var k: JumpPiece = find.call("jp_kill")
	var falls0: int = jm._falls
	pl.global_position = k.global_position + Vector3(0, 0.5, 0); pl.velocity = Vector3.ZERO
	for i in 20: await physics_frame
	print("KILL falls ", falls0, " -> ", jm._falls, " back at cp1 ", pl.global_position.distance_to(jm._cps[1][0]) < 2.0)
	# spin bar: stand on the deck, wait for the bar
	var sp: JumpPiece = find.call("jp_spin")
	pl.global_position = sp.global_position + Vector3(2.0, 0.3, 0); pl.velocity = Vector3.ZERO
	var hit := false; var s0 := pl.global_position
	for i in 240:
		await physics_frame
		if pl.global_position.distance_to(s0) > 1.5: hit = true; break
	print("SPIN knocked ", hit, " moved %.1f m" % pl.global_position.distance_to(s0))
	await shot("2spin", 2)
	# blink: stand on one 4 s
	var bl: JumpPiece = find.call("jp_blink")
	var drop := false
	pl.global_position = bl.global_position + Vector3(0, 1.0, 0); pl.velocity = Vector3.ZERO
	for i in 240:
		await physics_frame
		if pl.global_position.y < bl.global_position.y - 1.0: drop = true; break
	print("BLINK dropped through when it went off: ", drop)
	# conveyor (pushing back): stand still 1 s
	var cv: JumpPiece = find.call("jp_conv")
	jm._cp = 4
	for p in JumpPiece.all: if p.id == "jp_pend": p.set_physics_process(false)
	pl.global_position = cv.global_position + Vector3(0, 0.9, 0); pl.velocity = Vector3.ZERO
	for i in 15: await physics_frame
	var c0 := pl.global_position
	for i in 60: await physics_frame
	var push := pl.global_position - c0
	print("CONVEYOR moved %.2f m in 1 s, along belt %.2f (belt x axis %s)" % [Vector2(push.x, push.z).length(), push.dot(cv.global_basis.x.normalized()), cv.global_basis.x.normalized().snapped(Vector3(0.01,0.01,0.01))])
	for p in JumpPiece.all: if p.id == "jp_pend": p.set_physics_process(true)
	# pendulum: stand under it
	var pe: JumpPiece = find.call("jp_pend")
	pl.global_position = pe.global_position + Vector3(0, 0.6, 0); pl.velocity = Vector3.ZERO
	var p0 := pl.global_position; var knocked := false
	for i in 240:
		await physics_frame
		if Vector2(pl.global_position.x - p0.x, pl.global_position.z - p0.z).length() > 2.0: knocked = true; break
	print("PENDULUM knocked ", knocked)
	await shot("3pend", 2)
	# the wall: a view from the last checkpoint
	pl.global_position = (jm._cps[5][0] as Vector3) + Vector3(0, 1, 0); pl.velocity = Vector3.ZERO; jm._cp = 5
	for i in 30: await physics_frame
	await shot("4wall", 4)
	# finish
	jm._t = 140.0; jm._falls = 0
	pl.global_position = jm._goal + Vector3(0, 0.6, 0); pl.velocity = Vector3.ZERO
	for i in 20: await physics_frame
	print("FINISH done ", jm._done, " best ", P._d.get("best_jump2"), " clean flag ", P._d.get("jump2_clean"), " last reward ", load("res://missions.gd").last_reward)
	await shot("5finish", 6)
	quit()
