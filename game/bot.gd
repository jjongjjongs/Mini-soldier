class_name BotPlayer
extends CharacterBody3D
## M-A AI combatant (AIHuman model, simplified): find nearest living opponent ->
## path into combat range -> fire bursts with reaction delay + inaccuracy.
## Damageable like any combatant via hit(); dies and is respawned by the mode.

signal died(attacker)

const SPEED := 3.6
const GRAVITY := 20.0
const COMBAT_DIST := 18.0   # start shooting within this
const MIN_DIST := 6.0       # back off if closer
# reaction / aim spread / damage share / tactics come from Difficulty (출격 준비)
const HEAD_AIM := 0.25      # elite: share of shots aimed at the head
const BURST_MIN := 3
const BURST_MAX := 6
const BURST_COOL := 0.9
const KNIFE_IN := 2.6       # pull the knife when the target is this close
const KNIFE_OUT := 4.2      # back to the gun beyond this
# engagement range per primary [combat, min]: shotgun bots rush, snipers keep away
const RANGE := {"shotgun": [9.0, 2.0], "mp5": [12.0, 3.0], "smg": [11.0, 3.0], "sniper": [30.0, 12.0], "dmr": [24.0, 8.0], "rpk": [20.0, 6.0]}
const MAX_HP := 100.0

const INVULN := 2.0

var hp := MAX_HP
var alive := true
var invuln_t := 0.0
var team := -1   # -1 = FFA; 0/1 = teams
var kills := 0
var bot_name := "BOT"
var net_id := 0                     # LAN PvP: the host's AI id (its shots / state go to the other phones)
var tint := Color(0.80, 0.32, 0.30)

var _agent: NavigationAgent3D
var _muzzle: Node3D
var _soldier: Soldier
var _warmup := 0.6
var _target: Node3D
var _retarget_cd := 0.0
var _burst := 0
var _burst_n := 0          # shots so far in this burst (recoil climb)
var _shot_cd := 0.0
var _burst_cd := 0.0
var loadout := ["m4", "pistol", "knife"]
var wid := "m4"
var _ammo := {}
var _reload_t := 0.0
var _swap_t := 0.0
var rusher := false
var last_shot_t := -99.0     # radar: enemies show briefly after they fire
# objective play (bomb defusal): the mode sets these
var frozen := false            # round prep: can't move or shoot
var busy := false              # planting / defusing: stand still
var objective := Vector3.INF   # where to go when not fighting
var obj_route := PackedVector3Array()   # optional: walk these first (in order), then to the objective
var post_look := Vector3.INF            # at the objective: face this (the way enemies come); INF = the most open way
var post_looks: Array = []              # at the objective: the ways in to watch in turn (Vector3 points; empty = post_look only)
var alert_look := Vector3.INF           # a noise from there: look that way first while alert_t > 0
var alert_t := 0.0
var _obj_i := 0
var hold_i := -1                # wait at this point of the route until `route_go` (the team goes in together)
var route_go := true
var holding := false
func set_route(r: PackedVector3Array, hold := -1) -> void:
	obj_route = r; _obj_i = 0; hold_i = hold; route_go = hold < 0; holding = false
	var nd := INF                                              # pick it up where we are (a re-assignment mid-way)
	for i in r.size():
		var d := r[i].distance_to(global_position)
		if d < nd: nd = d; _obj_i = i
var engage_range := 0.0        # > 0: only chase enemies this close or in sight        # some bots close in for the knife when a target is near
# grenades: lob one at a mid-range target (more likely when it's behind cover)
const NADE_MIN := 7.0
const NADE_MAX_D := 22.0
const NADE_SPREAD := 1.4      # landing error (m)
var nades := 2
var _nade_cd := randf_range(8.0, 14.0)
var _windup_t := -1.0
var _nade_to := Vector3.ZERO

# ---- difficulty (per bot: "" = the level picked in 출격 준비; set for bot-vs-bot tests)
var diff := ""
func D(key: String) -> float:
	return float(Difficulty.L.get(diff if diff != "" else Controls.bot_diff, Difficulty.L["reg"])[key])

# ---- perception: bots only know what they see, hear, remember or are told (no wallhack)
const FOV_COS := -0.17          # 200 degree view cone (cos 100)
const SIGHT := 70.0
const AWARE := 7.0              # this close you are noticed from any direction
static var roam_pts: Array = [] # points spread over the map (the mode sets them: FFA spawns)
var _mem := {}                  # instance id -> {n, pos, t, vis}
var _perc_cd := 0.0
var _goal := Vector3.INF        # where we are walking when not fighting
var _goal_mem := -1             # the memory entry the goal investigates (-1 = roaming)
var _via := Vector3.INF         # flank detour on the way to the goal

static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

## a gunshot / loud noise at `at` made by `src`: every bot in earshot remembers roughly where
static func noise(at: Vector3, src: Node, kind := "shot") -> void:
	if src == null or not src.is_inside_tree(): return
	for b in src.get_tree().get_nodes_in_group("bots"):
		(b as BotPlayer)._hear(at, src, kind)

func _hear(at: Vector3, src: Node, kind: String) -> void:
	if not alive or src == self or not _alive_of(src): return
	if team != -1 and "team" in src and src.team == team: return
	var r := D("hear_shot") if kind == "shot" else D("hear_step")
	var d := global_position.distance_to(at)
	if r <= 0.0 or d > r: return
	var err := 1.0 + d * 0.12
	_remember(src, at + Vector3(randf_range(-err, err), 0, randf_range(-err, err)), false)

func _remember(n: Node, pos: Vector3, vis: bool) -> void:
	var k := n.get_instance_id()
	var e: Dictionary = _mem.get(k, {})
	if not vis and e.get("vis", false): return       # a sound never overrides a sighting this tick
	_mem[k] = {"n": n, "pos": pos, "t": _now(), "vis": vis}

func _enemy(c: Node) -> bool:
	if c == self or not _alive_of(c): return false
	return not (team != -1 and "team" in c and c.team == team)

## 섬광탄: no sightings and no aimed fire for `s` seconds; what it saw is blurred (it keeps the last spot)
var _blind_t := 0.0
func blind(s: float) -> void:
	_blind_t = maxf(_blind_t, s)
	for e in _mem.values(): e["vis"] = false
	_target = null

func _sees(c: Node3D) -> bool:
	if _blind_t > 0.0: return false
	var from := global_position + Vector3(0, 1.6 * Soldier.WORLD, 0)
	if Grenade.smoke_blocks(from, c.global_position + Vector3(0, 1.0, 0)): return false
	var q := PhysicsRayQueryParameters3D.create(from, c.global_position + Vector3(0, _aim_h(c) + 0.25 * _aim_h(c) / 1.1, 0))
	q.exclude = [get_rid()]; q.collision_mask = 1   # (see / shoot through chain-link fences)
	var h := Allies.ray(get_world_3d().direct_space_state, q, self)   # (its own teammates don't hide an enemy)
	return h.is_empty() or h.collider == c

func _perceive() -> void:
	var now := _now()
	for k in _mem.keys():
		var e: Dictionary = _mem[k]
		e["vis"] = false
		if now - float(e["t"]) > D("memory") or not _alive_of(e["n"]): _mem.erase(k)
	var fwd := -global_transform.basis.z
	var step_r := D("hear_step")
	for c in get_tree().get_nodes_in_group("combatant"):
		if not _enemy(c): continue
		var n3 := c as Node3D
		var to := n3.global_position - global_position
		var d := to.length()
		if d > SIGHT: continue
		var flat := Vector3(to.x, 0, to.z).normalized()
		if (d < AWARE or fwd.dot(flat) > FOV_COS) and _sees(n3):
			_remember(c, n3.global_position, true)
			_share(c, n3.global_position)
		elif step_r > 0.0 and d < step_r and "velocity" in c and Vector2(c.velocity.x, c.velocity.z).length() > 4.2:
			_hear(n3.global_position, c, "step")               # running footsteps

func _share(c: Node, pos: Vector3) -> void:
	var mode := D("share")
	if mode <= 0.0 or team == -1: return
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or b.team != team or not b.alive: continue
		if mode < 2.0 and (b as Node3D).global_position.distance_to(global_position) > 25.0: continue
		(b as BotPlayer)._remember(c, pos, false)

