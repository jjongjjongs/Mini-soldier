class_name Lanes
## Routes between the two teams, found from the map itself (no hand work, any map). The shortest walk from one side's
## spawns to the other's is lane 1; then every spot the map analysis knows (cover, chokes, high ground, open ground) is
## tried as a "go by here" point: the walk spawn -> spot -> other spawn. The one that shares least of its way with the
## lanes already found (and is not much longer) is the next lane - until no really different way is left (max 3).
## A lane is a list of waypoints every ~8 m; a bot walks them in order (the navmesh fills in between).

const MAX_LANES := 3
const NEAR := 6.0               # a route point this close to a found lane = "the same way"
const SAME := 0.3               # sharing more than this much of its length with found lanes: not a new lane
const LONGER := 2.0             # at most this much longer than the shortest way

static var lanes: Array = []    # [PackedVector3Array waypoints from `from` to `to`]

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
	from = NavigationServer3D.map_get_closest_point(map, from); to = NavigationServer3D.map_get_closest_point(map, to)
	var main := _even(_route(map, [from, to]), 2.0)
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
