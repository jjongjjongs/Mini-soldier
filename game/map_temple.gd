class_name MapTemple
extends MapPlan
## 산사 (mountain temple) bomb map, modelled in Blender (tools/blender/build_temple.py + export_temple.py):
## a curved valley of stone terraces, A = 대웅전 yard (top), B = 경회루 on the pond (north-west).
## Here: load the model, collisions for every Col_* mesh, trunk colliders for the trees inside the
## valley, an invisible wall round the valley outline, spawns / sites from temple.json, navmesh.

func build_temple() -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/temple.json"))
	_hw = 70.0; _hh = 60.0; _bx = _hw; _bz = _hh
	_env(Color(0.62, 0.74, 0.88), Color(0.78, 0.80, 0.80), 1.0, Vector3(-50, -40, 0), Color(1.0, 0.95, 0.86), 1.25, Color(0.72, 0.80, 0.84), 0.004)
	for l in root.find_children("*", "DirectionalLight3D", false, false): (l as DirectionalLight3D).directional_shadow_max_distance = 32.0   # big open valley: shadows near the player only
	var model: Node3D = (load("res://assets/maps/temple.gltf") as PackedScene).instantiate()
	nav.add_child(model)
	_batch_trees(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var nm := String(m.name)
		if nm.begins_with("Col_"):
			m.create_trimesh_collision()
		else:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if nm.begins_with("Vis_Steps") or nm.begins_with("Vis_Water") else m.cast_shadow
		if nm.begins_with("Col_Terrain"): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # 16 chunks of ground: walls / buildings cast the shadows that matter
		if nm.begins_with("Col_Terrain") or nm.begins_with("Col_Walls") or nm.begins_with("Col_Buildings"):      # baked colour lives in the vertex colours
			for si in m.mesh.get_surface_count():
				var sm := m.mesh.surface_get_material(si) as StandardMaterial3D
				if sm: var dm := sm.duplicate() as StandardMaterial3D; dm.vertex_color_use_as_albedo = true; dm.albedo_color = Color.WHITE; m.set_surface_override_material(si, dm)
		if nm.begins_with("Vis_Water"):
			var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.22, 0.46, 0.56, 0.78); wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wm.roughness = 0.05; wm.metallic = 0.35; wm.metallic_specular = 0.9
			wm.cull_mode = BaseMaterial3D.CULL_DISABLED                 # the surface was exported facing down: show both sides
			m.material_override = wm
	# tree trunks inside the valley block bullets and players
	for t in d["trunks"]:
		var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = 0.35; cy.height = 8.0
		cs.shape = cy; sb.add_child(cs); sb.position = Vector3(t[0], float(t[1]) + 4.0, t[2]); nav.add_child(sb)
	# the rock tunnel is visual only: solid side walls plus a steep (50 deg) tent roof, so nobody walks on the arch
	for c in d.get("cave", []):
		var p0 := Vector3(c[0], c[1], c[2]); var p1 := Vector3(c[3], c[4], c[5]); var hw := float(c[6]) * 0.5
		var flat := Vector3(p1.x - p0.x, 0, p1.z - p0.z); var L := flat.length(); var yaw := atan2(-flat.z, flat.x)
		var n := int(ceil(L / 1.5))
		for k in n:
			var t := (k + 0.5) / n; var q := p0.lerp(p1, t)
			var basis := Basis(Vector3.UP, yaw)
			var side := basis * Vector3(0, 0, 1)
			for sg in [-1.0, 1.0]:
				var parts := [[Vector3(L / n + 0.2, 3.2, 0.5), side * sg * (hw + 0.35) + Vector3(0, 1.1, 0), 0.0]]
				var run := hw + 2.2; var ang := deg_to_rad(50.0); var sl := run / cos(ang)
				parts.append([Vector3(L / n + 0.2, 0.4, sl), side * sg * (run * 0.5) + Vector3(0, -0.3 + run * tan(ang) * 0.5, 0), sg * ang])
				parts.append([Vector3(L / n + 0.2, 8.0, run - hw), side * sg * ((run + hw) * 0.5) + Vector3(0, -4.2, 0), 0.0])   # solid bank under the eaves: no crawl space where the tunnel climbs above the meadow
				for pt in parts:
					var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = pt[0]
					cs.shape = bx; sb.add_child(cs); sb.position = q + pt[1]
					sb.basis = basis * Basis(Vector3(1, 0, 0), pt[2]); nav.add_child(sb)
	# keep everyone in the valley: invisible walls along the outline, a little outside it
	var ol: Array = d["outline"]
	for i in ol.size() - 1:
		var a := Vector2(ol[i][0], ol[i][1]); var b := Vector2(ol[i + 1][0], ol[i + 1][1])
		var L := a.distance_to(b)
		if L < 0.05: continue
		var c := (a + b) * 0.5; var dir := (b - a) / L
		var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(L + 0.6, 40.0, 1.0)
		cs.shape = bx; sb.add_child(cs); sb.position = Vector3(c.x, 15.0, c.y); sb.rotation.y = -atan2(dir.y, dir.x); nav.add_child(sb)
	# low windows of the halls: a two-way jump link over each sill for the bots
	for v in d.get("vaults", []):
		JumpLinks.add_link(nav, Vector3(v[0][0], v[0][1], v[0][2]), Vector3(v[1][0], v[1][1], v[1][2]), "up", [Vector3(v[2][0], v[2][1], v[2][2]), Vector3(v[3][0], v[3][1], v[3][2])], true)   # inside <-> yard, over the sill and the platform ledge
	Radar.overview = load("res://assets/maps/temple_overview.png")
	var ac: Array = d["site_a_c"]; var bc: Array = d["site_b_c"]
	_site_mark("A", Vector3(ac[0], float(ac[1]) + 0.06, ac[2]), PLANT)
	_site_mark("B", Vector3(bc[0], float(bc[1]) + 0.06, bc[2]), PLANT)
	_bake_colliders()
	if not MapBuilder.backdrop:
		MapIntel.analyze(nav.get_world_3d(), Rect2(-_hw, -_hh, _hw * 2.0, _hh * 2.0))
	var att: Array[Vector3] = []; for p in d["att"]: att.append(Vector3(p[0], p[1], p[2]))
	var def: Array[Vector3] = []; for p in d["def"]: def.append(Vector3(p[0], p[1], p[2]))
	# plant zones: the marked PLANT rectangle round each site centre (temple.json's "site_a" / "site_b" outline the
	# whole terrace - far too big to plant anywhere in)
	var pa := _plant_poly(d["site_a_c"]); var pb := _plant_poly(d["site_b_c"])
	var mid: Array = d["mid"]
	return {"att": att, "def": def, "red": att, "blue": def, "ffa": att + def, "zombie": att + def, "player": att[0],
		"bounds": Rect2(-_hw, -_hh, _hw * 2.0, _hh * 2.0), "mid": Vector3(mid[0], mid[1], mid[2]),
		"site_a": _rect_poly(pa), "site_b": _rect_poly(pb), "site_a_poly": pa, "site_b_poly": pb}

