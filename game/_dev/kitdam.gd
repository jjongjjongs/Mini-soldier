extends SceneTree
## 담장 / enterable hanok in 제작 · 맵: listed under 산사 with a thumbnail, solid in a scene (ray hits the wall, passes through the door)
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	for id in ["dam_wall", "dam_wall_low", "hanok_hall_in", "hanok_house_in"]:
		var inf: Dictionary = MapKit.info(id)
		print(id, " cat ", inf.get("cat"), " name ", inf.get("name"), " thumb ", FileAccess.file_exists("res://assets/mapkit/thumbs/%s.png" % id), " in 산사 list ", MapKit.ids("산사").has(id))
	var r := Node3D.new(); root.add_child(r)
	r.add_child(MapKit.make(["dam_wall", 0.0, 0.0, 0.0, 0.0, 1.0, "", 1]))
	r.add_child(MapKit.make(["hanok_hall_in", 30.0, 0.0, 0.0, 0.0, 1.0, "", 1]))
	for i in 6: await physics_frame
	var st := r.get_world_3d().direct_space_state
	for t in [["wall", Vector3(0, 1.0, -3), Vector3(0, 1.0, 3), true], ["over low part", Vector3(0, 2.4, -3), Vector3(0, 2.4, 3), false],
			["hall door", Vector3(30, 2.0, 9), Vector3(30, 2.0, 0), false], ["hall closed bay", Vector3(36.4, 2.0, 9), Vector3(36.4, 2.0, 0), true]]:
		var h := st.intersect_ray(PhysicsRayQueryParameters3D.create(t[1], t[2]))
		print(t[0], ": ", "hit" if not h.is_empty() else "clear", "  ", "OK" if (not h.is_empty()) == t[3] else "** WRONG **")
	quit()
