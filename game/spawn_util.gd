class_name SpawnUtil
## spread players round a spawn point without putting anyone inside a wall or under the floor:
## try a few nearby spots, keep one with open air between it and the point and floor under it
## keep only spawn points with floor right under them (a point over a stair well / hole drops you)
static func grounded(world: World3D, pts: Array) -> Array:
	var space := world.direct_space_state
	var ok := []
	for p in pts:
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create((p as Vector3) + Vector3(0, 0.5, 0), (p as Vector3) + Vector3(0, -2.2, 0)))
		if not h.is_empty(): ok.append(p)
	return ok if not ok.is_empty() else pts

## Can a soldier stand at `foot` (a point on a floor)? floor right under it, head room for the whole body, and the
## body touching no wall / pillar. If not, the nearest spot on the same floor (rings up to 4 m) that can, else null.
## The editor snaps every spawn it places with this; a match checks its spawns with it too.
static func stand_spot(space: PhysicsDirectSpaceState3D, foot: Vector3, exclude: Array[RID] = []) -> Variant:
	if _can_stand(space, foot, exclude): return _floor_under(space, foot, exclude)
	for r in [0.5, 1.0, 1.5, 2.0, 3.0, 4.0]:
		var n := int(ceil(TAU * r / 0.6))
		for i in n:
			var a := TAU * i / n
			var q := foot + Vector3(cos(a) * r, 0, sin(a) * r)
			var f = _floor_under(space, q, exclude)
			if f == null or absf((f as Vector3).y - foot.y) > 0.45: continue     # another floor: not this one
			if _can_stand(space, f, exclude): return f
	return null

static func _floor_under(space: PhysicsDirectSpaceState3D, p: Vector3, exclude: Array[RID]) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(0, -0.6, 0)); q.exclude = exclude
	var h := space.intersect_ray(q)
	if h.is_empty() or (h["normal"] as Vector3).y < 0.7: return null
	return h["position"]

static var _cap_shape: CapsuleShape3D
static func _can_stand(space: PhysicsDirectSpaceState3D, foot: Vector3, exclude: Array[RID]) -> bool:
	var f = _floor_under(space, foot, exclude)
	if f == null: return false
	if _cap_shape == null:
		_cap_shape = CapsuleShape3D.new(); _cap_shape.radius = 0.4 * Soldier.WORLD; _cap_shape.height = 2.15 * Soldier.WORLD
	var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = _cap_shape; sq.exclude = exclude; sq.collision_mask = 3
	sq.transform = Transform3D(Basis(), (f as Vector3) + Vector3(0, 1.075 * Soldier.WORLD + 0.06, 0))
	return space.intersect_shape(sq, 1).is_empty()

## a spawn point in the air (above a roof / over a drop / left from an older size of a model) is moved down onto
## the first floor under it; one with nothing under it at all is dropped (unless every point is like that)
static func settle(world: World3D, pts: Array) -> Array:
	var space := world.direct_space_state
	var out := []
	for p in pts:
		var v: Vector3 = p
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(v + Vector3(0, 0.3, 0), v + Vector3(0, -300, 0)))
		if h.is_empty(): continue
		var fy: float = (h["position"] as Vector3).y
		var f = stand_spot(space, Vector3(v.x, fy, v.z))              # and a spot a soldier fits (no wall / low ceiling)
		out.append((f as Vector3) + Vector3(0, 1.0, 0) if f != null else Vector3(v.x, fy + 1.0, v.z))
	return out if not out.is_empty() else pts

## anyone below every floor of the map (tunnels are at -3) has fallen out
const KILL_Y := -12.0

static func near(world: World3D, p: Vector3, others: Array = []) -> Vector3:
	## more players than spawn points: the spawn itself if it is free, else the nearest free spot around it on the same
	## floor that a soldier fits (no wall in the body, head room), not behind a wall, not on anyone (rings out to 5.5 m).
	## (it used to give up after 12 tries close by and put the player right on someone - the two bodies then pushed one
	## of them up onto a roof / the top of the map)
	var space := world.direct_space_state
	var busy := func(q: Vector3) -> bool:
		for o in others:
			if not is_instance_valid(o) or not (o is Node3D): continue
			var op := (o as Node3D).global_position
			if Vector2(op.x - q.x, op.z - q.z).length() < 1.0 and absf(op.y - (q.y - 1.0)) < 1.6: return true
		return false
	var foot := p - Vector3(0, 1.0, 0)
	var f0 = _floor_under(space, foot, [])
	if f0 == null: f0 = foot
	var base: Vector3 = f0
	if not busy.call(p): return p
	for r in [1.0, 1.6, 2.2, 2.8, 3.6, 4.5, 5.5]:
		var n := int(ceil(TAU * r / 0.9))
		var a0 := randf() * TAU
		for i in n:
			var a := a0 + TAU * i / n
			var q := base + Vector3(cos(a) * r, 0, sin(a) * r)
			var wall := PhysicsRayQueryParameters3D.create(base + Vector3(0, 0.4, 0), q + Vector3(0, 0.4, 0))
			if not space.intersect_ray(wall).is_empty(): continue          # not through a wall
			var f = _floor_under(space, q, [])
			if f == null or absf((f as Vector3).y - base.y) > 0.45: continue
			var spot: Vector3 = (f as Vector3) + Vector3(0, 1.0, 0)
			if busy.call(spot) or not _can_stand(space, f, []): continue
			return spot
	return p + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))   # (nowhere at all: at least not exactly on them)