## target = the nearest enemy we can see right now
func _pick_target() -> Node3D:
	var best: Node3D = null; var bd := 1e9
	for e in _mem.values():
		if not e["vis"]: continue
		var d := global_position.distance_to((e["n"] as Node3D).global_position)
		if d < bd: bd = d; best = e["n"]
	return best

## nothing in sight: go where we last saw / heard someone, else roam the map
var _unreach_t := 0.0
## a walkable way from here to p (or to right next to it)
func _can_reach(p: Vector3) -> bool:
	var map := get_world_3d().navigation_map
	var t := NavigationServer3D.map_get_closest_point(map, p)
	var pth := NavigationServer3D.map_get_path(map, global_position, t, true, _agent.navigation_layers)
	return not pth.is_empty() and pth[pth.size() - 1].distance_to(t) < 1.0
var _bad: Array = []            # [spot, msec]: goals it found it cannot get to from where it is (for 25 s)
func _is_bad(p: Vector3) -> bool:
	var now := Time.get_ticks_msec()
	for e in _bad:
		if now - int(e[1]) < 25000 and (e[0] as Vector3).distance_to(p) < 2.5: return true
	return false
## how far apart in height a spot and this bot are, both measured on the navmesh (its points float ~0.3-0.5 m over
## the floor, so a foot height against a navmesh point reads as a step that is not there)
func _level_gap(p: Vector3) -> float:
	var map := get_world_3d().navigation_map
	return absf(NavigationServer3D.map_get_closest_point(map, p).y - NavigationServer3D.map_get_closest_point(map, global_position + Vector3(0, 0.3, 0)).y)

func _wander(delta: float) -> void:
	if wid == "knife" and _swap_t <= 0.0: _equip(loadout[0])      # fight over: gun back out
	# quiet moment: careful bots top up the magazine now (and put the main gun back)
	if D("cover") >= 3.0 and _reload_t <= 0.0:
		if wid != loadout[0] and wid != "knife": _equip(loadout[0])
		elif float(_ammo.get(wid, 0)) / float(Weapons.get_w(wid)["mag"]) < D("hide_ammo"): _reload_t = float(Weapons.get_w(wid)["reload"])
	if _reload_t > 0.0:
		_reload_t -= delta
		if _reload_t <= 0.0: _ammo[wid] = int(Weapons.get_w(wid)["mag"])
	# the routes have just been worked out: take one and drop the old-style roam goal
	if team != -1 and route_i < 0 and Lanes.sets.has("team"):
		_pick_lane()
		if _goal_mem == -1: _goal = Vector3.INF; _via = Vector3.INF
	# chase what we know - but a far-off fight in another lane does not pull us out of ours
	var latest := -1; var lt := -1.0
	for k in _mem.keys():
		var mp: Vector3 = _mem[k]["pos"]
		var near := mp.distance_to(global_position) < 22.0 or roam_pts.is_empty() or \
			(Lanes.dist_to("team", route_i, mp) < 14.0 if route_i >= 0 else _lane_of(mp) == lane)
		if near and float(_mem[k]["t"]) > lt: lt = float(_mem[k]["t"]); latest = k
	if latest != -1 and latest != _goal_mem:
		_goal_mem = latest; _goal = _mem[latest]["pos"]; _via = Vector3.INF
		if randf() < D("flank") and global_position.distance_to(_goal) > 14.0: _via = _flank_point(_goal)
	elif latest == -1 and _goal_mem != -1:
		_goal_mem = -1; _goal = Vector3.INF
	if _goal == Vector3.INF:
		_goal = _roam_point(); _via = Vector3.INF
	var dest := _via if _via != Vector3.INF else _goal
	var tf := dest - global_position; tf.y = 0.0
	if tf.length() < 2.0 and (_level_gap(dest) < 0.3 or (_agent.is_navigation_finished() and not _agent.is_target_reachable())):    # (on the right floor too: not under the landing)
		if _via != Vector3.INF: _via = Vector3.INF
		else:
			if _goal_mem != -1: _mem.erase(_goal_mem)   # nobody here any more
			_goal_mem = -1; _goal = Vector3.INF
		velocity.x = 0.0; velocity.z = 0.0
		return
	_move_to(dest, tf)
	# its path ends here but the spot is still far (on a roof / a shelf top the navmesh cannot reach - imported maps):
	# give it up for another one, instead of pacing back and forth under it
	if not _agent.is_target_reachable() and (_agent.is_navigation_finished() or global_position.distance_to(_agent.get_final_position()) < 2.5):
		_unreach_t += delta
		if _unreach_t > 0.6:
			_unreach_t = 0.0
			_bad.append([dest, Time.get_ticks_msec()])
			if _bad.size() > 24: _bad.pop_front()
			if _via != Vector3.INF: _via = Vector3.INF
			else:
				if _goal_mem != -1: _mem.erase(_goal_mem)
				_goal_mem = -1; _goal = Vector3.INF
			velocity.x = 0.0; velocity.z = 0.0
			return
	else: _unreach_t = 0.0
	_unstick(delta, dest)
	var mv := Vector3(velocity.x, 0, velocity.z)
	if mv.length() > 0.1: look_at(global_position + mv, Vector3.UP)
	_watch_spots(delta)

## learnt (MapMemory, 정규 and up): walking past a spot people often shoot from - look that way (so someone there is
## seen sooner), and now and then lob a grenade onto it (keeping one for fights)
var _watch_cd := 0.0
var _watch_at := Vector3.INF
var _spot_nade_cd := randf_range(6.0, 12.0)
func _watch_spots(delta: float) -> void:
	if not MapMemory.active(_diff_id()) or MapMemory.hot.is_empty(): return
	_watch_cd -= delta; _spot_nade_cd -= delta
	if _watch_cd <= 0.0:
		_watch_cd = 0.5; _watch_at = Vector3.INF
		var sp := MapMemory.spot_near(global_position, 40.0)
		if sp != Vector3.INF:
			var eye := global_position + Vector3(0, 1.4, 0)
			var q := PhysicsRayQueryParameters3D.create(eye, sp + Vector3(0, 1.2, 0)); q.collision_mask = 1; q.exclude = [get_rid()]
			if get_world_3d().direct_space_state.intersect_ray(q).is_empty(): _watch_at = sp
	if _watch_at != Vector3.INF:
		var to := _watch_at - global_position; to.y = 0.0
		if to.length() > 1.0: look_at(global_position + to, Vector3.UP)
		var d := to.length()
		if _spot_nade_cd <= 0.0 and nades >= 2 and d >= NADE_MIN and d <= 24.0:
			_spot_nade_cd = randf_range(18.0, 30.0)
			if randf() < 0.35:
				_nade_to = _watch_at + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0))
				_throw_nade()

func _diff_id() -> String:
	return diff if diff != "" else Controls.bot_diff

# lanes: each life the bot takes one band of the map (north / middle / south) and pushes along it
var lane := 0                   # -1 north, 0 middle, 1 south
var _push := 1.0                # +1 / -1: the x direction toward the enemy side (teams)
func _lane_of(p: Vector3) -> int:
	var b := _lane_band()
	return -1 if p.z < -b else (1 if p.z > b else 0)
func _lane_band() -> float:
	var zmin := 1e9; var zmax := -1e9
	for q in roam_pts: zmin = minf(zmin, q.z); zmax = maxf(zmax, q.z)
	return maxf((zmax - zmin) / 6.0, 4.0)
