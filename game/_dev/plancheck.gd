extends SceneTree
## a remade bomb map: sight lines through the real windows, nav paths into the upper rooms / tunnels, low-window links.
## -- <map id> <spec.json>   spec (plan metres): {"W","H","rays": [[name, x,y,z, x,y,z, clear?]], "goals": [[name, x,y,z]],
##                                                 "pairs": [[name, x,y,z, x,y,z]], "att": [x,y], "def": [x,y]}
var hw := 0.0; var hh := 0.0
func _initialize() -> void: _run()
func P(x: float, y: float, z: float) -> Vector3: return Vector3(x - hw, z, y - hh)
func _len(m: RID, a: Vector3, b: Vector3) -> float:
	var p := NavigationServer3D.map_get_path(m, a, b, true, 3)
	var L := 0.0
	for i in range(1, p.size()): L += p[i - 1].distance_to(p[i])
	return L if p.size() > 1 and p[p.size() - 1].distance_to(b) < 1.5 else -1.0
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var sp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
	hw = float(sp["W"]) * 0.5; hh = float(sp["H"]) * 0.5
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = a[0]; C.team_size = 5
	change_scene_to_file(String(sp.get("scene", "res://BombMode.tscn")))
	for i in 240: await physics_frame
	var sc = current_scene
	if int(sp.get("open_zones", 0)) > 0:                    # survival: drop the area barricades first (wave N)
		for z in sc.find_children("*", "ZoneGates", true, false):
			for wv in range(1, int(sp["open_zones"]) + 1): z.open_for_wave(wv)
		for i in 120: await physics_frame
	var st: PhysicsDirectSpaceState3D = sc.get_world_3d().direct_space_state
	for r in sp.get("rays", []):
		var q := PhysicsRayQueryParameters3D.create(P(r[1], r[2], r[3]), P(r[4], r[5], r[6])); q.collision_mask = 1
		var h: Dictionary = st.intersect_ray(q)
		var hp: Vector3 = h.get("position", Vector3.ZERO)
		print("ray ", r[0], ": ", "clear" if h.is_empty() else "blocked at plan (%.1f, %.1f, %.1f)" % [hp.x + hw, hp.z + hh, hp.y], "  ", "OK" if h.is_empty() == bool(r[7]) else "** WRONG **")
	var m: RID = sc.get_world_3d().navigation_map
	var att := P(sp["att"][0], sp["att"][1], 0); var df := P(sp["def"][0], sp["def"][1], 0)
	for g in sp.get("goals", []):
		var t := P(g[1], g[2], g[3])
		print("walk ", g[0], ": att ", snappedf(_len(m, att, t), 1.0), " m, def ", snappedf(_len(m, df, t), 1.0), " m")
	for g in sp.get("pairs", []):
		print("path ", g[0], ": ", snappedf(_len(m, P(g[1], g[2], g[3]), P(g[4], g[5], g[6])), 0.1), " m")
	quit()
