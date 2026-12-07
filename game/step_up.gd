class_name StepUp
## Walking up real steps (imported maps, kerbs, crates' edges): a CharacterBody3D has no step-up of its own, so a step
## edge stops it like a wall. Before move_and_slide: if the way ahead is blocked at the feet, lift the body as far as
## the head room allows (a switchback stairwell has the next flight overhead), measure the tread just past the edge
## with a ray (a round capsule would catch the step's corner); if it is a floor no higher than one step and the body
## fits there, it is lifted onto it and the slide carries it forward.
## Going down, floor_snap_length keeps it glued to the steps instead of hopping.

const MAX_STEP := 0.55            # a stair riser is ~0.15-0.25 m (game maps up to ~0.5); a kerb 0.15; more stays a wall
const SNAP := 0.6

static func setup(body: CharacterBody3D) -> void:
	body.floor_snap_length = SNAP
	body.floor_max_angle = deg_to_rad(46.0)
	body.floor_constant_speed = true          # stairs / ramps: the same walking speed going up (no crawl on the slope)

static func _radius(body: CharacterBody3D) -> float:
	if body.has_meta("step_r"): return float(body.get_meta("step_r"))
	var r := 0.35
	for c in body.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is CapsuleShape3D:
			r = ((c as CollisionShape3D).shape as CapsuleShape3D).radius; break
	body.set_meta("step_r", r)
	return r

static func step(body: CharacterBody3D, delta: float) -> void:
	if not _lift(body, delta): _corner(body, delta)

## 모서리 보정: walking almost straight into the end of something (a stair's side, a crate's corner, a door frame),
## the round body catches the edge and stops. If a small sidestep (up to 0.4 m) clears the way ahead, it slides
## that way a little each frame, so it rounds the edge instead of stopping on it.
const CORNER := 0.4
static func _corner(body: CharacterBody3D, delta: float) -> void:
	if not body.is_on_floor(): return
	var hv := Vector3(body.velocity.x, 0.0, body.velocity.z)
	var spd := hv.length()
	if spd < 0.5: return
	var dir := hv / spd
	var probe := dir * maxf(spd * delta, 0.08)
	var t := body.global_transform
	var hit := KinematicCollision3D.new()
	if not body.test_move(t, probe, hit): return
	if hit.get_collider() is CharacterBody3D: return                     # another body (a crowd of zombies): no detours
	var n := hit.get_normal()
	if n.y > 0.7: return
	var nh := Vector3(n.x, 0.0, n.z)
	if nh.length() < 0.1 or nh.normalized().dot(dir) > -0.35: return     # a glancing wall: the slide does it already
	var side := Vector3(-dir.z, 0.0, dir.x)
	var best := 0.0
	for k in [0.08, 0.16, 0.24, 0.32, CORNER]:
		for sg in [1.0, -1.0]:
			var off: Vector3 = side * sg * float(k)
			if body.test_move(t, off): continue                              # no room to step aside
			if body.test_move(t.translated(off), probe * 2.0): continue        # still blocked from there
			best = sg * float(k); break
		if best != 0.0: break
	if best == 0.0: return                                                  # a real wall / a corner of a room
	var step_len := minf(absf(best), spd * delta * 0.8)
	body.global_position += side * signf(best) * step_len

static func _lift(body: CharacterBody3D, delta: float) -> bool:
	if not _grounded(body): return false
	var hv := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if hv.length() < 0.05: return false
	var dir := hv.normalized()
	var probe := dir * maxf(hv.length() * delta, 0.08)
	var t := body.global_transform
	var hit := KinematicCollision3D.new()
	if not body.test_move(t, probe, hit): return false                # nothing ahead
	if hit.get_collider() is CharacterBody3D: return false                # someone else's back, not a step
	var room := MAX_STEP                                        # head room, up to one step (the flight above may be low)
	var up := KinematicCollision3D.new()
	if body.test_move(t, Vector3(0.0, MAX_STEP, 0.0), up): room = up.get_travel().y - 0.01
	if room < 0.05: return false
	# the tread right past the edge: a ray straight down just beyond the front of the foot (a round capsule landing
	# test catches step corners - 30 cm treads, small soldiers)
	var foot := t.origin + dir * (_radius(body) + 0.06)
	var q := PhysicsRayQueryParameters3D.create(foot + Vector3(0.0, room + 0.02, 0.0), foot - Vector3(0.0, 0.05, 0.0))
	q.exclude = [body.get_rid()]; q.collision_mask = body.collision_mask
	var r := body.get_world_3d().direct_space_state.intersect_ray(q)
	var rise := -1.0
	if not r.is_empty() and (r["normal"] as Vector3).y >= 0.7: rise = (r["position"] as Vector3).y - t.origin.y
	if hit.get_normal().y > 0.7:                                       # a slope / the floor itself: the slide handles it -
		# unless the round foot is caught on an edge: a lip, the low side of a stair slope walked onto from the side.
		# Lift onto the surface ahead at once (a small lift each frame only gets pulled back down by the floor snap)
		if rise > 0.04 and rise <= room and not body.test_move(t.translated(Vector3(0.0, rise + 0.03, 0.0)), probe):
			body.global_position.y += rise + 0.03; return true
		for h in [0.08, 0.16]:
			var lip := Vector3(0.0, h, 0.0)
			if body.test_move(t, lip): return false                      # no head room
			if not body.test_move(t.translated(lip), probe):
				body.global_position.y += lip.y; return true
		return false
	if rise < 0.02 or rise > room: return false                        # nothing flat to stand on / flat ground / higher than one step
	if body.test_move(t.translated(Vector3(0.0, rise + 0.02, 0.0)), probe): return false   # a wall even at that height
	body.global_position.y += rise + 0.02
	return true

## on the floor - or resting on a step's edge (the round foot on a corner reads as a steep wall, not a floor)
static func _grounded(body: CharacterBody3D) -> bool:
	if body.is_on_floor(): return true
	if body.velocity.y > 0.5: return false                             # jumping
	for i in body.get_slide_collision_count():
		if body.get_slide_collision(i).get_normal().y > 0.3: return true
	return false
