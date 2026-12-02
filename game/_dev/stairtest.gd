extends SceneTree
## 계단: every stair piece of the map kit set down in an open field (Training ground is flat at x<-30?) - the real player
## walks across it from 8 directions (straight / diagonal, up and down). Reports: how high it got, stops (speed < 40% for
## 3+ frames while not walking into a wall head-on), one-frame hitches, and bobbing (y going down while walking up).
var C
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	var ids: Array = OS.get_cmdline_user_args() if OS.get_cmdline_user_args().size() else ["steps_04", "steps_10", "steps_16", "steps_16w", "steps_32", "stairs", "city_stairs_entrance_concrete", "container_stack", "scaffold_stairs"]
	C.reset(); C.set_zmode(false); C.view_fp = false; C.sel_map = "quarter"
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 90: await process_frame
	var sc: Node = current_scene; var pl: CharacterBody3D = sc.player
	for b in sc.get("_bots"): (b as Node).set_physics_process(false); (b as Node).set_process(false); (b as Node3D).global_position = Vector3(0, -200, 0)
	var MK = load("res://map_kit.gd")
	var base := Vector3(0, 30, 0)                      # a test floor high above the map
	var fl := StaticBody3D.new(); var fcs := CollisionShape3D.new(); var fb := BoxShape3D.new(); fb.size = Vector3(80, 1, 80); fcs.shape = fb; fl.add_child(fcs)
	sc.add_child(fl); fl.global_position = base - Vector3(0, 0.5, 0)
	for id in ids:
		var o := [id, base.x, base.y, base.z, 0.0, 1.0, "", 1]
		var n: Node3D = MK.make(o); sc.add_child(n)
		var inf: Dictionary = MK.info(id); var sz: Array = inf["size"]
		var top := base.y + float(sz[1])
		var res := []
		var tot_stop := 0; var tot_hitch := 0
		for dir_i in 8:
			var ang := TAU * dir_i / 8.0
			var d := Vector3(sin(ang), 0, cos(ang))
			var L := maxf(float(sz[0]), float(sz[2])) * 0.5 + 2.5
			var start := base + Vector3(float(inf.get("off", [0, 0])[0]), 0, float(inf.get("off", [0, 0])[1])) - d * L
			pl.global_position = start + Vector3(0, 0.2, 0); pl.velocity = Vector3.ZERO; pl.invuln_t = 99.0
			var yaw := rad_to_deg(atan2(-d.x, -d.z)); pl.aim_yaw = yaw; pl.rotation.y = deg_to_rad(yaw)
			for i in 8: await physics_frame
			var top_at := Vector3.ZERO; var ymax := -99.0; var stops := 0; var hitch := 0; var slow := 0; var prev := pl.global_position; var bob := 0.0; var prevy := pl.global_position.y
			for f in int(L * 2.0 / 5.0 * 60.0) + 30:
				C.move = Vector2(0, -1); await physics_frame
				var p := pl.global_position
				var hv := Vector2(p.x - prev.x, p.z - prev.z).length() * 60.0
				prev = p
				if p.y > ymax + 0.01: ymax = p.y; top_at = p
				if f < 8: continue
				var head_on := false
				for i in pl.get_slide_collision_count():
					var nn := pl.get_slide_collision(i).get_normal(); var nh := Vector3(nn.x, 0, nn.z)
					if nn.y < 0.7 and nh.length() > 0.1 and nh.normalized().dot(d) < -0.85: head_on = true
				if head_on: slow = 0; continue
				if hv < 2.0: slow += 1
				else: slow = 0
				if slow == 3:
					stops += 1
					if OS.has_environment("DBG"):
						var kc := KinematicCollision3D.new(); var blocked := pl.test_move(pl.global_transform, d * 0.1, kc)
						print("   TEST blocked ", blocked, " n ", kc.get_normal() if blocked else Vector3.ZERO, " at ", (kc.get_position() - base) if blocked else Vector3.ZERO, " col ", (kc.get_collider() as Node).name if blocked else "", " vel ", pl.velocity.snapped(Vector3(0.01,0.01,0.01)), " floor ", pl.is_on_floor())
					if OS.has_environment("DBG"): print("   STOP ", id, " dir ", dir_i * 45, " at ", (p - base).snapped(Vector3(0.01, 0.01, 0.01)), " contacts ", range(pl.get_slide_collision_count()).map(func(i): return [pl.get_slide_collision(i).get_normal().snapped(Vector3(0.01, 0.01, 0.01)), (pl.get_slide_collision(i).get_position() - base).snapped(Vector3(0.01, 0.01, 0.01))]))
				if hv >= 2.0 and hv < 3.5: hitch += 1
			C.move = Vector2.ZERO
			if ymax - base.y > 0.8:                         # it climbed: turn round and walk back down
				pl.global_position = top_at - d * 0.3 + Vector3(0, 0.05, 0); pl.velocity = Vector3.ZERO
				for i in 6: await physics_frame
				var top_y := pl.global_position.y
				pl.aim_yaw += 180.0; pl.rotation.y = deg_to_rad(pl.aim_yaw)
				var air := 0; var dh := 0; var prev2 := pl.global_position
				for f in int(L * 2.0 / 5.0 * 60.0):
					C.move = Vector2(0, -1); await physics_frame
					var hv2 := Vector2(pl.global_position.x - prev2.x, pl.global_position.z - prev2.z).length() * 60.0; prev2 = pl.global_position
					if not pl.is_on_floor(): air += 1
					if f > 6 and pl.global_position.y > base.y + 0.05 and hv2 < 3.5: dh += 1
				C.move = Vector2.ZERO
				res.append("(내려옴 %.1f→%.1fm 공중%d 덜컥%d)" % [top_y - base.y, pl.global_position.y - base.y, air, dh])
			tot_stop += stops; tot_hitch += hitch
			res.append("%d°:%s%.1fm%s" % [dir_i * 45, "" if stops == 0 else "멈춤%d " % stops, ymax - base.y, "" if hitch == 0 else " 덜컥%d" % hitch])
		print("%-30s 높이 %.1f | 멈춤 %d 덜컥 %d | %s" % [id, float(sz[1]), tot_stop, tot_hitch, " ".join(res)])
		n.queue_free()
		for i in 3: await physics_frame
	quit()
