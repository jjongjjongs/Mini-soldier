class_name StepUp
## Walking up real steps (imported maps, kerbs, crates' edges): a CharacterBody3D has no step-up of its own, so a step
## edge stops it like a wall. Before move_and_slide: if the way ahead is blocked at the feet but free one step higher,
## and there is a floor to stand on there, lift the body onto it (the slide then carries it forward).
## Going down, floor_snap_length keeps it glued to the steps instead of hopping.

const MAX_STEP := 0.45            # a stair riser is ~0.15-0.25 m; a kerb 0.15; more than this stays a wall
const SNAP := 0.5

static func setup(body: CharacterBody3D) -> void:
	body.floor_snap_length = SNAP
	body.floor_max_angle = deg_to_rad(46.0)

static func step(body: CharacterBody3D, delta: float) -> void:
	if not body.is_on_floor(): return
	var h := Vector3(body.velocity.x, 0.0, body.velocity.z) * delta
	if h.length() < 0.002: return
	h = h.normalized() * maxf(h.length(), 0.08)                 # look a little ahead (slow walks still find the edge)
	var t := body.global_transform
	var hit := KinematicCollision3D.new()
	if not body.test_move(t, h, hit): return                    # nothing ahead
	if hit.get_normal().y > 0.7: return                         # a slope / the floor itself: the slide handles it
	var up := Vector3(0.0, MAX_STEP, 0.0)
	if body.test_move(t, up): return                            # no head room
	var t2 := t.translated(up)
	if body.test_move(t2, h): return                            # still blocked up there: a wall, not a step
	var t3 := t2.translated(h)
	var land := KinematicCollision3D.new()
	if not body.test_move(t3, Vector3(0.0, -MAX_STEP - 0.05, 0.0), land): return
	if land.get_normal().y < 0.7: return                        # nothing flat to stand on
	var rise := MAX_STEP - land.get_travel().length()
	if rise < 0.01 or rise > MAX_STEP: return
	body.global_position.y += rise + 0.01