## lanes (Lanes, found from the map): each life a bot takes the team's route with the fewest teammates on it and walks
## it toward the enemy side, back again at the far end. (Old way, while the routes are not worked out yet / none:
## a band of the map, north / middle / south.)
var route_i := -1               # which of Lanes.sets["team"]
const LANE_ENGAGE := 26.0       # on a route: enemies closer than this are fought wherever they are
var _rdir := 1                  # +1 / -1 along it: toward the enemy (flips at the ends)
func _pick_lane() -> void:
	var r := randf()
	lane = -1 if r < 0.35 else (1 if r < 0.7 else 0)
	_push = -signf(global_position.x) if absf(global_position.x) > 3.0 else (1.0 if randf() < 0.5 else -1.0)
	route_i = -1
	var ls: Array = Lanes.sets.get("team", [])
	if team == -1 or ls.is_empty(): return
	var use := []; use.resize(ls.size()); use.fill(0)
	for b in get_tree().get_nodes_in_group("bots"):
		if b != self and b.team == team and b.route_i >= 0 and b.route_i < ls.size(): use[b.route_i] += 1
	# learnt (MapMemory, not 신병): a route where people keep killing bots counts as up to two extra teammates on it
	var cost := []; var dmax := 0.0
	var dang := []
	for i in ls.size():
		var dg := MapMemory.route_danger(ls[i]) if MapMemory.active(_diff_id()) else 0.0
		dang.append(dg); dmax = maxf(dmax, dg)
	for i in ls.size(): cost.append(float(use[i]) + (dang[i] / dmax * 2.0 if dmax > 0.0 else 0.0) + randf() * 0.01)
	var best := 0
	for i in ls.size():
		if cost[i] < cost[best]: best = i
	route_i = best; _rdir = int(Lanes.fwd.get(team, 1))

func _roam_point() -> Vector3:
	if team != -1 and route_i < 0 and Lanes.sets.has("team"): _pick_lane()           # (routes just came in)
	if team != -1 and route_i >= 0:
		var wp: PackedVector3Array = (Lanes.sets["team"] as Array)[route_i]
		var near := -1; var nd := INF
		for i in wp.size():
			var d := wp[i].distance_to(global_position)
			if d < nd and not _is_bad(wp[i]): nd = d; near = i
		if near >= 0 and not _can_reach(wp[near]):                                  # (fell off the route's level: a yard below a dock)
			for i in wp.size(): if not _can_reach(wp[i]): _bad.append([wp[i], Time.get_ticks_msec()])
			near = -1; nd = INF
			for i in wp.size():
				var d := wp[i].distance_to(global_position)
				if d < nd and not _is_bad(wp[i]): nd = d; near = i
		if near >= 0:
			if nd > 12.0: return wp[near]                                           # off the route: back onto it
			# the next point along, toward its end (turn round there) - past points it cannot get to from here
			# (dropped down into a yard: the route goes on up on the dock)
			for k in range(2, wp.size() * 2):
				var nx := near + _rdir * k
				if nx < 0 or nx >= wp.size():
					_rdir = -_rdir; continue
				if not _is_bad(wp[nx]): return wp[nx]
		# none of the route can be got to from here: anywhere else it can reach, till it is back on the route
		for tries in 12:
			var src: Array = Lanes.spots if not Lanes.spots.is_empty() else roam_pts
			if src.is_empty(): break
			var p: Vector3 = src[randi() % src.size()]
			if p.distance_to(global_position) > 8.0 and not _is_bad(p) and _can_reach(p): return p
		return global_position
	# free-for-all - or teams on a map where no route was found (an imported map): anywhere on the map it can get to
	var no_routes: bool = Lanes.sets.has("team") and (Lanes.sets["team"] as Array).is_empty()
	if (team == -1 or no_routes) and not Lanes.spots.is_empty():
		for tries in 10:
			var p: Vector3 = Lanes.spots[randi() % Lanes.spots.size()]
			if p.distance_to(global_position) > 15.0 and not _is_bad(p) and (team == -1 or _can_reach(p)): return p
	if roam_pts.is_empty(): return global_position
	var mine: Array = []
	for q in roam_pts:
		if _lane_of(q) == lane: mine.append(q)
	if mine.is_empty(): mine = roam_pts
	if team != -1:
		# next point along the lane toward the enemy side; at the far end turn around
		var best := Vector3.INF; var bd := 1e9
		for q in mine:
			var ahead: float = (q.x - global_position.x) * _push
			if ahead > 4.0 and ahead < bd: bd = ahead; best = q
		if best != Vector3.INF: return best
		_push = -_push
	for tries in 8:
		var p: Vector3 = mine[randi() % mine.size()]
		if p.distance_to(global_position) > 8.0: return p
	return mine[randi() % mine.size()]

# a roam point off to the side of the straight line to the goal, not much longer than going direct
func _flank_point(goal: Vector3) -> Vector3:
	var a := global_position; var line := goal - a; line.y = 0.0
	var L := line.length()
	var cands: Array = []
	for p in roam_pts:
		var q: Vector3 = p
		var off := (q - a); off.y = 0.0
		var t := off.dot(line) / maxf(L * L, 0.01)
		if t < 0.2 or t > 0.85: continue
		var lateral := (off - line * t).length()
		if lateral > 8.0 and a.distance_to(q) + q.distance_to(goal) < L * 1.7: cands.append(q)
	return cands.pick_random() if not cands.is_empty() else Vector3.INF

# ---- combat with cover (map analysis, see MapIntel). Level by difficulty "cover":
#  0 stand / walk and shoot in the open   1 fight from the nearest cover
#  2 + peek out to shoot, duck back to reload or when hurt, fall back when low
#  3 + change spot after taking hits or every few seconds, reload early, fall back toward the team
var _cover := Vector3.INF        # hiding spot (wall between it and the target)
var _peek := Vector3.INF         # one step out of it, with a view of the target
var _cover_t := 0.0
## teammates walk through each other (a tight lane between containers / a door / the spawn: no queue that
## blocks the whole team). Done once a match, both ways, also for bots that join later
var _mates_done := false
func _pass_mates() -> void:
	_mates_done = true
	if team == -1: return
	for o in get_tree().get_nodes_in_group("bots"):
		if o != self and o is PhysicsBody3D and o.get("team") == team:
			add_collision_exception_with(o); (o as PhysicsBody3D).add_collision_exception_with(self)
var _cover_block := 0.0           # s left fighting in the open (its cover spot could not be reached)
var _cover_wait := 0.0
var _cover_last := Vector3.ZERO
var _cover_for: Node = null
var _hits_here := 0
var _retreat_t := 0.0
var _retreated := false
var _strafe := 1.0
var _push_t := 0.0                                 # pushed out of a peek spot to get a line: hold there a while
var fmode := ""                                     # (which fight move ran last: for the tests)
var _hit_t := 99.0
var _steps := Footsteps.new()
var _strafe_t := 0.0

