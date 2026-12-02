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
	if not body.is_on_floor(): return
	var hv := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if hv.length() < 0.05: return
	var dir := hv.normalized()
	var probe := dir * maxf(hv.length() * delta, 0.08)
	var t := body.global_transform
	var hit := KinematicCollision3D.new()
	if not body.test_move(t, probe, hit): return                # nothing ahead
	if hit.get_normal().y > 0.7: return                         # a slope / the floor itself: the slide handles it
	var room := MAX_STEP                                        # head room, up to one step (the flight above may be low)
	var up := KinematicCollision3D.new()
	if body.test_move(t, Vector3(0.0, MAX_STEP, 0.0), up): room = up.get_travel().y - 0.01
	if room < 0.05: return
	# the tread right past the edge: a ray straight down just beyond the front of the foot (a round capsule landing
	# test catches step corners - 30 cm treads, small soldiers)
	var foot := t.origin + dir * (_radius(body) + 0.06)
	var q := PhysicsRayQueryParameters3D.create(foot + Vector3(0.0, room + 0.02, 0.0), foot - Vector3(0.0, 0.05, 0.0))
	q.exclude = [body.get_rid()]; q.collision_mask = body.collision_mask
	var r := body.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty() or (r["normal"] as Vector3).y < 0.7: return  # nothing flat to stand on
	var rise: float = (r["position"] as Vector3).y - t.origin.y
	if rise < 0.02 or rise > room: return                        # flat ground / higher than one step
	if body.test_move(t.translated(Vector3(0.0, rise + 0.02, 0.0)), probe): return   # a wall even at that height
	body.global_position.y += rise + 0.02
