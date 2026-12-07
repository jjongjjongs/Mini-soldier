class_name JumpLinks
extends Node
## Jumping for bots, the same on every difficulty. Rule, not hand work: once a map's navmesh is in, its open edges are
## scanned for
##   up   - a ledge / crate / platform 0.6 .. 1.25 m higher just past the edge (a real jump reaches 1.6 m)
##   down - a floor 1 .. 4.5 m lower just past the edge, nothing (railing, wall) in the way
## and only the ones that open a new way for someone starting at a spawn are kept (a roof nobody can get onto, a kerb
## you can walk round in two steps: left out). Kept ones become NavigationLink3Ds on layer 2 - only bots plan with
## that layer (zombies climb their own routes) - so a route can go over them; BotPlayer jumps / drops along them.
## The crate stairs up to the roofs (MapPlan._crate_stairs) add theirs directly, crate by crate.

const LAYER := 2
const UP_MIN := 0.6
const UP_MAX := 1.25
const DOWN_MIN := 1.0
const DOWN_MAX := 4.5
const MAX_LINKS := 160
const ENTER_COST := 10.0        # metres: a jump must save more than this much walking to be taken

static func add_link(parent: Node, a: Vector3, b: Vector3, kind: String, via: Array = [], both := false) -> NavigationLink3D:
	var l := NavigationLink3D.new()
	l.start_position = a; l.end_position = b; l.bidirectional = both
	l.navigation_layers = LAYER
	# a jump is never "just as good" as walking: the route only goes over it when it saves a real detour (or is the
	# only way up) - taking one counts as ENTER_COST metres of extra walking
	l.enter_cost = ENTER_COST
	l.set_meta("jump", kind); l.set_meta("via", via)
	parent.add_child(l)
	return l

## called by every bot each frame until it has run once for this map (a node under the scene does the work over a few frames)
static func ensure(from: Node) -> void:
	var sc := from.get_tree().current_scene
	if sc == null or MapBuilder.backdrop or sc.has_node("JumpLinks"): return
	var j := JumpLinks.new(); j.name = "JumpLinks"; sc.add_child(j)

var done := false
var count := {"up": 0, "down": 0}

func _ready() -> void:
	_build()

func _edges(nm: NavigationMesh, xf: Transform3D) -> Array:
	var cnt := {}; var vs := nm.get_vertices()
	for i in nm.get_polygon_count():
		var poly := nm.get_polygon(i)
		for j in poly.size():
			var a := poly[j]; var b := poly[(j + 1) % poly.size()]
			var k := Vector2i(mini(a, b), maxi(a, b)); cnt[k] = int(cnt.get(k, 0)) + 1
	var out := []
	for k in cnt:
		if cnt[k] == 1: out.append([xf * vs[k.x], xf * vs[k.y]])
	return out

func _build() -> void:
	var world := get_viewport().world_3d
	var map: RID = world.navigation_map
	while NavigationServer3D.map_get_iteration_id(map) == 0: await get_tree().physics_frame
	await get_tree().physics_frame
	var t0 := Time.get_ticks_msec(); var work := 0
	var space := world.direct_space_state
	var regions := get_tree().current_scene.find_children("*", "NavigationRegion3D", true, false)
	var edges := []
	for r in regions:
		if (r as NavigationRegion3D).navigation_mesh: edges += _edges((r as NavigationRegion3D).navigation_mesh, (r as NavigationRegion3D).global_transform)
	var holder: Node = regions[0] if not regions.is_empty() else self
	# 1. candidates along every open edge, one per metre
	var cands := []
	var n := 0
	for e in edges:
		n += 1
		if n % 150 == 0: await get_tree().physics_frame
		var a: Vector3 = e[0]; var b: Vector3 = e[1]
		var d := b - a; d.y = 0.0
		var L := d.length()
		if L < 0.01: continue
		var out := Vector3(d.z, 0, -d.x) / L
		for s in range(0, int(L) + 1):
			var p := a.lerp(b, clampf((s + 0.5) / maxf(L, 1.0), 0.0, 1.0))
			for sgn in [1.0, -1.0]:
				var o: Vector3 = out * sgn
				var back := p - o * 0.4
				if NavigationServer3D.map_get_closest_point(map, back).distance_to(back) > 0.3: continue    # o points off the mesh
				var c := _probe(space, map, p, o)
				if not c.is_empty(): cands.append(c)
	cands = _thin(cands, 1.5)
	# 2. keep what opens a new way from a spawn; chains (crate -> crate -> roof) by going again with the new links
	var starts: Array = []
	var src: Array = BotPlayer.roam_pts.duplicate()
	for c in get_tree().get_nodes_in_group("combatant"): if c is Node3D: src.append((c as Node3D).global_position)
	for q in src:                                           # a handful, spread out
		var far := true
		for s in starts: if (s as Vector3).distance_to(q) < 10.0: far = false; break
		if far and starts.size() < 8: starts.append(q)
	if starts.is_empty(): starts.append(Vector3.ZERO)
	var kept := []
	var rej := {"unreach": 0, "walk": 0, "trap": 0}
	for it in 4:
		var added := 0
		var seen := 0
		for c in cands:
			if kept.size() >= MAX_LINKS: break
			seen += 1
			if seen % 25 == 0: await get_tree().physics_frame
			if c in kept: continue
			if not _reachable(map, starts, c["a"]): rej["unreach"] += 1; continue
			var direct := _plen(map, c["a"], c["b"])
			if direct < ENTER_COST + 4.0: rej["walk"] += 1; continue        # a fine walking way already: no jump here
			if c["kind"] == "down" and not _back(map, starts, c["b"]): rej["trap"] += 1; continue   # down into a pit with no way back up
			if _near_kept(kept, c): continue
			add_link(holder, c["a"], c["b"], c["kind"])
			kept.append(c); added += 1; count[c["kind"]] += 1
			if added % 8 == 0: await get_tree().physics_frame
		await get_tree().physics_frame; await get_tree().physics_frame
		if added == 0: break
	done = true
	print("JUMP LINKS up %d down %d (of %d candidates, %d edges, %d regions) in %.1f s %s" % [count["up"], count["down"], cands.size(), edges.size(), regions.size(), (Time.get_ticks_msec() - t0) / 1000.0, rej])
	if OS.has_environment("JLDBG"): print("   starts ", starts, " cands ", cands.slice(0, 12).map(func(c): return [c["kind"], (c["a"] as Vector3).snapped(Vector3.ONE * 0.1), (c["b"] as Vector3).snapped(Vector3.ONE * 0.1)]))