func _fight(delta: float, to: Vector3, dist: float) -> void:
	var lvl := int(D("cover"))
	var los := _los_cached()
	_strafe_t -= delta
	if _strafe_t <= 0.0: _strafe_t = randf_range(0.6, 1.4); _strafe = -_strafe
	# fall back when badly hurt (once a life): toward cover away from the threat / toward the team
	if lvl >= 2 and not _retreated and hp < D("retreat_hp"):
		_retreated = true; _retreat_t = randf_range(4.0, 7.0)
		var back := global_position - to.normalized() * 10.0
		if lvl >= 3 and team != -1:
			var mates := Vector3.ZERO; var n := 0
			for b in get_tree().get_nodes_in_group("bots"):
				if b != self and b.team == team and b.alive: mates += (b as Node3D).global_position; n += 1
			if n > 0: back = mates / n
		var c := MapIntel.cover_from(back, _target.global_position, 12.0)
		_cover = c if c != Vector3.INF else back; _peek = Vector3.INF
	if _retreat_t > 0.0:
		_retreat_t -= delta
		_go(_cover, delta)
		if los: _try_fire(delta)
		return
	if lvl == 0 or MapIntel.points.is_empty():
		_open_fight(delta, to, dist, lvl == 0); return
	# a cover spot it cannot get to (round a container stack, behind a wall the navmesh slips past): fight in the
	# open for a few seconds instead of pressing against it
	if _cover_block > 0.0:
		_cover_block -= delta; _open_fight(delta, to, dist, false); return
	if _cover != Vector3.INF and Vector2(_cover.x - global_position.x, _cover.z - global_position.z).length() > 0.7 \
			and global_position.distance_to(_cover_last) < 2.0 * delta and not los:
		_cover_wait += delta
		if _cover_wait > 1.0:
			_cover_wait = 0.0; _cover_block = 3.0; _cover = Vector3.INF; _peek = Vector3.INF
			_open_fight(delta, to, dist, false); return
	else: _cover_wait = 0.0
	_cover_last = global_position
	# pick / refresh a fighting spot near us with a wall toward the target
	_cover_t += delta
	var stale := _cover == Vector3.INF or _cover_for != _target or (lvl >= 3 and (_hits_here >= 2 or _cover_t > 7.0))
	if stale and (_cover_t > 0.8 or _cover_for != _target):
		_cover_for = _target; _cover_t = 0.0; _hits_here = 0
		_cover = MapIntel.cover_from(global_position, _target.global_position, minf(_combat(), 11.0))
		_peek = _peek_of(_cover) if _cover != Vector3.INF else Vector3.INF
	if _cover == Vector3.INF or _cover.distance_to(_target.global_position) > _combat() + 6.0:
		_open_fight(delta, to, dist, false); return
	# duck behind the wall to reload / when hurt (2+); otherwise stand at the peek spot and shoot
	if lvl >= 3 and Controls.slot_ok(1) and wid == loadout[0] and int(_ammo.get(wid, 0)) <= 0 and dist < 12.0 and _reload_t <= 0.0:
		_equip(loadout[1])                       # empty up close: sidearm is faster than a reload
		return
	var mag := float(_ammo.get(wid, 0)) / float(Weapons.get_w(wid)["mag"])
	var duck := lvl >= 2 and (_reload_t > 0.0 or (hp < D("hide_hp") and _hit_t < 1.2) or (mag < D("hide_ammo") and not los and _reload_t <= 0.0))
	if duck:
		if _reload_t <= 0.0 and mag < 1.0 and (mag < D("hide_ammo") or int(_ammo.get(wid, 0)) <= 0): _reload_t = float(Weapons.get_w(wid)["reload"])
		_go(_cover, delta); fmode = "duck"
		if _reload_t > 0.0:
			_reload_t -= delta
			if _reload_t <= 0.0: _ammo[wid] = int(Weapons.get_w(wid)["mag"])
		return
	var spot := _peek if (lvl >= 2 and _peek != Vector3.INF) else _cover
	if lvl == 1 and not los: spot = global_position          # plain cover user: no view -> push in
	# no shot from the spot: close in - and once pushed out, stay where the shot is (going back to the spot lost the
	# line again, then out, then back: turning on the spot between containers)
	if _push_t > 0.0: _push_t -= delta
	if not los and (global_position.distance_to(spot) < 0.8 or _push_t > 0.0):
		_move_to(_target.global_position, to); fmode = "peek_push"; _push_t = 2.0
	elif los and _push_t > 0.0:
		velocity.x = 0.0; velocity.z = 0.0; fmode = "peek_hold"; _push_t = maxf(_push_t, 1.0)
	else:
		_go(spot, delta); fmode = "peek_go"
	_face_target(delta)
	_try_fire(delta)

func _open_fight(delta: float, to: Vector3, dist: float, walk_and_shoot: bool) -> void:
	if dist > _combat() or not _los_cached():
		_move_to(_target.global_position, to); fmode = "open_in"      # out of range or blocked by walls: path in
	elif dist < _min_d():
		var away := -to.normalized(); fmode = "open_back"
		velocity.x = away.x * _speed(); velocity.z = away.z * _speed()
	elif walk_and_shoot:                           # rookies keep drifting sideways while they shoot
		var side := Vector3(-to.z, 0, to.x).normalized() * _strafe; fmode = "strafe"
		velocity.x = side.x * _speed() * 0.6; velocity.z = side.z * _speed() * 0.6
	else:
		velocity.x = 0.0; velocity.z = 0.0; fmode = "open_hold"
	_face_target(delta)
	_try_fire(delta)

func _go(p: Vector3, _delta: float) -> void:
	var tf := p - global_position; tf.y = 0.0
	if tf.length() < 0.35:
		velocity.x = 0.0; velocity.z = 0.0
		return
	_move_to(p, tf)
	if tf.length() < 1.2:          # last bit: slow down so we stop on the spot
		velocity.x *= 0.6; velocity.z *= 0.6

# turn toward the target no faster than the level's turn rate (a flick takes time)
func _face_target(delta: float = 0.0) -> void:
	if _target == null: return
	var t := _target.global_position - global_position
	if Vector2(t.x, t.z).length() < 0.1: return
	var want := atan2(-t.x, -t.z)
	var diff := wrapf(want - rotation.y, -PI, PI)
	var step := deg_to_rad(D("turn")) * maxf(delta, get_physics_process_delta_time())
	rotation.y += clampf(diff, -step, step)

func _aim_off() -> float:
	if _target == null: return PI
	var t := _target.global_position - global_position
	return absf(wrapf(atan2(-t.x, -t.z) - rotation.y, -PI, PI))

## the side step out of a cover spot that has a clear line to the target
func _peek_of(c: Vector3) -> Vector3:
	if _target == null: return Vector3.INF
	var to := _target.global_position - c; to.y = 0.0; to = to.normalized()
	var side := Vector3(-to.z, 0, to.x)
	var sp := get_world_3d().direct_space_state
	for s in [1.0, -1.0]:
		var p: Vector3 = c + side * s * 1.1
		var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0))
		if not sp.intersect_ray(q).is_empty(): continue
		var r := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5 * Soldier.WORLD, 0), _target.global_position + Vector3(0, 1.3 * Soldier.WORLD, 0))
		r.exclude = [self, _target.get_rid()]
		if sp.intersect_ray(r).is_empty(): return p
	return Vector3.INF

func _ready() -> void:
	add_to_group("bots")
	_pick_lane.call_deferred()
	# never inherit a 'platform' velocity from a body we stood on (e.g. another character that respawned far away)
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	set_collision_mask_value(2, true)   # invisible zone walls (layer 2) stop bodies, not shots
	add_to_group("combatant")
	_soldier = Soldier.new()
	add_child(_soldier); _soldier.scale = Vector3.ONE * Soldier.WORLD
	_soldier.body = Soldier.CLASSES[(net_id - 1) % Soldier.CLASSES.size()] if net_id > 0 else Soldier.CLASSES.pick_random()       # bots wear the five concept characters, any skin
	_soldier.lod = true                                 # light model: up to 11 bots on a phone
	if net_id == 0: _soldier.skin = Profile.skin_mats(Profile.skins_of(_soldier.body).pick_random())
	_soldier.setup(tint)
	loadout = [Weapons.ORDER_PRIMARY.pick_random(), Weapons.ORDER_SECONDARY.pick_random(), "knife"]
	if Controls.lock_primary != "": loadout[0] = Controls.lock_primary     # 스나전 / 저격전
	if Controls.rule == "melee": loadout = ["knife", "knife", "knife"]     # 칼전: knife only
	if Controls.rule != "": nades = 0
	rusher = randf() < (0.6 if loadout[0] in ["shotgun", "mp5"] else 0.25) * D("tactics")
	_refill()
	_equip(loadout[0])
	_muzzle = Node3D.new(); _muzzle.position = Vector3(0.22, 1.3, -0.5) * Soldier.WORLD
	add_child(_muzzle)
	var col := CollisionShape3D.new()
	var cs := CapsuleShape3D.new(); cs.radius = 0.4 * Soldier.WORLD; cs.height = 2.15 * Soldier.WORLD
	StepUp.setup(self)
	col.shape = cs; col.position = Vector3(0, 1.075 * Soldier.WORLD, 0)
	add_child(col)
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.6
	_agent.target_desired_distance = 1.0              # arrive at the spot itself (a big radius ended the path early, then they walked straight into walls)
	_agent.navigation_layers = 1 | JumpLinks.LAYER     # (+ the jump / drop links)
	_agent.link_reached.connect(_on_link)
	add_child(_agent)

