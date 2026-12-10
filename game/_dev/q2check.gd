extends SceneTree
## quarter remake: sight lines through the real windows, nav paths into the upper rooms / underpass, low-window links.
const HW := 56.0; const HH := 50.0
func _initialize() -> void: _run()
func P(x: float, y: float, z: float) -> Vector3: return Vector3(x - HW, z, y - HH)
func _len(m: RID, a: Vector3, b: Vector3) -> float:
	var p := NavigationServer3D.map_get_path(m, a, b, true, 3)
	var L := 0.0
	for i in range(1, p.size()): L += p[i - 1].distance_to(p[i])
	return L if p.size() > 1 and p[p.size() - 1].distance_to(b) < 1.5 else -1.0
func _run() -> void:
	await process_frame; await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "quarter"; C.team_size = 5
	change_scene_to_file("res://BombMode.tscn")
	for i in 240: await physics_frame
	var sc = current_scene
	var sp: PhysicsDirectSpaceState3D = sc.get_world_3d().direct_space_state
	var rays := [["apt 2F -> square", P(44.5, 44.2, 5.0), P(58, 46, 1.2), true], ["apt 2F -> A site", P(35.5, 34, 5.0), P(24, 28, 1.2), true],
		["apt 2F wall beside window", P(35.5, 34.5, 5.0), P(30, 42, 1.2), false],
		["market 2F -> B site", P(83, 39.5, 5.0), P(90, 28, 1.2), true], ["market 2F -> square", P(67.5, 49.2, 5.0), P(56, 48, 1.2), true],
		["watch 2F -> well yard", P(53.7, 22.8, 5.2), P(52, 34, 1.2), true], ["watch 2F -> top mid", P(56.8, 17.5, 5.2), P(64, 18, 1.2), true],
		["apt low window", P(38.5, 52.5, 1.6), P(38.5, 56, 1.6), true], ["apt low window sill", P(38.5, 52.5, 0.5), P(38.5, 56, 0.5), false],
		["market low window", P(90.5, 54, 1.6), P(94, 54, 1.6), true],
		["apt 1F window", P(42.7, 33.5, 1.6), P(42.7, 30, 1.6), true], ["apt door", P(40, 33.5, 1.2), P(40, 30, 1.2), true],
		["apt floor between storeys", P(41, 44, 2.5), P(41, 44, 4.0), false]]
	for r in rays:
		var q := PhysicsRayQueryParameters3D.create(r[1], r[2]); q.collision_mask = 1
		var h: Dictionary = sp.intersect_ray(q)
		print("ray ", r[0], ": ", "clear" if h.is_empty() else "blocked at %s" % str((h.position as Vector3).snapped(Vector3.ONE * 0.1)), "  ", "OK" if h.is_empty() == r[3] else "** WRONG **")
	var m: RID = sc.get_world_3d().navigation_map
	var att := P(58, 92, 0); var df := P(58, 6, 0)
	var goals := [["apt 2F", P(40, 46, 3.4)], ["apt 2F corner room", P(35.5, 34, 3.4)], ["market gallery", P(75, 50, 3.4)], ["market north room", P(83, 42, 3.4)],
		["market hall", P(75, 59, 0)], ["watch 2F", P(52, 19, 3.4)], ["underpass", P(60, 37.5, -3)], ["site A", P(21, 27.5, 0)], ["site B", P(91, 29.5, 0)],
		["A raised corner", P(31, 19, 1.2)], ["B raised corner", P(81, 21, 1.2)]]
	for g in goals:
		print("walk ", g[0], ": att ", snappedf(_len(m, att, g[1]), 1.0), " m, def ", snappedf(_len(m, df, g[1]), 1.0), " m")
	print("low window apt: lane -> room ", snappedf(_len(m, P(38.5, 56, 0), P(38.5, 51.5, 0)), 0.1), " m (straight 4.5)")
	print("low window market: B long -> nook ", snappedf(_len(m, P(94, 54, 0), P(89.5, 54, 0)), 0.1), " m (straight 4.5)")
	print("underpass: well yard -> bent lane ", snappedf(_len(m, P(47.5, 27, 0), P(71.5, 27, 0)), 1.0), " m")
	print("A <-> B ", snappedf(_len(m, P(21, 27.5, 0), P(91, 29.5, 0)), 1.0), " m")
	quit()
