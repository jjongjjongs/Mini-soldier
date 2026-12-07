class_name Lanes
extends Node
## Routes between the two teams, found from the map itself (no hand work, any map). The shortest walk from one side's
## spawns to the other's is lane 1; then every spot the map analysis knows (cover, chokes, high ground, open ground) is
## tried as a "go by here" point: the walk spawn -> spot -> other spawn. The one that shares least of its way with the
## lanes already found (and is not much longer) is the next lane - until no really different way is left (max 3).
## A lane is a list of waypoints every ~8 m; a bot walks them in order (the navmesh fills in between).

const MAX_LANES := 3
const NEAR := 6.0               # a route point this close to a found lane = "the same way"
const SAME := 0.3               # sharing more than this much of its length with found lanes: not a new lane
const LONGER := 2.0             # at most this much longer than the shortest way

static var lanes: Array = []    # [PackedVector3Array waypoints from `from` to `to`] (last find)
static var sets := {}           # key -> lanes: "team" (red side -> blue side / attackers' side -> defenders'), "A" / "B" (attackers -> site)
static var fwd := {0: 1, 1: -1} # team -> which way along the "team" lanes is toward the enemy
static var version := 0         # +1 each time a set of routes is ready (modes hand them out again)
static var spots: Array = []    # free-for-all roaming: map-analysis spots spread over the whole map

## a mode asks for its routes once the spawns are known: {key: [from, to]}; worked out on the next frames (after the
## navmesh and the map analysis are in) by a node under the scene; until then bots roam the old way
static func request(scene: Node, jobs: Dictionary) -> void:
	sets.clear(); spots.clear()
	var old := scene.get_node_or_null("Lanes")
	if old: old.queue_free(); old.name = "LanesOld"
	var n := Lanes.new(); n.name = "Lanes"; n.set_meta("jobs", jobs); scene.add_child(n)

func _ready() -> void:
	var map: RID = get_viewport().world_3d.navigation_map
	while NavigationServer3D.map_get_iteration_id(map) == 0 or MapIntel.points.is_empty():
		await get_tree().physics_frame
		if not is_inside_tree(): return
	await get_tree().physics_frame
	var pts: Array = MapIntel.points.map(func(q): return q["p"])
	var sp: Array = []
	for p in pts:
		var far := true
		for k in sp: if (k as Vector3).distance_to(p) < 9.0: far = false; break
		if far: sp.append(p)
	spots = sp
	var jobs: Dictionary = get_meta("jobs")
	for key in jobs:
		var j: Array = jobs[key]
		var t0 := Time.get_ticks_msec()
		var found := find(map, j[0], j[1], pts).duplicate()
		sets[key] = found
		version += 1
		print("LANES %s: %d (%s m) in %d ms" % [key, found.size(), ", ".join(found.map(func(w): return str(roundi(_len(w))))), Time.get_ticks_msec() - t0])
		await get_tree().physics_frame

static var _mid_of := {}         # mid point -> the spawns it was made from (for find's second try)
static func mid(a: Array) -> Vector3:
	var s := Vector3.ZERO
	for p in a: s += p
	s /= maxf(a.size(), 1)
	_mid_of[s] = a
	return s

## the spawn nearest the middle of them: where a route starts if the middle itself is no good (spawns far apart:
## the middle can be inside a container stack or off the floor - an imported map - and no route is found at all)
static func _real(p: Vector3) -> Vector3:
	var a: Array = _mid_of.get(p, [])
	var best := p; var bd := INF
	for q in a:
		if (q as Vector3).distance_to(p) < bd: bd = (q as Vector3).distance_to(p); best = q
	return best

## the lane (of `key`) whose route passes closest to p, and how close
static func dist_to(key: String, i: int, p: Vector3) -> float:
	var arr: Array = sets.get(key, [])
	if i < 0 or i >= arr.size(): return INF
	var best := INF
	for q in arr[i]: best = minf(best, Vector2(q.x - p.x, q.z - p.z).length() + absf(q.y - p.y))
	return best