func hit(dmg: int, _is_head: bool = false, attacker = null) -> void:
	if not alive or invuln_t > 0.0:
		return
	if attacker != null and team != -1 and "team" in attacker and attacker.team == team:
		return   # no friendly fire
	Radar.contact(attacker, self)
	hp -= dmg
	_hit_t = 0.0; _hits_here += 1
	if attacker != null and attacker is Node3D and _alive_of(attacker):
		_remember(attacker, (attacker as Node3D).global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), false)
		var to := (attacker as Node3D).global_position - global_position
		if Vector2(to.x, to.z).length() > 0.5: look_at(global_position + Vector3(to.x, 0, to.z), Vector3.UP)
	if hp <= 0.0:
		MapMemory.bot_killed(self, attacker)
		alive = false
		_windup_t = -1.0
		if _soldier: _soldier.windup(false); _soldier.set_dead(true)
		for c in get_children():
			if c is CollisionShape3D:
				c.set_deferred("disabled", true)
		visible = false
		Sfx.play_at("die", global_position)
		died.emit(attacker)

func respawn_at(pos: Vector3) -> void:
	alive = true
	invuln_t = INVULN
	hp = MAX_HP
	if _soldier: _soldier.set_dead(false)
	global_position = pos
	velocity = Vector3.ZERO
	visible = true
	_target = null
	_mem.clear(); _goal = Vector3.INF; _goal_mem = -1; _via = Vector3.INF
	_wedge_t = 0.0; _wedge_from = pos; _wedge_left = -1.0; _tries = 0     # (the stuck check starts over from here)
	_pick_lane()
	_cover = Vector3.INF; _peek = Vector3.INF; _cover_for = null; _retreated = false; _retreat_t = 0.0; _hits_here = 0; _push_t = 0.0
	_burst = 0
	_jump = {}
	_warmup = 0.4
	nades = 0 if Controls.rule != "" else 2         # 저격전 / 칼전: no throwables
	_nade_cd = randf_range(8.0, 14.0)
	_refill()
	_equip(loadout[0])
	_windup_t = -1.0
	if _soldier: _soldier.windup(false)
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", false)

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if not _mates_done: _pass_mates()
	if invuln_t > 0.0:
		invuln_t -= delta
		visible = fmod(invuln_t, 0.2) < 0.1
		if invuln_t <= 0.0:
			visible = true
	_warmup = maxf(0.0, _warmup - delta)

	_hit_t += delta
	if _blind_t > 0.0: _blind_t -= delta
	if not MapIntel.ready and not MapIntel.points.is_empty(): MapIntel.finalize(get_world_3d(), global_position)
	_perc_cd -= delta
	if _perc_cd <= 0.0:
		_perc_cd = 0.2 + randf() * 0.05
		_perceive()
	_retarget_cd -= delta
	if _retarget_cd <= 0.0:
		_retarget_cd = D("react")
		_target = _pick_target()

	if frozen or busy:
		velocity.x = 0.0; velocity.z = 0.0
		if not is_on_floor(): velocity.y -= GRAVITY * delta
		move_and_slide()
		if _soldier: _soldier.drive(0.0, false)
		return

	if _engaged():
		var to := _target.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		_face_target(delta)
		_nade_cd -= delta
		if _windup_t >= 0.0:
			# arm cocked back: hold still briefly, then release
			velocity.x = 0.0; velocity.z = 0.0
			_windup_t -= delta
			if _windup_t < 0.0:
				_throw_nade()
		elif _warmup <= 0.0 and nades > 0 and _nade_cd <= 0.0 and dist >= NADE_MIN and dist <= NADE_MAX_D:
			_nade_cd = randf_range(12.0, 20.0)
			var chance := (0.6 if not _has_los() else 0.2) * D("tactics")
			if randf() < chance:
				_nade_to = _target.global_position + Vector3(randf_range(-NADE_SPREAD, NADE_SPREAD), 0, randf_range(-NADE_SPREAD, NADE_SPREAD))
				_windup_t = 0.45
				if _soldier: _soldier.windup(true)
		if _windup_t >= 0.0:
			pass
		elif _warmup <= 0.0:
			_swap_t = maxf(0.0, _swap_t - delta)
			if Controls.rule == "melee":
				_knife_fight(delta, to, dist)
			# close quarters: knife out, rush in and stab; back to the gun when it opens up
			elif wid != "knife" and dist < KNIFE_IN:
				_equip("knife")
			elif wid == "knife" and dist > KNIFE_OUT:
				_equip(loadout[0])
			if wid == "knife":
				if dist > 1.3:
					var dn := to.normalized()
					velocity.x = dn.x * _speed(); velocity.z = dn.z * _speed()
				else:
					velocity.x = 0.0; velocity.z = 0.0
				_try_stab(delta, dist)
			elif rusher and dist < 13.0 and _has_los():
				var dr := to.normalized()           # charge in, firing, then knife
				velocity.x = dr.x * _speed(); velocity.z = dr.z * _speed()
				_try_fire(delta)
			else:
				_fight(delta, to, dist)
		else:
			velocity.x = 0.0; velocity.z = 0.0
	elif objective != Vector3.INF:
		var tf := objective - global_position; tf.y = 0.0
		var dy := _level_gap(objective) if tf.length() < 3.0 else 0.0     # (under / beside a balcony or stair top is not there yet)
		var fin := _agent.is_navigation_finished()
		var cut := fin and not _agent.is_target_reachable()        # (its path ends here: the spot itself cannot be reached)
		if not ((tf.length() < 1.4 and (dy < 0.3 or cut)) or (tf.length() < 3.0 and fin and (dy < 0.3 or cut))):   # (a prop on the spot: close enough)
			var dest := objective
			holding = false
			while _obj_i < obj_route.size() - 2:                  # a given way there (bomb: attackers split over the routes to the site)
				var w: Vector3 = obj_route[_obj_i]
				if Vector2(w.x - global_position.x, w.z - global_position.z).length() < 3.5:
					if _obj_i == hold_i and not route_go: holding = true; break      # at the meeting point: wait for the others
					_obj_i += 1
				else: dest = w; break
			if holding:
				velocity.x = 0.0; velocity.z = 0.0
				var ts := Vector3(objective.x - global_position.x, 0, objective.z - global_position.z)
				if ts.length() > 0.5: rotation.y = rotate_toward(rotation.y, atan2(-ts.x, -ts.z), deg_to_rad(240.0) * delta)   # (eyes on the site)
			else:
				_move_to(dest, Vector3(dest.x - global_position.x, 0, dest.z - global_position.z))
			_unstick(delta)
			var mv := Vector3(velocity.x, 0, velocity.z)
			if mv.length() > 0.1: look_at(global_position + mv, Vector3.UP)
		else:
			velocity.x = 0.0; velocity.z = 0.0
			_face_post(delta)
	else:
		_wander(delta)

	JumpLinks.ensure(self)
	_jump_run(delta)
	if not _ladder_step():
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		StepUp.step(self, delta)
	move_and_slide()
	_steps.update(self, delta)

	if _soldier:
		var hs := Vector2(velocity.x, velocity.z).length()
		_soldier.drive(hs / SPEED, _engaged() and wid != "knife")

# stuck on a corner while walking to the objective: sidestep for a moment
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _side_t := 0.0
var _side_dir := Vector3.ZERO
## wedged while walking somewhere: sidestep; still wedged -> re-plan the path and hop; still wedged after ~5 s
## -> step onto the next point of its path (or the nearest navmesh point), so a bot never stands stuck for long
var _wedge_t := 0.0
var _wedge_from := Vector3.ZERO
var _tries := 0
var _wedge_left := -1.0
static var warps := 0                               # (unstick puts onto its path: counted for the tests)
var _wedge_goal := Vector3.INF
## metres of its current path still to walk (-1: no path)
func _path_left() -> float:
	var path := _agent.get_current_navigation_path()
	var i := _agent.get_current_navigation_path_index()
	if path.is_empty() or i >= path.size(): return -1.0
	var L := global_position.distance_to(path[i])
	for k in range(i + 1, path.size()): L += path[k - 1].distance_to(path[k])
	return L
