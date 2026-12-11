class_name MapBridge
extends MapZCity
## 무너진 다리 (collapsed bridge) zombie map: a river gorge under a highway bridge whose middle span fell in. Modelled in
## Blender (tools/blender/build_bridge.py, from the pieces in bridge_parts.py - also in 제작 · 맵 under 다리):
## river camp (start) -> the fallen span up to the pier cap -> a steel stair to the bank checkpoint -> the deck and its
## heli pad. The props (tents, cars, lamps ...) are catalogue pieces placed from the json, like a made map.

func build_bridge() -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/zombie_bridge.json"))
	var b: Array = d["bounds"]
	_hw = maxf(-float(b[0]), float(b[0]) + float(b[2])); _hh = maxf(-float(b[1]), float(b[1]) + float(b[3])); _bx = _hw; _bz = _hh
	# dusk over the river: low orange sun, warm haze
	_env(Color(0.86, 0.6, 0.42), Color(0.58, 0.56, 0.6), 1.0, Vector3(-18, -70, 0), Color(1.0, 0.7, 0.5), 1.3, Color(0.72, 0.56, 0.46), 0.003)
	for l in root.find_children("*", "DirectionalLight3D", false, false): (l as DirectionalLight3D).directional_shadow_max_distance = 30.0
	var model: Node3D = (load("res://assets/maps/zombie_bridge.gltf") as PackedScene).instantiate()
	nav.add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var solid_ := String(m.name) == "Quarter"
		if solid_: m.create_trimesh_collision()
		else: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for si in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(si) as StandardMaterial3D
			if sm == null or sm.emission_enabled or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			if sm.resource_name.begins_with("water"):
				var wm := sm.duplicate() as StandardMaterial3D; wm.roughness = 0.05; wm.metallic = 0.3; wm.metallic_specular = 0.9
				m.set_surface_override_material(si, wm); continue
			var dm := sm.duplicate() as StandardMaterial3D
			dm.albedo_texture = _grime_tex(); dm.uv1_triplanar = true; dm.uv1_world_triplanar = true; dm.uv1_scale = Vector3.ONE * 0.12
			m.set_surface_override_material(si, dm)
	# the catalogue pieces: lamps / the campfire / burning drums light up (a phone budget, see MapKit)
	MapKit.reset(true)
	for o in d.get("props", []): nav.add_child(MapKit.make(o))
	# keep everyone inside
	var x0 := float(b[0]); var z0 := float(b[1]); var x1 := x0 + float(b[2]); var z1 := z0 + float(b[3])
	solid(x0 - 1, z0 - 1, x1 + 1, z0, 40, -5); solid(x0 - 1, z1, x1 + 1, z1 + 1, 40, -5)
	solid(x0 - 1, z0, x0, z1, 40, -5); solid(x1, z0, x1 + 1, z1, 40, -5)
	Radar.overview = load("res://assets/maps/zombie_bridge_overview.png") if ResourceLoader.exists("res://assets/maps/zombie_bridge_overview.png") else null
	_room_extras(d)          # guard house / pier maintenance room: low-window climb links, room lights
	nav.bake_finished.connect(MapZCity.drop_nav_islands.bind(nav))
	_bake_colliders()
	var p: Array = d["player"]
	var z0s: Array[Vector3] = []
	for s in d["zones"][0]["spawns"]: z0s.append(Vector3(s[0], s[1], s[2]))
	return {"player": Vector3(p[0], p[1], p[2]), "zombie": z0s, "ffa": z0s, "red": z0s, "blue": z0s,
		"bounds": Rect2(x0, z0, float(b[2]), float(b[3])), "zones": d["zones"]}