static func _route(map: RID, pts: Array) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in range(1, pts.size()):
		var p := NavigationServer3D.map_get_path(map, pts[i - 1], pts[i], true, 1)
		if p.is_empty() or p[p.size() - 1].distance_to(pts[i]) > 1.5: return PackedVector3Array()
		r.append_array(p)
	return r

static func _len(r: PackedVector3Array) -> float:
	var s := 0.0
	for i in range(1, r.size()): s += r[i - 1].distance_to(r[i])
	return s

## the route as points every `step` m
static func _even(r: PackedVector3Array, step: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if r.is_empty(): return out
	out.append(r[0]); var acc := 0.0
	for i in range(1, r.size()):
		var a := r[i - 1]; var b := r[i]; var L := a.distance_to(b)
		var t := 0.0
		while acc + (L - t) >= step:
			t += step - acc; acc = 0.0
			out.append(a.lerp(b, t / L))
		acc += L - t
	out.append(r[r.size() - 1])
	return out

static func _shared(r: PackedVector3Array, found: Array) -> float:
	var n := 0
	for p in r:
		for f in found:
			var near := false
			for q in f:
				if absf(q.y - p.y) < 2.0 and Vector2(q.x - p.x, q.z - p.z).length() < NEAR: near = true; break
			if near: n += 1; break
	return float(n) / maxf(r.size(), 1)

## which side of the straight from -> to line the route runs on (+ / -), weighted by how far out
static func _side(r: PackedVector3Array, from: Vector3, to: Vector3) -> float:
	var ax := Vector2(to.x - from.x, to.z - from.z).normalized(); var s := 0.0
	for p in r: s += ax.cross(Vector2(p.x - from.x, p.z - from.z))
	return s / maxf(r.size(), 1)

static func find(map: RID, from: Vector3, to: Vector3, spots: Array) -> Array:
	lanes.clear()
	var from0 := from; var to0 := to
	from = NavigationServer3D.map_get_closest_point(map, from); to = NavigationServer3D.map_get_closest_point(map, to)
	var main := _even(_route(map, [from, to]), 2.0)
	if main.size() < 2 and (_mid_of.has(from0) or _mid_of.has(to0)):        # second try: from real spawns
		from = NavigationServer3D.map_get_closest_point(map, _real(from0)); to = NavigationServer3D.map_get_closest_point(map, _real(to0))
		main = _even(_route(map, [from, to]), 2.0)
	if main.size() < 2: return lanes
	var Lmain := from.distance_to(to)
	Lmain = maxf(Lmain, _len(main))
	var found: Array = [main]
	# the "go by here" candidates: spread out, not at either end
	var cands: Array = []
	for s in spots:
		var p: Vector3 = s
		if p.distance_to(from) < 12.0 or p.distance_to(to) < 12.0: continue
		var far := true
		for c in cands: if (c as Vector3).distance_to(p) < 6.0: far = false; break
		if far: cands.append(p)
	var tried := {}
	for k in MAX_LANES - 1:
		var best := PackedVector3Array(); var bs := INF
		for c in cands:
			var r: PackedVector3Array
			if tried.has(c): r = tried[c]
			else:
				r = _even(_route(map, [from, c, to]), 2.0); tried[c] = r
			if r.size() < 2 or _len(r) > Lmain * LONGER: continue
			var sh := _shared(r, found)
			if sh > SAME: continue
			var score := sh + _len(r) / Lmain * 0.25            # least shared, then shortest
			if found.size() == 2 and signf(_side(r, from, to)) == signf(_side(found[1], from, to)): score += 1.0   # 3rd: the other flank
			if score < bs: bs = score; best = r
		if best.is_empty(): break
		found.append(best)
	for f in found: lanes.append(_even(f, 8.0))
	return lanes