func _unstick(delta: float, dest := Vector3.INF) -> void:
	_wedge_t += delta
	if _wedge_t > 2.0:                                # progress check over a longer window: closer to where it is going?
		var goal: Vector3 = dest if dest != Vector3.INF else objective
		var gain := 99.0
		var left := _path_left()
		if goal != Vector3.INF: gain = Vector2(goal.x - _wedge_from.x, goal.z - _wedge_from.z).length() - Vector2(goal.x - global_position.x, goal.z - global_position.z).length()
		# along the same path, a detour that first leads away from the goal is still progress (a new path since:
		# the straight measure above stands)
		if left >= 0.0 and _wedge_left >= 0.0 and _wedge_left - left > -1.0 and _wedge_goal == _agent.target_position:
			gain = maxf(gain, _wedge_left - left)
		if goal == Vector3.INF: goal = global_position - transform.basis.z * 3.0
		# stuck = hardly got anywhere in 2 s (pressed into something, or going round in a small circle). A bot that
		# covered metres is not stuck even when the straight line to its goal grew (a new goal, a detour, just respawned)
		var moved := Vector2(global_position.x - _wedge_from.x, global_position.z - _wedge_from.z).length()
		if (moved < 1.2 or (gain < 1.6 and moved < 2.5)) and absf(global_position.y - _wedge_from.y) < 0.8:
			_tries += 1
			if _tries == 1:
				_agent.target_position = global_position; _agent.target_position = goal   # fresh path
				var fd := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z).normalized()
				if is_on_floor() and _ledge_ahead(fd): velocity.y = JUMP_V    # only where there is something to get onto
			elif _tries >= 2:
				var map := get_world_3d().navigation_map
				# a step along its own path (2 m on, past whatever wedges it), else the navmesh toward the goal
				var path := _agent.get_current_navigation_path(); var to := Vector3.INF
				var acc := 0.0; var prev := global_position
				for pp in path:
					acc += prev.distance_to(pp); prev = pp
					if acc >= 2.0: to = pp; break
				if to == Vector3.INF or to.distance_to(global_position) > 4.0 or not _clear_to(to):
					to = NavigationServer3D.map_get_closest_point(map, global_position + (goal - global_position).normalized() * 2.0)
				# never across a wall / a shut door / glass: only a spot it could walk to in a straight line (else it
				# keeps its place, backs off and plans again)
				# (a 2 m jump in front of the player looks like a glitch: in sight it backs off and plans again instead)
				if not _in_view() and _clear_to(to):
					if OS.has_environment("WARPDBG"):
						var mates := get_tree().get_nodes_in_group("bots").filter(func(o): return o != self and o.alive and (o.global_position as Vector3).distance_to(global_position) < 1.5).size()
						print("  WARP from %s to %s goal %s gain %.2f moved %.2f mates<1.5m %d floor %s fight %s" % [global_position.snapped(Vector3.ONE * 0.1), to.snapped(Vector3.ONE * 0.1), goal.snapped(Vector3.ONE * 0.1), gain, global_position.distance_to(_wedge_from), mates, is_on_floor(), _engaged()])
					global_position = to + Vector3(0, 0.3, 0); velocity = Vector3.ZERO; warps += 1
				else:
					_side_dir = (global_position - goal).normalized(); _side_dir.y = 0.0; _side_t = 0.6
					_agent.target_position = global_position; _agent.target_position = goal
				_tries = 0
		else:
			_tries = 0
		_wedge_t = 0.0; _wedge_from = global_position; _wedge_left = _path_left(); _wedge_goal = _agent.target_position
	if _side_t > 0.0:
		_side_t -= delta
		velocity.x = _side_dir.x * _speed(); velocity.z = _side_dir.z * _speed()
		return
	if global_position.distance_to(_last_pos) < 0.6 * delta * _speed():
		_stuck_t += delta
	else:
		_stuck_t = 0.0
	_last_pos = global_position
	# pressing into something low the route did not know about (a crate, a low wall): jump onto it
	if _stuck_t > 0.25 and is_on_floor() and _jump.is_empty():
		var fw := Vector3(velocity.x, 0, velocity.z)
		if fw.length() > 0.1 and _ledge_ahead(fw.normalized()):
			velocity.y = JUMP_V; _stuck_t = 0.0; return
	if _stuck_t > 0.8:
		_stuck_t = 0.0
		var f := Vector3(velocity.x, 0, velocity.z).normalized()
		_side_dir = f.rotated(Vector3.UP, PI * 0.5 * (1.0 if randf() < 0.5 else -1.0))
		_side_t = 0.5

# ---- jumping (every difficulty the same): along the map's jump / drop links (JumpLinks), and onto low things in the way
const JUMP_V := 8.0             # = the player's jump: ~1.6 m
var _jump := {}                 # {pts, i, t, link, from_y}: the points to land on, in order
func _on_link(details: Dictionary) -> void:
	var l = details.get("owner")
	if not (l is NavigationLink3D) or not (l as Node).has_meta("jump"): return
	if not _jump.is_empty() and _jump.get("link") == l: return         # (a re-planned route through the same link: carry on)
	var exit: Vector3 = details.get("link_exit_position", (l as NavigationLink3D).global_position)
	var via: Array = ((l as Node).get_meta("via", []) as Array).duplicate()
	var start: Vector3 = (l as NavigationLink3D).global_transform * (l as NavigationLink3D).start_position
	if exit.distance_to(start) < 0.5: via.reverse()                 # the way back (crate stairs down)
	via.append(exit)
	_jump = {"pts": via, "i": 0, "t": 0.0, "link": l, "from_y": global_position.y}

func _jump_run(delta: float) -> void:
	if _jump.is_empty(): return
	if _engaged() and is_on_floor(): _jump = {}; return               # a fight comes first (the route is planned again after)
	var pts: Array = _jump["pts"]
	var p: Vector3 = pts[_jump["i"]]
	var to := p - global_position
	var flat := Vector2(to.x, to.z)
	_jump["t"] = float(_jump["t"]) + delta
	if is_on_floor() and flat.length() < 0.5 and absf(to.y) < 0.6:
		_jump["i"] = int(_jump["i"]) + 1; _jump["t"] = 0.0
		if int(_jump["i"]) >= pts.size(): _jump = {}
		return
	if float(_jump["t"]) > 2.5 or (is_on_floor() and global_position.y < float(_jump["from_y"]) - 0.6 and to.y > 0.5):
		_jump_failed(); return
	var dir := Vector3(to.x, 0, to.z).normalized()
	var sp := minf(_speed(), maxf(flat.length() * 4.0, 1.2))          # ease in so it lands on the point, not past it
	velocity.x = dir.x * sp; velocity.z = dir.z * sp
	if is_on_floor() and to.y > 0.45 and flat.length() < 1.9: velocity.y = JUMP_V
	if dir.length() > 0.1: look_at(global_position + dir, Vector3.UP)

## didn't make it (in two tries the link is dropped for this match: no bot rubs against that wall again)
func _jump_failed() -> void:
	var l = _jump.get("link")
	_jump = {}
	if l != null and is_instance_valid(l):
		var f := int((l as Node).get_meta("fails", 0)) + 1
		(l as Node).set_meta("fails", f)
		if f >= 2: (l as NavigationLink3D).enabled = false
	var g := _agent.target_position
	_agent.target_position = global_position; _agent.target_position = g        # plan again

## something 0.55 .. 1.25 m high right in front, with room to stand on it: worth a jump
func _ledge_ahead(dir: Vector3) -> bool:
	if dir.length() < 0.1: return false
	var t := global_transform
	var hit := KinematicCollision3D.new()
	if not test_move(t, dir * 0.3, hit) or hit.get_normal().y > 0.7: return false
	var space := get_world_3d().direct_space_state
	var foot := global_position + dir * (StepUp._radius(self) + 0.3)
	var q := PhysicsRayQueryParameters3D.create(foot + Vector3(0, JumpLinks.UP_MAX + 0.15, 0), foot + Vector3(0, 0.3, 0))
	q.exclude = [get_rid()]; q.collision_mask = 1
	var r := space.intersect_ray(q)
	if r.is_empty() or (r["normal"] as Vector3).y < 0.7: return false
	var rise: float = (r["position"] as Vector3).y - global_position.y
	if rise < 0.5 or rise > JumpLinks.UP_MAX: return false
	var up := Vector3(0, rise + 0.1, 0)
	if test_move(t, up): return false                                  # no room above us
	return not test_move(t.translated(up), dir * 0.5)                  # and room on top of it

