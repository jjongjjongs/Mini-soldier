extends SceneTree
## real path at phone size: 격자 picker (10cm) and 늘리기 (face squares) in the map editor, then the same map in a match:
## the stretched wall blocks rays where the old wall never reached
var me: Control
func _initialize() -> void: _run()
func W(p: Vector2) -> Vector2: return root.get_final_transform() * (me.get_global_transform_with_canvas() * p)
func press(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = 0; e.pressed = down; e.position = W(p); Input.parse_input_event(e)
func drag(a: Vector2, b: Vector2) -> void:
	press(a, true); await process_frame
	var last := W(a)
	for k in 14:
		var q := W(a.lerp(b, (k + 1) / 14.0))
		var m := InputEventScreenDrag.new(); m.index = 0; m.position = q; m.relative = q - last; Input.parse_input_event(m); last = q
		await process_frame
	await process_frame
	press(b, false); for i in 4: await process_frame
func tap(p: Vector2) -> void:
	press(p, true); await process_frame; press(p, false); for i in 4: await process_frame
func tapc(c: Control) -> void:
	await tap(me.get_global_transform_with_canvas().affine_inverse() * (c.get_global_transform_with_canvas() * (c.size * 0.5)))
func mbtn(k: String) -> Button:
	for b in (me._menu.get_child(0).get_child(0) as HBoxContainer).get_children(): if b.get_meta("k") == k: return b
	return null
func shot(n: String) -> void:
	for i in 4: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/st_%s.png" % n)
func hits(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b); return not space.intersect_ray(q).is_empty()
func face(o: Array, ax: int, sd: float) -> Vector3:
	var ob: Array = me._obb_of(o); return (ob[0] as Vector3) + (ob[1] as Basis)[ax] * sd * (ob[2] as Vector3)[ax]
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
	me._target = Vector3(-10, 0, 10); me.add_obj("sp_red"); me._target = Vector3(10, 0, 10); me.add_obj("sp_blue")
	me._target = Vector3(0, 0, 0); me.add_obj("wall_brick"); var wi: int = me._d["objs"].size() - 1
	me._d["objs"][wi][4] = 30.0; me._refresh_obj(wi)
	me._sel = -1; me._update_sel()
	me._target = Vector3(1, 1, 0); me._dist = 16; me._yaw = 0.35; me._pitch = -0.5; me._place_cam()
	me._drawer_open = false; me._right_open = false; me._layout()
	for i in 8: await process_frame
	# ---- 격자 10cm
	await tapc(me._tool_btns["grid"]); print("GRID popup open ", is_instance_valid(me._grid_pop))
	await shot("1grid")
	var b10: Button = null
	for b in me._grid_pop.find_children("*", "Button", true, false): if (b as Button).text == "10cm": b10 = b
	await tapc(b10); print("GRID step ", me._step, " button '", me._tool_btns["grid"].text, "' popup ", is_instance_valid(me._grid_pop))
	await tap(me._G(me._obb(wi)[0] + Vector3(0, 0.5, 0))); print("SEL ", me._sel)
	var g: Dictionary = me._gz_geo(); var c2: Vector2 = me._G(g["c"]); var xe: Vector2 = me._G(g["x"])
	await drag(xe, xe + (xe - c2).normalized() * 37.0)
	var o: Array = me._d["objs"][wi]; print("MOVE x 10cm steps -> x=", o[1], " (", is_equal_approx(fmod(absf(float(o[1])) * 10.0 + 0.0001, 1.0), 0.0001) , ")")
	g = me._gz_geo(); var ye: Vector2 = me._G(g["y"]); await drag(ye, ye + Vector2(0, -23)); print("MOVE y 5cm steps -> y=", me._d["objs"][wi][2])
	me._d["objs"][wi][2] = 0.0; me._refresh_obj(wi)
	# ---- 늘리기
	await tapc(mbtn("st")); print("STRETCH mode ", me._stretching(), " kinds ", me._gz_kinds())
	await shot("2mode")
	o = me._d["objs"][wi]
	var left0 := face(o, 0, -1.0); var right0 := face(o, 0, 1.0)
	var fp: Dictionary = me._face_pts(); var px: Vector2 = me._G(fp["+x"]); c2 = me._G(me._obb(wi)[0])
	press(px, true); await process_frame
	var last := W(px)
	for k in 14:
		var q := W(px.lerp(px + (px - c2).normalized() * 260.0, (k + 1) / 14.0))
		var m := InputEventScreenDrag.new(); m.index = 0; m.position = q; m.relative = q - last; Input.parse_input_event(m); last = q
		await process_frame
	await shot("3drag")
	print("TIP ", me._gz_tip)
	press(me.get_global_transform_with_canvas().affine_inverse() * (root.get_final_transform().affine_inverse() * last), false); for i in 4: await process_frame
	o = me._d["objs"][wi]
	var left1 := face(o, 0, -1.0); var right1 := face(o, 0, 1.0)
	print("STRETCH x S=", o[14], " len %.2f -> %.2f | left face moved %.3f m | right face moved %.2f m" % [left0.distance_to(right0), left1.distance_to(right1), left0.distance_to(left1), right0.distance_to(right1)])
	var nd: Node3D = me._nodes[wi]
	print("NODE Stretch child ", nd.get_node_or_null("Stretch") != null, " scale ", nd.get_node("Stretch").scale if nd.get_node_or_null("Stretch") else null, " bodies at root ", nd.get_children().filter(func(x): return x is StaticBody3D).size())
	fp = me._face_pts(); var tp: Vector2 = me._G(fp["+y"]); await drag(tp, tp + Vector2(0, -120))
	o = me._d["objs"][wi]; print("STRETCH y S=", o[15], " bottom y ", MapKit.lowest(o) + float(o[2]))
	await shot("4done")
	# editor physics: a ray across where the old wall ended
	for i in 3: await physics_frame
	var sp: PhysicsDirectSpaceState3D = me._vp.find_world_3d().direct_space_state
	var outer := right0.lerp(right1, 0.6); var n := (me._obb(wi)[1] as Basis).z
	print("EDITOR ray past the old end hits ", hits(sp, outer + n * 3 + Vector3(0, 1, 0), outer - n * 3 + Vector3(0, 1, 0)), " | ray at 3.5 m high hits ", hits(sp, outer + n * 3 + Vector3(0, 3.5, 0), outer - n * 3 + Vector3(0, 3.5, 0)), " | beyond the new end ", hits(sp, right1 + (right1 - left1).normalized() * 1.0 + n * 3 + Vector3(0, 1, 0), right1 + (right1 - left1).normalized() * 1.0 - n * 3 + Vector3(0, 1, 0)))
	# panel row and 1:1
	me._right_open = true; me._layout(); me._panel_right(); for i in 3: await process_frame
	var row_ok := false
	for h in me._right.get_children(): if h is HBoxContainer and h.get_child_count() > 1 and h.get_child(0) is Label and (h.get_child(0) as Label).text == "늘림": row_ok = true; print("PANEL ", (h.get_child(1) as Label).text)
	await shot("5panel")
	me._right_open = false; me._layout()
	var saved: Array = (me._d["objs"][wi] as Array).duplicate()
	# ---- in a match
	me._play(0)
	for i in 120: await process_frame
	for i in 5: await physics_frame
	var scene := current_scene
	print("MATCH scene ", scene.name)
	var sp2: PhysicsDirectSpaceState3D = (scene as Node3D).get_world_3d().direct_space_state
	print("MATCH ray past the old end hits ", hits(sp2, outer + n * 3 + Vector3(0, 1, 0), outer - n * 3 + Vector3(0, 1, 0)), " | at 3.5 m ", hits(sp2, outer + n * 3 + Vector3(0, 3.5, 0), outer - n * 3 + Vector3(0, 3.5, 0)), " | beyond the new end ", hits(sp2, right1 + (right1 - left1).normalized() * 1.0 + n * 3 + Vector3(0, 1, 0), right1 + (right1 - left1).normalized() * 1.0 - n * 3 + Vector3(0, 1, 0)))
	var pl: Node3D = scene.get("player")
	if pl:
		var mid := (left1 + right1) * 0.5
		var at := mid + n * 12.0; at.y = 0.2
		pl.global_position = at
		var dirv := (mid - at); pl.set("aim_yaw", rad_to_deg(atan2(-dirv.x, -dirv.z))); pl.rotation.y = atan2(-dirv.x, -dirv.z)
		for i in 30: await process_frame
		await shot("6match")
		# walk into the wall where it used to end: the player stops at it
		var p0 := outer + n * 2.0; p0.y = 0.2; pl.global_position = p0; pl.rotation.y = atan2(n.x, n.z)
		(pl as CharacterBody3D).velocity = Vector3.ZERO
		for i in 40:
			(pl as CharacterBody3D).velocity = -n * 5.0; (pl as CharacterBody3D).move_and_slide(); await physics_frame
		print("MATCH walking into the stretched part: stopped %.2f m in front of the wall line" % ((pl.global_position - outer).dot(n)))
	quit()
