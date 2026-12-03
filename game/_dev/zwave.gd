extends SceneTree
## real path crowd: Main.tscn survival (endless), a late wave spawned by the WaveManager itself, the player standing
## (invulnerable) at the start. Prints CPU ms per 2 s window (process / physics) and how many are alive.
## args: <map> <wave>
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var C = root.get_node("Controls"); C.reset(); C.sel_map = a[0] if a.size() > 0 else "bridge"; C.wave_mode = 0
	change_scene_to_file("res://Main.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var wm = null
	for x in sc.find_children("*", "Node", true, false):
		if x is WaveManager: wm = x
	wm._wave = (int(a[1]) if a.size() > 1 else 10) - 2; wm._prep = 0.05
	var worst := 0.0; var sum := 0.0; var n := 0
	for w in 20:
		var pr := 0.0; var ph := 0.0; var mx := 0.0
		for i in 60:
			sc.player.invuln_t = 99.05
			var t0 := Time.get_ticks_usec()
			await process_frame
			var f: float = (Time.get_ticks_usec() - t0) / 1000.0
			pr += f; mx = maxf(mx, f)
		var alive: int = sc.get_tree().get_nodes_in_group("zombie").size()
		print("  t=%2ds alive %2d  frame %.2f ms  worst %.1f" % [w + 1, alive, pr / 60.0, mx])
		if OS.has_environment("SHOT") and w in [7, 12]:
			var zz: Array = sc.get_tree().get_nodes_in_group("zombie"); var cen := Vector3.ZERO
			for z in zz: cen += z.global_position
			cen /= maxf(1, zz.size())
			var d: Vector3 = cen - sc.player.global_position
			sc.player.aim_yaw = rad_to_deg(atan2(-d.x, -d.z)); sc.player.aim_pitch = -5.0
			for i in 10: sc.player.invuln_t = 99.05; await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/zp/crowd_%s_%d.png" % [OS.get_environment("SHOT"), w])
		if w >= 5: sum += pr / 60.0; n += 1; worst = maxf(worst, mx)
	var zs: Array = sc.get_tree().get_nodes_in_group("zombie")
	var mi := 0; var surf := 0; var sh := 0; var faces := 0
	for x in zs[0].find_children("*", "MeshInstance3D", true, false):
		var m := x as MeshInstance3D
		if not m.is_visible_in_tree(): continue
		mi += 1; surf += m.mesh.get_surface_count(); faces += m.mesh.get_faces().size() / 3
		if m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: sh += 1
	print("one zombie: %d visible meshes, %d surfaces, %d faces, %d cast shadows  body %s" % [mi, surf, faces, sh, zs[0].body_id if "body_id" in zs[0] else "?"])
	print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " objects ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	for z in zs: z.visible = false
	for i in 4: await process_frame
	print("zombies hidden: draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	print("MEAN cpu %.2f ms (t>5s)  worst %.1f" % [sum / n, worst])
	quit()