## standing at its objective (a post, the site, round the bomb): face the way it watches - never a wall. With no given
## direction (or a wall in that way) the most open of 8 directions, checked once a second.
var _post_cd := 0.0
var _post_dir := Vector3.ZERO
var _look_i := 0
var _look_t := 0.0
## how often a waiting bot does things, by difficulty (신병 0.72 ... 엘리트 1.32)
func pace() -> float: return 0.6 + 0.4 * D("tactics")
func _face_post(delta: float) -> void:
	_post_cd -= delta
	alert_t = maxf(0.0, alert_t - delta)
	_look_t -= delta
	if _look_t <= 0.0:                               # on to the next way in
		_look_t = randf_range(3.2, 5.8) / pace()
		_look_i += 1; _post_cd = 0.0
	if _post_cd <= 0.0:
		_post_cd = 1.0
		var space := get_world_3d().direct_space_state
		var eye := global_position + Vector3(0, 1.2, 0)
		var open_len := func(d: Vector3) -> float:
			var q := PhysicsRayQueryParameters3D.create(eye, eye + d * 20.0); q.collision_mask = 1; q.exclude = [get_rid()]
			var h := space.intersect_ray(q)
			return 20.0 if h.is_empty() else eye.distance_to(h["position"])
		_post_dir = Vector3.ZERO
		var cands: Array = []
		if alert_t > 0.0 and alert_look != Vector3.INF: cands.append(alert_look)
		for k in post_looks.size(): cands.append(post_looks[(_look_i + k) % post_looks.size()])
		if post_look != Vector3.INF and post_looks.is_empty(): cands.append(post_look)
		for c in cands:
			var d: Vector3 = (c as Vector3) - global_position; d.y = 0.0
			if d.length() > 0.5 and (open_len.call(d.normalized()) > 3.0 or (alert_t > 0.0 and c == alert_look)):
				_post_dir = d.normalized(); break
		if _post_dir == Vector3.ZERO:
			var best := 0.0
			for i in 8:
				var d := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
				var L: float = open_len.call(d)
				if L > best + 0.5: best = L; _post_dir = d
	if _post_dir != Vector3.ZERO:
		var want := atan2(-_post_dir.x, -_post_dir.z)
		rotation.y = rotate_toward(rotation.y, want, deg_to_rad(260.0 if alert_t > 0.0 else 130.0) * delta)   # (a calm sweep; a noise snaps)

## standing on its objective (not walking there any more)
func at_post() -> bool:
	if objective == Vector3.INF or not alive: return false
	var d := objective - global_position; d.y = 0.0
	return d.length() < 2.0 or (d.length() < 3.2 and _agent.is_navigation_finished())

## where it last HEARD an enemy it cannot see (within `age` seconds); INF = nothing
func heard(age: float) -> Vector3:
	var best := Vector3.INF; var bt := -1.0
	for k in _mem:
		var e: Dictionary = _mem[k]
		if e.get("vis", false) or not is_instance_valid(e["n"]) or not _alive_of(e["n"]): continue
		var t: float = e["t"]
		if _now() - t <= age and t > bt: bt = t; best = e["pos"]
	return best

## fighting (or just hit): leave it alone
func in_fight() -> bool:
	return _engaged() or _hit_t < 2.5

## nothing solid (wall, door leaf, glass) between here and `to` at knee and chest height
## on the player's screen (inside the camera's view, nothing solid between): no sudden moves then
func _in_view() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return false
	var p := global_position + Vector3(0, 1.0, 0)
	if not cam.is_position_in_frustum(p) or cam.global_position.distance_to(p) > 60.0: return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p); q.collision_mask = 1
	var ex: Array[RID] = [get_rid()]
	for c in get_tree().get_nodes_in_group("combatant"): if c is CollisionObject3D: ex.append((c as CollisionObject3D).get_rid())
	q.exclude = ex
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _clear_to(to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid()]
	for c in get_tree().get_nodes_in_group("combatant"): if c is CollisionObject3D: ex.append((c as CollisionObject3D).get_rid())
	for h in [0.4, 1.2]:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, h, 0), to + Vector3(0, h, 0))
		q.collision_mask = 3; q.exclude = ex
		if not space.intersect_ray(q).is_empty(): return false
	return true

# fight the current target? With an objective, ignore far enemies we can't see
func _engaged() -> bool:
	if _target == null or not _alive_of(_target):
		return false
	if objective == Vector3.INF and route_i >= 0:
		# on a route: fight what is close, what is on our way and whoever is shooting us - a far-off enemy seen across
		# the map on another route is not worth leaving ours for (that route's bots deal with it)
		if _hit_t < 2.5 or global_position.distance_to(_target.global_position) <= LANE_ENGAGE: return true
		return Lanes.dist_to("team", route_i, _target.global_position) < 12.0
	if objective == Vector3.INF or engage_range <= 0.0:
		return true
	var d := global_position.distance_to(_target.global_position)
	return d <= engage_range or _los_cached()

func _refill() -> void:
	for id in loadout:
		_ammo[id] = int(Weapons.get_w(id)["mag"])
	_reload_t = 0.0

func _equip(id: String) -> void:
	if _soldier and _soldier.weapon == id: return
	wid = id
	_swap_t = Weapons.SWAP_TIME
	_burst = 0
	if _soldier: _soldier.set_weapon(id)

func _combat() -> float:
	return float(RANGE.get(loadout[0], [COMBAT_DIST, MIN_DIST])[0])

func _min_d() -> float:
	return float(RANGE.get(loadout[0], [COMBAT_DIST, MIN_DIST])[1])

func _speed() -> float:
	return SPEED * float(Weapons.get_w(wid)["speed"]) * (PlayerBody.WADE if not MapKit.waters.is_empty() and MapKit.in_water(global_position) else 1.0)

## on a ladder: climb when the route goes up it (its next point is above), climb down when it goes down; else walk
func _ladder_step() -> bool:
	if Ladder.all.is_empty(): return false
	var la := Ladder.at(global_position)
	if la == null: return false
	var next := _agent.get_next_path_position() if not _agent.is_navigation_finished() else global_position
	var dy := next.y - global_position.y
	var push := 1.0 if dy > 0.6 else (-1.0 if dy < -0.6 and not is_on_floor() else 0.0)
	if push == 0.0 and is_on_floor(): return false
	return Ladder.climb(self, push, Vector3.ZERO)

var _repath_t := 0.0
func _move_to(dest: Vector3, to_flat: Vector3) -> void:
	# Godot re-plans the whole route on EVERY target_position assignment (even the same value): only when it moved
	if dest.distance_squared_to(_agent.target_position) > 0.25 or _agent.is_navigation_finished() and dest.distance_squared_to(global_position) > 4.0 and _repath_t <= 0.0:
		_agent.target_position = dest; _repath_t = 0.5
	_repath_t -= get_physics_process_delta_time()
	var next := _agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0.0
	if dir.length() < 0.15:
		# the path point is right over / under us (the top of a flight, a ledge): head for the one after it - straight
		# at the goal turned it back and forth on the spot - and hop if the point is a step up
		var path := _agent.get_current_navigation_path(); var pi := _agent.get_current_navigation_path_index()
		if pi + 1 < path.size(): dir = path[pi + 1] - global_position; dir.y = 0.0
		if dir.length() < 0.15: dir = to_flat
		if _level_gap(next) > 0.45 and next.y > global_position.y and is_on_floor() and _jump.is_empty() and test_move(global_transform, Vector3(next.x - global_position.x, 0, next.z - global_position.z).limit_length(0.3) + (to_flat.normalized() * 0.3 if to_flat.length() > 0.1 else Vector3.ZERO)): velocity.y = JUMP_V
	if dir.length() > 0.05:
		dir = dir.normalized()
		velocity.x = dir.x * _speed()
		velocity.z = dir.z * _speed()

func _alive_of(n: Node) -> bool:
	return n != null and "alive" in n and n.alive