const PLANT := Vector2(11.0, 9.0)
func _plant_poly(c: Array) -> PackedVector2Array:
	var x := float(c[0]); var z := float(c[2]); var h := PLANT * 0.5
	return PackedVector2Array([Vector2(x - h.x, z - h.y), Vector2(x + h.x, z - h.y), Vector2(x + h.x, z + h.y), Vector2(x - h.x, z + h.y)])

func _rect_poly(p: PackedVector2Array) -> Rect2:
	var r := Rect2(p[0], Vector2.ZERO)
	for q in p: r = r.expand(q)
	return r

## ~530 trees were one draw call per tree and material (over 1200 calls looking up the valley from the
## attackers' start): put every tree of the same mesh into one MultiMesh (a handful of calls)
func _batch_trees(model: Node3D) -> void:
	var by_mesh := {}
	for mi in model.find_children("Vis_Tree*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not by_mesh.has(m.mesh): by_mesh[m.mesh] = []
		by_mesh[m.mesh].append(m.global_transform if m.is_inside_tree() else (model.transform * m.transform))
		m.queue_free()
	for mesh in by_mesh:
		var xs: Array = by_mesh[mesh]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xs.size()
		for i in xs.size(): mm.set_instance_transform(i, xs[i])
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # ~500 trees in the shadow pass were the start-area lag
		nav.add_child(mmi)
