extends SceneTree
## gun vs body clipping: the body is CPU-skinned in its current pose, turned into a collision shape (hand / finger
## triangles left out - the fist is meant to close round the grip), and every gun vertex is tested for being inside it.
##   -- <body> [weapons,comma] [pose: aim|ready|run] [png prefix]
## prints  CLIP <body> <weapon> <pose> inside <n>/<total> depth <max m>   (0 inside = clean)
## and saves a close-up (red dots = gun points inside the body) per weapon when a prefix is given.
func _initialize() -> void: _run()

const HAND_BONES := ["Hand", "Thumb", "Index", "Middle", "Ring", "Pinky"]

func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var body: String = a[0] if a.size() > 0 else "rookie_tripo"
	var ids: Array = ["m4", "ak", "mp5", "shotgun", "sniper", "rpk", "pistol", "revolver"]
	if a.size() > 1 and a[1] != "": ids = Array(a[1].split(","))
	var pose: String = a[2] if a.size() > 2 else "aim"
	var png: String = a[3] if a.size() > 3 else ""
	var w := Node3D.new(); root.add_child(w)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-40, 150, 0); w.add_child(l)
	var l2 := DirectionalLight3D.new(); l2.rotation_degrees = Vector3(-25, -30, 0); l2.light_energy = 0.6; w.add_child(l2)
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.9, 0.9, 0.9); e.ambient_light_energy = 0.6; we.environment = e; w.add_child(we)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true; cam.fov = 26
	var worst := 0
	for id in ids:
		var s := Soldier.new(); s.body = body; w.add_child(s); s.setup(Color(0.22, 0.36, 0.72)); s.set_weapon(id)
		for f in 40:
			s.drive(1.0 if pose == "run" else 0.0, pose != "ready"); await process_frame
		var r: Array = await measure(s, w)
		var n: int = r[0]; var tot: int = r[1]; var depth: float = r[2]; var pts: Array = r[3]
		worst = maxi(worst, n)
		print("CLIP %s %s %s inside %d/%d depth %.3f" % [body, id, pose, n, tot, depth])
		if png != "":
			var dots: Array = []
			for p in pts:
				var mi := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.006; sm.height = 0.012; mi.mesh = sm
				var mat := StandardMaterial3D.new(); mat.albedo_color = Color(1, 0, 0); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.no_depth_test = true; mi.material_override = mat; w.add_child(mi); mi.global_position = p; dots.append(mi)
			var g: Vector3 = s.global_transform * (s._gun_s * s._anchor("grip"))
			var shots := []
			for v in [Vector3(-1.2, 0.2, -0.1), Vector3(0.9, 0.35, -0.9), Vector3(0.3, 0.6, 1.2)]:   # left, front-right, behind
				cam.position = g + v; cam.look_at(g + Vector3(0, 0.05, 0), Vector3.UP)
				for f in 3: await process_frame
				var im := root.get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); shots.append(im)
			var W: int = shots[0].get_width(); var H: int = shots[0].get_height()
			var out := Image.create(W * 3, H, false, Image.FORMAT_RGBA8)
			for i in 3: out.blit_rect(shots[i], Rect2i(0, 0, W, H), Vector2i(W * i, 0))
			out.save_png("%s_%s_%s.png" % [png, body, id])
			for d in dots: d.queue_free()
		s.queue_free()
		await process_frame
	print("CLIP_WORST %s %s %d" % [body, pose, worst])
	quit()

## [inside count, total, max depth, inside points]
func measure(s: Soldier, w: Node3D) -> Array:
	var gun_pts := PackedVector3Array()
	var faces := PackedVector3Array()
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if s._gun and s._gun.is_ancestor_of(m): continue
		if not m.visible or m.skin == null or m.mesh == null: continue
		faces.append_array(_skinned_faces(m))
	var shape := ConcavePolygonShape3D.new(); shape.backface_collision = true; shape.set_faces(faces)
	var sb := StaticBody3D.new(); sb.collision_layer = 1 << 19; sb.collision_mask = 0; var cs := CollisionShape3D.new(); cs.shape = shape; sb.add_child(cs); w.add_child(sb)
	for mi in s._gun.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		for si in m.mesh.get_surface_count():
			var vs: PackedVector3Array = m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			var step := maxi(1, vs.size() / 600)
			for i in range(0, vs.size(), step): gun_pts.append(m.global_transform * vs[i])
	await physics_frame; await physics_frame          # physics needs a step to see the new body
	return _inside(sb, gun_pts, w)

static func _inside(sb: StaticBody3D, pts: PackedVector3Array, w: Node3D) -> Array:
	# ray parity: count surface crossings along a few directions (odd = inside); majority vote
	var space := w.get_world_3d().direct_space_state
	var dirs := [Vector3.UP, Vector3(0.3, -1, 0.2).normalized(), Vector3(1, 0.1, 0.2).normalized(), Vector3(-0.2, 0.1, -1).normalized(), Vector3(-1, 0.2, 0.3).normalized()]
	var n := 0; var depth := 0.0; var ins := []
	for p in pts:
		var votes := 0; var dmin := INF
		for d in dirs:
			var o: Vector3 = p; var hits := 0; var first := INF
			for k in 24:
				var q := PhysicsRayQueryParameters3D.create(o, p + d * 2.0, 1 << 19); q.hit_back_faces = true
				var h := space.intersect_ray(q)
				if h.is_empty(): break
				hits += 1
				if hits == 1: first = p.distance_to(h["position"])
				o = (h["position"] as Vector3) + d * 0.0005
			if hits % 2 == 1: votes += 1; dmin = minf(dmin, first)
		if votes >= 3:
			n += 1; depth = maxf(depth, dmin); ins.append(p)
	sb.queue_free()
	return [n, pts.size(), depth, ins]

## posed triangles of a skinned mesh in world space, hand / finger triangles left out
static func _skinned_faces(m: MeshInstance3D) -> PackedVector3Array:
	var sk := m.get_node_or_null(m.skeleton) as Skeleton3D
	var out := PackedVector3Array()
	if sk == null: return out
	var skin := m.skin
	var mats: Array[Transform3D] = []; var handy: Array[bool] = []
	for i in skin.get_bind_count():
		var bi := skin.get_bind_bone(i)
		if bi < 0: bi = sk.find_bone(skin.get_bind_name(i))
		mats.append(sk.global_transform * sk.get_bone_global_pose(bi) * skin.get_bind_pose(i) if bi >= 0 else Transform3D())
		var nm := sk.get_bone_name(bi) if bi >= 0 else ""
		var h := false
		for hb in HAND_BONES: if nm.begins_with(hb): h = true
		handy.append(h)
	for si in m.mesh.get_surface_count():
		var arr := m.mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]; var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var k := ws.size() / maxi(vs.size(), 1)
		var pv := PackedVector3Array(); pv.resize(vs.size())
		var hv := PackedByteArray(); hv.resize(vs.size())
		for v in vs.size():
			var acc := Vector3.ZERO; var hw := 0.0
			for j in k:
				var wt := ws[v * k + j]
				if wt <= 0.0: continue
				var b := bs[v * k + j]
				acc += (mats[b] * vs[v]) * wt
				if handy[b]: hw += wt
			pv[v] = acc; hv[v] = 1 if hw > 0.5 else 0
		for t in range(0, idx.size(), 3):
			if hv[idx[t]] + hv[idx[t + 1]] + hv[idx[t + 2]] >= 2: continue
			out.append(pv[idx[t]]); out.append(pv[idx[t + 1]]); out.append(pv[idx[t + 2]])
	return out