func _find_nearest() -> Node3D:
	var best: Node3D = null
	var bd := 1e9
	for c in get_tree().get_nodes_in_group("combatant"):
		if c == self or not _alive_of(c):
			continue
		if team != -1 and "team" in c and c.team == team:
			continue   # skip teammates
		var d := global_position.distance_to((c as Node3D).global_position)
		if d < bd:
			bd = d; best = c
	return best

func _throw_nade() -> void:
	if not alive or nades <= 0:
		if _soldier: _soldier.windup(false)
		return
	var origin := global_position + Vector3(0, 1.55 * Soldier.WORLD, 0) + global_transform.basis.x * 0.25
	Grenade.spawn(get_tree().current_scene, origin, Grenade.lob_velocity(origin, _nade_to), self)
	nades -= 1
	if _soldier: _soldier.throw()
	Sfx.play_at("throw", origin)

func _aim_h(n: Node) -> float:
	return float(n.aim_h) if "aim_h" in n else 1.1 * Soldier.WORLD

var _los_t := 0.0
var _los_v := false
func _los_cached() -> bool:
	# LOS checked a few times a second (path-in decision), not every frame
	var now := Time.get_ticks_msec() / 1000.0
	if now - _los_t > 0.25:
		_los_t = now; _los_v = _has_los()
	return _los_v

func _has_los() -> bool:
	if _target == null or _blind_t > 0.0:
		return false
	var from := global_position + Vector3(0, 1.4 * Soldier.WORLD, 0)
	var to := _target.global_position + Vector3(0, _aim_h(_target) + 0.2 * _aim_h(_target) / 1.1, 0)
	if Grenade.smoke_blocks(from, to): return false
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]; q.collision_mask = 1   # (see / shoot through chain-link fences)
	var hit := Allies.ray(get_world_3d().direct_space_state, q, self)   # a teammate in the way doesn't hide the enemy
	return hit.is_empty() or hit.collider == _target

func _try_fire(delta: float) -> void:
	_burst_cd -= delta
	_shot_cd -= delta
	if _swap_t > 0.0:
		return
	if _reload_t > 0.0:
		_reload_t -= delta
		if _reload_t <= 0.0:
			_ammo[wid] = int(Weapons.get_w(wid)["mag"])
		return
	if int(_ammo.get(wid, 0)) <= 0:
		_reload_t = float(Weapons.get_w(wid)["reload"])
		return
	if not _has_los() or _aim_off() > deg_to_rad(10.0):
		return
	var w := Weapons.get_w(wid)
	var auto := bool(w.get("auto", false)) or w.has("burst")     # (a burst gun's rounds come at its full rate)
	if _burst > 0:
		if _shot_cd <= 0.0:
			_fire_one(w)
			_burst -= 1; _burst_n += 1
			# semi-auto/bolt guns: slower human tap rate
			_shot_cd = Weapons.interval(wid) * (1.0 if auto else 1.6) + (0.0 if auto else randf_range(0.05, 0.25))
	elif _burst_cd <= 0.0:
		var far := _target != null and global_position.distance_to(_target.global_position) > 15.0
		_burst = (int(D("burst_far")) if far else randi_range(int(D("burst_lo")), int(D("burst_hi")))) if auto else randi_range(1, 3)
		if w.has("burst"): _burst = int(w["burst"])
		_burst_n = 0
		_burst_cd = BURST_COOL + (0.6 if wid == "sniper" else (0.3 if wid == "dmr" else 0.0))

## 칼전: run the target down along the navmesh (around walls), weave side to side over the last few metres so a
## shot / slash is harder to land, try to come in from its side or back (the knife's backstab is a one-hit kill)
var _zig_t := 0.0
func _knife_fight(delta: float, to: Vector3, dist: float) -> void:
	if wid != "knife": _equip("knife")
	_zig_t += delta
	if dist > 1.3:
		if dist > 7.0 or not _has_los():
			_move_to(_target.global_position, to)
			_unstick(delta, _target.global_position)
		else:
			var dn := to.normalized()
			var side := Vector3(-dn.z, 0, dn.x)
			var weave := sin(_zig_t * 4.2 + float(get_instance_id() % 7)) * (0.75 if dist > 2.6 else 0.0)
			# the target looks at us: swing round toward its back
			var tf := -(_target.global_transform.basis.z); tf.y = 0.0
			if dist < 4.0 and tf.length() > 0.1 and tf.normalized().dot(-dn) > 0.6 and D("tactics") >= 1.0:
				weave = 0.9 * (1.0 if side.dot(tf) < 0.0 else -1.0)
			var mv := (dn + side * weave).normalized()
			if test_move(global_transform, mv * 0.4): mv = dn          # (a wall to the side: straight in)
			velocity.x = mv.x * _speed(); velocity.z = mv.z * _speed()
	else:
		velocity.x = 0.0; velocity.z = 0.0
	_try_stab(delta, dist)

func _try_stab(delta: float, dist: float) -> void:
	_shot_cd -= delta
	if _swap_t > 0.0 or _shot_cd > 0.0 or dist > float(Weapons.get_w("knife")["range"]):
		return
	_shot_cd = Weapons.interval("knife") + randf_range(0.0, 0.2)
	if _soldier: _soldier.shoot()
	Sfx.play_at("throw", global_position, -4.0)
	if _target and _target.has_method("hit"):
		_target.hit(int(Weapons.knife_damage(self, _target) * D("dmg") * 1.33), false, self)

func _fire_one(w: Dictionary) -> void:
	if _target == null:
		return
	_ammo[wid] = int(_ammo[wid]) - 1
	last_shot_t = Time.get_ticks_msec() / 1000.0
	Radar.contact(self, _target)          # shooting at someone gives the shooter away to that side
	BotPlayer.noise(global_position, self)
	var from := _muzzle.global_position
	Sfx.play_at("shot_" + wid if Sfx.has("shot_" + wid) else "shot", from, -4.0)
	if _soldier: _soldier.shoot()
	var head_aim := randf() < D("head") or (D("head") > 0.3 and _burst_n == 0)   # elite opens at the head
	var aim := (_target.global_position + Vector3(0, _aim_h(_target) * (1.0 + (0.41 if head_aim else 0.0)), 0)) - from
	var base := aim.normalized()
	var acc := D("spread") * (0.45 if wid == "sniper" else (0.6 if wid == "dmr" else 1.0)) * (1.0 + D("climb") * _burst_n) + (float(w["spread"][0]) if w.has("pellets") else 0.0)
	var s := deg_to_rad(acc)
	var npel := int(w.get("pellets", 1))
	for p in npel:
		var ox := randf_range(-s, s); var oy := randf_range(-s, s)
		if npel > 1:                     # shotgun: round pattern, like the player's
			var r := s * sqrt(randf()); var an := randf() * TAU; ox = r * cos(an); oy = r * sin(an)
		var dir := base.rotated(Vector3.UP, ox)
		dir = dir.rotated(global_transform.basis.x, oy)
		var to := from + dir * 120.0
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = [get_rid()]; q.collision_mask = 1   # (see / shoot through chain-link fences)
		var hit := Allies.ray(get_world_3d().direct_space_state, q, self)   # through teammates
		var end := to
		if hit:
			end = hit.position
			var col = hit.collider
			if col and col.has_method("hit"):
				var is_head: bool = hit.position.y > ((col as Node3D).global_position.y + Soldier.head_line(col))
				var dmg := randi_range(int(w["dmg"][0]), int(w["dmg"][1])) * D("dmg") * (1.6 if is_head else 1.0)
				col.hit(maxi(1, int(dmg)), is_head, self)
		if not GlassPane.all.is_empty(): GlassPane.pierce(from, end)
		if p == 0 or randf() < 0.3:
			_tracer(from, end)
			if net_id > 0 and Net.game: Net.a_shot.rpc(net_id, from, end)

func _tracer(a: Vector3, b: Vector3) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.025, 0.025, (b - a).length()); m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.5, 0.4); mat.emission_enabled = true; mat.emission = Color(1, 0.4, 0.2)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	get_tree().current_scene.add_child(m)
	m.global_position = (a + b) * 0.5
	if a.distance_to(b) > 0.01:
		m.look_at(b, Vector3.UP)
	get_tree().create_timer(0.04).timeout.connect(m.queue_free)
