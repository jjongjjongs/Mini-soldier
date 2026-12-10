extends SceneTree
## firefight pictures for the web page (real match, bots fighting): an over-the-shoulder camera on a red (player's team)
## bot that is shooting at an enemy it can see. -- <res://Scene.tscn> <map> <max frames> <out prefix> [max shots]
## run with --fixed-fps 30. Saves <prefix>_<n>.png, picked by hand afterwards.
var _cam: Camera3D
var _last := {}
var _preset := 0
func _initialize() -> void:
	_run()
func _bots() -> Array:
	var out := []
	for n in current_scene.find_children("*", "CharacterBody3D", true, false):
		if n is BotPlayer and n.alive: out.append(n)
	return out
func _clear(a: Vector3, b: Vector3, ex: Array) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.exclude = ex; q.collision_mask = 1
	return current_scene.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _place(a: BotPlayer, b: BotPlayer) -> float:        # -> score (0 = no good view)
	var fw := b.global_position - a.global_position; var d := fw.length(); fw.y = 0.0
	if d < 3.5 or d > 13.0: return 0.0
	fw = fw.normalized(); var rt := fw.cross(Vector3.UP).normalized()
	var head := a.global_position + Vector3.UP * 1.3
	if not _clear(head, b.global_position + Vector3.UP * 1.0, [a.get_rid(), b.get_rid()]): return 0.0
	# preset 0: over the shoulder (long lens). preset 1: from the side, shooter left / target right (tracers cross the frame)
	var sets := [[2.3, 1.0, 0.35, 0.85, 45.0], [0.8, 2.8, 0.1, 0.5, 58.0]]
	var st: Array = sets[_preset % 2]
	for side in [1.0, -1.0]:
		var cp: Vector3 = head - fw * st[0] + rt * side * st[1] + Vector3.UP * st[2]
		if not _clear(head, cp, [a.get_rid()]): continue
		if not _clear(cp, b.global_position + Vector3.UP * 1.0, [a.get_rid(), b.get_rid()]): continue
		var crowd := false
		for o in current_scene.find_children("*", "CharacterBody3D", true, false):
			if o != a and (o as Node3D).global_position.distance_to(cp) < 1.8: crowd = true
		if crowd: continue
		_cam.fov = st[4]
		_cam.global_position = cp
		_cam.look_at(a.global_position + fw * d * st[3] + Vector3.UP * 1.0)
		var sc := 1.0 + (13.0 - d) * 0.15
		for o in _bots():                       # more people in the frame = better
			if o != a and o != b and _cam.is_position_in_frustum(o.global_position + Vector3.UP) and o.global_position.distance_to(cp) < 18.0: sc += 0.5
		return sc
	return 0.0
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var C = root.get_node("Controls")
	C.sel_map = a[1]; C.view_fp = false; C.wave_mode = 5
	C.reset(); C.set_zmode(false)
	change_scene_to_file(a[0])
	for i in 20: await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	_cam = Camera3D.new(); current_scene.add_child(_cam); _cam.fov = 62.0
	var maxs := int(a[4]) if a.size() > 4 else 10
	var n := 0; var gap := 0; var cur: BotPlayer = null; var cur_sc := 0.0
	RenderingServer.render_loop_enabled = false
	for f in int(a[2]):
		await process_frame
		gap -= 1
		if current_scene == null: break
		# did the bot the camera was on fire during the frame that was just drawn?
		if cur != null and is_instance_valid(cur) and gap <= 0 and float(cur.last_shot_t) != float(_last.get(cur.get_instance_id(), -99.0)):
			var img := root.get_viewport().get_texture().get_image()
			img.save_png("%s_%d.png" % [a[3], n]); print("shot ", n, " frame ", f, " score ", cur_sc, " by ", cur.bot_name, " ", cur.wid)
			n += 1; gap = 40; _preset += 1
			if n >= maxs: break
		for b in _bots():
			_last[b.get_instance_id()] = b.last_shot_t
			if b._soldier and b._soldier._xray_on: b._soldier.set_xray(false)    # (the see-through ally silhouette is for the player's own camera)
		# aim the camera for the next frame
		cur = null; cur_sc = 0.0
		var best: BotPlayer = null; var bt: BotPlayer = null
		for b in _bots():
			if b.team != 0 or b._target == null or not is_instance_valid(b._target) or not (b._target is BotPlayer): continue
			if not b._target.alive: continue
			var sc := _place(b, b._target)
			if sc > cur_sc: cur_sc = sc; best = b; bt = b._target
		if best != null:
			_place(best, bt); cur = best; _cam.make_current()
		RenderingServer.render_loop_enabled = best != null and gap <= 1
	print("done ", n)
	quit()
