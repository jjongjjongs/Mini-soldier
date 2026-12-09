extends SceneTree
## body numbers a gun is designed from (rest pose, soldier space: +X = the soldier's right, -Z = forward):
## arm lengths, hand box, front surface of the trunk / head rasterised from the triangles.  -- <body> <out.json>
const CELL := 0.01
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var w := Node3D.new(); root.add_child(w)
	var s := Soldier.new(); s.body = a[0]; w.add_child(s); s.setup(Color(0.2, 0.3, 0.7))
	await process_frame
	var sk: Skeleton3D = s._tgt
	var rel: Transform3D = s._rel(sk)
	var out := {"body": a[0], "cell": CELL, "bones": {}}
	for n in ["UpperArm.R", "UpperArm.L", "LowerArm.R", "LowerArm.L", "Hand.R", "Hand.L", "Middle2.R", "Middle3.R", "Middle4.R", "Index2.R", "Pinky2.R", "Head", "Neck", "Chest", "Torso", "Abdomen", "Shoulder.R", "Shoulder.L", "Hips"]:
		var b := sk.find_bone(n)
		if b >= 0:
			var p: Vector3 = rel * sk.get_bone_global_rest(b).origin
			out["bones"][n] = [p.x, p.y, p.z]
	var trunk := ["Hips", "Abdomen", "Torso", "Chest", "Neck", "Shoulder.L", "Shoulder.R", "Spine", "Spine1", "Spine2", "UpperLeg.L", "UpperLeg.R"]
	var grids := {"trunk": {}, "head": {}}
	var hb := AABB(); var first := true
	var ua0: Vector3 = rel * sk.get_bone_global_rest(sk.find_bone("UpperArm.R")).origin
	var ua1: Vector3 = rel * sk.get_bone_global_rest(sk.find_bone("LowerArm.R")).origin
	var ua2: Vector3 = rel * sk.get_bone_global_rest(sk.find_bone("Hand.R")).origin
	var ur := PackedFloat32Array(); var lr := PackedFloat32Array()       # distances of the arm's points from its bone
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.skin == null or m.mesh == null or s._gun.is_ancestor_of(m): continue
		var skin := m.skin; var names := []; var mats: Array[Transform3D] = []
		for i in skin.get_bind_count():
			var bi := skin.get_bind_bone(i)
			if bi < 0: bi = sk.find_bone(skin.get_bind_name(i))
			names.append(sk.get_bone_name(bi) if bi >= 0 else "")
			mats.append(rel * sk.get_bone_global_rest(bi) * skin.get_bind_pose(i) if bi >= 0 else Transform3D())
		for si in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]; var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var k := ws.size() / maxi(vs.size(), 1)
			var pos := PackedVector3Array(); pos.resize(vs.size()); var grp := PackedByteArray(); grp.resize(vs.size())
			for v in vs.size():
				var acc := Vector3.ZERO; var top := -1.0; var tb := 0; var hw := 0.0
				for j in k:
					var wt := ws[v * k + j]
					if wt <= 0.0: continue
					acc += (mats[bs[v * k + j]] * vs[v]) * wt
					if wt > top: top = wt; tb = bs[v * k + j]
					var nm: String = names[bs[v * k + j]]
					if nm.ends_with(".R") and (nm.begins_with("Hand") or nm.begins_with("Index") or nm.begins_with("Middle") or nm.begins_with("Ring") or nm.begins_with("Pinky") or nm.begins_with("Thumb")): hw += wt
				pos[v] = acc
				if names[tb] == "UpperArm.R" or names[tb] == "Shoulder.R":
					var tt := clampf((acc - ua0).dot(ua1 - ua0) / (ua1 - ua0).length_squared(), 0.0, 1.0)
					if names[tb] == "UpperArm.R" or acc.x > ua0.x - 0.02: ur.append(acc.distance_to(ua0.lerp(ua1, tt)))
				elif names[tb] == "LowerArm.R":
					var t2 := clampf((acc - ua1).dot(ua2 - ua1) / (ua2 - ua1).length_squared(), 0.0, 1.0)
					lr.append(acc.distance_to(ua1.lerp(ua2, t2)))
				grp[v] = 1 if names[tb] in trunk else (2 if names[tb] == "Head" else 0)
				if hw > 0.7:
					hb = AABB(acc, Vector3.ZERO) if first else hb.expand(acc); first = false
			for t in range(0, idx.size(), 3):
				var g := grp[idx[t]]
				if g == 0 or grp[idx[t + 1]] != g or grp[idx[t + 2]] != g: continue
				var p0 := pos[idx[t]]; var p1 := pos[idx[t + 1]]; var p2 := pos[idx[t + 2]]
				var n := int(ceil(maxf(p0.distance_to(p1), maxf(p1.distance_to(p2), p2.distance_to(p0))) / (CELL * 0.5))) + 1
				var gd: Dictionary = grids["trunk" if g == 1 else "head"]
				for i in n + 1:
					for j in n + 1 - i:
						var q := p0 + (p1 - p0) * (float(i) / n) + (p2 - p0) * (float(j) / n)
						var key := "%d,%d" % [roundi(q.x / CELL), roundi(q.y / CELL)]
						if not gd.has(key) or q.z < gd[key]: gd[key] = snappedf(q.z, 0.001)
	out["hand_box"] = [hb.position.x, hb.position.y, hb.position.z, hb.size.x, hb.size.y, hb.size.z]
	ur.sort(); lr.sort()
	out["upper_r"] = ur[int(ur.size() * 0.7)] if ur.size() > 0 else 0.08
	out["lower_r"] = lr[int(lr.size() * 0.7)] if lr.size() > 0 else 0.06
	print(" arm radius upper %.3f lower %.3f" % [out["upper_r"], out["lower_r"]])
	out["trunk"] = grids["trunk"]; out["head"] = grids["head"]
	var f := FileAccess.open(a[1], FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close()
	print("MEASURED ", a[0], " hand box ", hb.size, " trunk cells ", grids["trunk"].size(), " head cells ", grids["head"].size())
	quit()