## what is just past the edge point p in direction o (flat): a ledge to jump onto, a drop to take, or nothing
func _probe(space: PhysicsDirectSpaceState3D, map: RID, p: Vector3, o: Vector3) -> Dictionary:
	var over := p + o * 0.9
	var q := PhysicsRayQueryParameters3D.create(over + Vector3(0, UP_MAX + 1.0, 0), over - Vector3(0, DOWN_MAX + 0.5, 0)); q.collision_mask = 1
	var h := space.intersect_ray(q)
	if h.is_empty() or (h["normal"] as Vector3).y < 0.7: return {}
	var land: Vector3 = h["position"]
	var dy := land.y - p.y
	var on := land + o * 0.4
	if NavigationServer3D.map_get_closest_point(map, on).distance_to(on) > 0.6: return {}   # not somewhere you can stand and go on
	# the whole landing (and for a drop the whole fall) must be that one floor: no awning / sill / crate edge on the way
	var side := Vector3(-o.z, 0, o.x)
	for f in ([0.6, 0.9, 1.25] if dy > 0.0 else [0.45, 0.9, 1.35]):
		for l in [-0.3, 0.0, 0.3]:
			var c: Vector3 = p + o * f + side * l
			var cq := PhysicsRayQueryParameters3D.create(c + Vector3(0, maxf(dy, 0.0) + 1.0, 0), c - Vector3(0, DOWN_MAX + 0.5, 0)); cq.collision_mask = 1
			var ch: Dictionary = space.intersect_ray(cq)
			if ch.is_empty() or absf((ch["position"] as Vector3).y - land.y) > 0.3: return {}
	if dy > UP_MIN and dy < UP_MAX:
		# head room over the ledge (a low ceiling / a window lintel: no)
		var hq := PhysicsRayQueryParameters3D.create(land + Vector3(0, 0.1, 0), land + Vector3(0, 1.7, 0)); hq.collision_mask = 1
		if not space.intersect_ray(hq).is_empty(): return {}
		var bq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.1, 0), p + Vector3(0, UP_MAX + 1.8, 0)); bq.collision_mask = 1
		if not space.intersect_ray(bq).is_empty(): return {}
		return {"a": p, "b": land, "kind": "up"}
	if dy < -DOWN_MIN and dy > -DOWN_MAX:
		var wq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), over + Vector3(0, 1.0, 0)); wq.collision_mask = 1
		if not space.intersect_ray(wq).is_empty(): return {}           # railing / wall at the edge
		var lq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.25, 0), over + Vector3(0, 0.25, 0)); lq.collision_mask = 1
		if not space.intersect_ray(lq).is_empty(): return {}           # a low parapet
		return {"a": p, "b": land, "kind": "down"}
	return {}

func _thin(arr: Array, r: float) -> Array:
	var keep := []
	for x in arr:
		var ok := true
		for k in keep:
			if k["kind"] == x["kind"] and (k["a"] as Vector3).distance_to(x["a"]) < r: ok = false; break
		if ok: keep.append(x)
	return keep

func _near_kept(kept: Array, c: Dictionary) -> bool:
	for k in kept:
		if k["kind"] == c["kind"] and (k["a"] as Vector3).distance_to(c["a"]) < 3.0 and (k["b"] as Vector3).distance_to(c["b"]) < 3.5: return true
	return false

func _plen(map: RID, a: Vector3, b: Vector3) -> float:
	var pth := NavigationServer3D.map_get_path(map, a, b, true, 1 | LAYER)
	if pth.is_empty() or pth[pth.size() - 1].distance_to(b) > 0.8: return INF
	var L := 0.0
	for i in range(1, pth.size()): L += pth[i - 1].distance_to(pth[i])
	return L

func _reachable(map: RID, starts: Array, p: Vector3) -> bool:
	for s in starts:
		var pth := NavigationServer3D.map_get_path(map, s, p, true, 1 | LAYER)
		if not pth.is_empty() and pth[pth.size() - 1].distance_to(p) < 0.8: return true
	return false

## from p, can one walk (or take links already made) back to a spawn?
func _back(map: RID, starts: Array, p: Vector3) -> bool:
	for st in starts:
		var t: Vector3 = NavigationServer3D.map_get_closest_point(map, st)
		var pth := NavigationServer3D.map_get_path(map, p, t, true, 1 | LAYER)
		if not pth.is_empty() and pth[pth.size() - 1].distance_to(t) < 0.8: return true
	return false
