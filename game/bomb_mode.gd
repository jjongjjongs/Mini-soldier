extends Node3D
## Bomb defusal (폭파미션): 5 vs 5 rounds. Attackers carry one bomb, plant it on
## site A or B (hold 3 s inside the marked area); it explodes 40 s later unless a
## defender defuses it (hold 5 s next to it). No respawn within a round. 7 round
## wins take the match; sides swap after round 6. Red = the player's team.

const ROUND_TIME := 105.0
const PREP := 5.0
const PLANT := 3.0
const FUSE := 40.0
const DEFUSE := 5.0
const WIN := 7
const HALF := 6
const END_DELAY := 4.0
const TEAM_SIZE := 5
const BLAST_R := 14.0
const RED := 0
const BLUE := 1

var player: PlayerBody
var _net: NetPvP                      # LAN: the host runs rounds / bomb / score; clients follow its events
var _acts := {}                       # LAN host: peer -> holding the action button (설치 / 해체)
var _sync_t := 0.0
var _my_act := false
var cam: Camera3D
var info := {}
var bots: Array = []
var att_team := RED
var score := [0, 0]
var round_no := 0
var state := "prep"          # prep / live / end / over
var t := 0.0
var bomb_state := "carried"  # carried (every attacker has one) / planted / gone
var carrier: Node3D = null
var bomb_pos := Vector3.ZERO
var bomb_t := 0.0
var plant_prog := 0.0
var defuse_prog := 0.0
var _beep_t := 0.0
var _spec_fire_was := false
var _key_t := 0.0

# keypad presses while planting / tool clicks while defusing, at the person doing it
func _key_sounds(dt: float, who: Node3D, snd := "key") -> void:
	_key_t -= dt
	if _key_t <= 0.0:
		_key_t = randf_range(0.22, 0.38)
		Sfx.play_at(snd, who.global_position + Vector3(0, 0.6, 0))
var defuser: Node3D = null
var plan_site := "A"
var _bomb_vis: Node3D
var _bomb_light: OmniLight3D
var _bomb_screen: Label3D
var _bomb_model: Node3D
var _bomb_skin := "bomb_base"      # the planter's bomb skin (the player's shop pick; bots: base)

func _set_bomb_model(skin: String) -> void:
	if is_instance_valid(_bomb_model): _bomb_model.queue_free()
	_bomb_model = (load("res://assets/bomb/bomb.glb") as PackedScene).instantiate()
	_bomb_model.scale = Vector3.ONE * 1.25; _bomb_vis.add_child(_bomb_model)
	Profile.apply_bomb_skin(_bomb_model, skin)
	if _bomb_screen: _bomb_screen.set_meta("col", Profile.bomb_screen_col(skin))
var _bomb_tag: Label3D
var _spec: Node3D = null
# hud
var _hp_fill: ColorRect
var _score_lbl: Label
var _time_lbl: Label
var _alive_lbl: Label
var _banner: Label
var _carry_lbl: Label
var _result: Control
var _banner_t := 0.0

func _ready() -> void:
	if not (Controls.sel_map in ["quarter", "dockside", "facility", "oldtown", "temple"] or MapCustom.modes(MapCustom.def_of(Controls.sel_map)).get("bomb", false)):
		Controls.sel_map = "quarter"
	Controls.begin_rule(MapCustom.rule_of(Controls.sel_map))     # 저격전 / 칼전 map: forced loadout, no grenades
	info = MapBuilder.build(Controls.sel_map, self)
	BotPlayer.roam_pts = info.get("ffa", [])
	player = PlayerBody.new()
	player.team = NetPvP.scene_team(int(Net.lobby.get(Net.me(), {}).get("team", 0))) if Net.active() else RED
	player.position = (info["att"] as Array)[0]
	player.died.connect(_on_died.bind(player))
	add_child(player)
	cam = Camera3D.new(); cam.fov = 65.0; cam.current = true
	add_child(cam)
	_build_bomb()
	_build_hud()
	Pause.arm()
	await get_tree().physics_frame
	await get_tree().physics_frame
	if Net.active():
		_net = NetPvP.new().setup(self, player); add_child(_net)       # LAN: people + the room's AI
		await get_tree().physics_frame
		if Net.is_host(): _start_round()
		else: player.frozen = true                                     # until the host's first round starts
		return
	for i in Controls.team_size - 1:          # team size picked on the sortie screen (3..6)
		_make_bot(RED, Lang.t("아군 %d") % (i + 1), Color(0.86, 0.40, 0.33))
	for i in Controls.team_size:
		_make_bot(BLUE, Lang.t("적군 %d") % (i + 1), Color(0.33, 0.55, 0.88))
	await get_tree().physics_frame
	_start_round()

## k-th spawn of a side; past the plan's points, halfway between two neighbours (open ground)
func _spawn_k(sp: Array, k: int) -> Vector3:
	var n := sp.size()
	if k < n: return sp[k]
	return SpawnUtil.near(get_world_3d(), sp[k % n], get_tree().get_nodes_in_group("combatant"))   # beside one (not halfway: other floor / mid-air)

func _make_bot(team: int, nm: String, tint: Color, net_id := 0) -> BotPlayer:
	var b := BotPlayer.new()
	b.team = team; b.bot_name = nm; b.tint = tint; b.net_id = net_id
	b.engage_range = 22.0
	b.position = Vector3(randf_range(-3, 3), 1, randf_range(-3, 3))
	b.died.connect(_on_died.bind(b))
	add_child(b)
	bots.append(b)
	return b

# ---------------------------------------------------------------- LAN hooks (NetPvP)
func spawn_for(t: int) -> Vector3: return _spawn_k(info["att"] if t == att_team else info["def"], 0)
func net_score() -> Array: return [score[0], score[1]]
func net_set_score(a: Array) -> void: score = [int(a[0]), int(a[1])]
func net_end(_x: int) -> void: _end_match()
func _bcast(kind: String, a: Array) -> void:
	if _net and Net.is_host(): Net.h_event.rpc(kind, a)

## client: the host's round / bomb events
func net_event(kind: String, a: Array) -> void:
	match kind:
		"round":
			round_no = int(a[0]); att_team = int(a[1]); state = "prep"; t = PREP
			bomb_state = "carried"; plant_prog = 0.0; defuse_prog = 0.0
			_bomb_vis.visible = false; _bomb_tag.visible = false; _bomb_light.visible = false
			var sp: Dictionary = a[2]
			if sp.has(Net.me()): player.respawn_at(sp[Net.me()])
			player.invuln_t = 0.0; player.frozen = true; player.visible = true
			_show_banner(Lang.t("라운드 %d · %s") % [round_no, Lang.t("공격" if att_team == player.team else "수비")], PREP)
		"live":
			state = "live"; t = ROUND_TIME; player.frozen = false
		"rend":
			state = "end"; t = END_DELAY; score = [int(a[2]), int(a[3])]
			Controls.act_label = ""; Controls.act_progress = 0.0
			_show_banner(Lang.t("%s 승리 — %s") % [Lang.t("레드" if int(a[0]) == RED else "블루"), Lang.t(String(a[1]))], END_DELAY); Sfx.play("ui")
		"swap": _show_banner("공수 교대!", 2.0)
		"plant":
			bomb_state = "planted"; bomb_t = FUSE; bomb_pos = a[1]; _bomb_skin = String(a[2])
			if int(a[3]) == Net.me(): Missions.add("plant")
			_place_bomb(true); _show_banner(Lang.t("폭탄 설치됨 — %s 사이트") % String(a[0]), 2.5)
			Sfx.play_at("armed", bomb_pos + Vector3(0, 0.3, 0)); _beep_t = 0.6
		"defused":
			if int(a[0]) == Net.me(): Missions.add("defuse")
			bomb_state = "gone"; _bomb_light.visible = false
			Sfx.play_at("defused", bomb_pos + Vector3(0, 0.3, 0))
		"boom": _explode()
		"bsync":
			t = float(a[0]); bomb_t = float(a[1])
			var mine := int(a[2]) == Net.me() or int(a[3]) == Net.me()
			Controls.act_progress = float(a[4]) if mine else 0.0

## host: a phone holds / lets go of its action button
func net_player_event(sender: int, kind: String, a: Array) -> void:
	if kind == "act": _acts[sender] = bool(a[0])

## the people on another phone on a side (host: humans only; clients: humans + the host's AI)
func _net_people(team: int) -> Array:
	if _net == null: return []
	return _net.puppets.values().filter(func(p): return p.team == team and (not Net.is_host() or p.peer > 0))

# ---------------------------------------------------------------- round flow
func _members(team: int) -> Array:
	var out: Array = []
	if team == player.team: out.append(player)
	for b in bots:
		if b.team == team: out.append(b)
	return out + _net_people(team)

func _alive(team: int) -> Array:
	return _members(team).filter(func(n): return n.alive)

var _settled := false
func _start_round() -> void:
	round_no += 1
	state = "prep"; t = PREP
	bomb_state = "carried"; plant_prog = 0.0; defuse_prog = 0.0; defuser = null
	_bomb_vis.visible = false; _bomb_tag.visible = false; _bomb_light.visible = false
	var def_team := 1 - att_team
	if not _settled:                               # (once the map's colliders are in) spawns in the air -> onto the floor under them
		_settled = true
		for side in ["att", "def"]:
			var st: Array[Vector3] = []; st.assign(SpawnUtil.settle(get_world_3d(), info[side])); info[side] = st
	var att_sp: Array = info["att"]; var def_sp: Array = info["def"]
	if not Lanes.sets.has("team") and get_node_or_null("Lanes") == null:   # routes: attackers' side -> defenders' / each site
		if not Net.active() or Net.is_host(): MapMemory.begin(Controls.sel_map)
		Lanes.request(self, {"team": [Lanes.mid(att_sp), Lanes.mid(def_sp)],
			"A": [Lanes.mid(att_sp), _site_center("A")], "B": [Lanes.mid(att_sp), _site_center("B")]})
	Lanes.fwd = {att_team: 1, 1 - att_team: -1}
	var k := 0
	for n in _members(att_team):
		n.respawn_at(_spawn_k(att_sp, k)); k += 1
	k = 0
	for n in _members(def_team):
		n.respawn_at(_spawn_k(def_sp, k)); k += 1
	for n in _members(RED) + _members(BLUE):
		n.invuln_t = 0.0; n.visible = true
		if n is BotPlayer:
			n.frozen = true; n.busy = false
		else:
			n.frozen = true
	carrier = null
	plan_site = "A" if randf() < 0.5 else "B"
	_assign_objectives()
	var role := "공격" if att_team == player.team else "수비"
	_show_banner(Lang.t("라운드 %d · %s") % [round_no, Lang.t(role)], PREP)
	if _net:                                         # every phone puts its own soldier on its side's spawn
		var sp := {}
		var ka := 0; var kd := 0
		for n in _members(att_team):
			if n is RemotePlayer: sp[(n as RemotePlayer).peer] = _spawn_k(att_sp, 6 + ka); ka += 1
		for n in _members(def_team):
			if n is RemotePlayer: sp[(n as RemotePlayer).peer] = _spawn_k(def_sp, 6 + kd); kd += 1
		_acts = {}
		_bcast("round", [round_no, att_team, sp])

func _go_live() -> void:
	state = "live"; t = ROUND_TIME
	_bcast("live", [])
	for n in _members(RED) + _members(BLUE):
		n.frozen = false

func _end_round(winner: int, why: String) -> void:
	if state == "end" or state == "over": return
	state = "end"; t = END_DELAY
	score[winner] += 1
	for b in bots: b.busy = false
	Controls.act_label = ""; Controls.act_progress = 0.0
	var who := "레드" if winner == RED else "블루"
	_show_banner(Lang.t("%s 승리 — %s") % [Lang.t(who), Lang.t(why)], END_DELAY)
	Sfx.play("ui")
	_bcast("rend", [winner, why, score[0], score[1]])

func _next() -> void:
	if score[RED] >= WIN or score[BLUE] >= WIN:
		_end_match(); return
	if round_no == HALF:
		att_team = 1 - att_team
		_show_banner("공수 교대!", 2.0); _bcast("swap", [])
	_start_round()

# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	if info.has("att"):
		var atts := _members(att_team)
		for c in atts + _members(1 - att_team):            # fell out of the map -> back to the side's spawn
			if c.alive and (c as Node3D).global_position.y < SpawnUtil.KILL_Y:
				c.respawn_at(_spawn_k(info["att"] if c in atts else info["def"], 0))
	_camera()
	_hud(dt)
	if state == "over": return
	if _net and not Net.is_host():
		_client_tick(dt); return
	if _lanes_v != Lanes.version and state in ["prep", "live"] and bomb_state == "carried": _assign_objectives()   # (the routes just came in)
	if state == "live" and bomb_state == "carried": _regroup(dt)
	if _net:
		_sync_t -= dt
		if _sync_t <= 0.0:
			_sync_t = 0.25
			_bcast("bsync", [t, bomb_t, _net.key_of(carrier) if is_instance_valid(carrier) else 0, _net.key_of(defuser) if is_instance_valid(defuser) else 0, defuse_prog if bomb_state == "planted" else plant_prog])
	t -= minf(dt, 0.1)        # a loading hitch must not eat the prep time
	match state:
		"prep":
			if t <= 0.0: _go_live()
		"end":
			if t <= 0.0: _next()
		"live":
			_live(dt)

func _live(dt: float) -> void:
	var def_team := 1 - att_team
	if carrier != null and not is_instance_valid(carrier): carrier = null; plant_prog = 0.0     # (a phone left the match)
	if defuser != null and not is_instance_valid(defuser): defuser = null; defuse_prog = 0.0
	# plant: every attacker carries a bomb; the first one planted counts
	Controls.act_label = ""
	if bomb_state == "carried":
		if carrier != null and (not carrier.alive or _site_at(carrier.global_position) == ""):
			if carrier is BotPlayer: carrier.busy = false
			carrier = null; plant_prog = 0.0
		if player.alive and player.team == att_team and _site_at(player.global_position) != "":
			Controls.act_label = "설치"
			if Controls.act_held and Controls.move.length() < 0.2:
				if carrier != player:
					if carrier is BotPlayer: carrier.busy = false
					carrier = player; plant_prog = 0.0
				plant_prog += dt / PLANT
				_key_sounds(dt, player)
			elif carrier == player:
				carrier = null; plant_prog = 0.0
		for p in _net_people(att_team):              # LAN: a person on another phone holding 설치 on a site
			var holds: bool = _acts.get(p.peer, false) and p.alive and _site_at(p.global_position) != "" and p._loco < 0.2
			if holds and carrier != p and (carrier == null or carrier is BotPlayer):
				if carrier is BotPlayer: carrier.busy = false
				carrier = p; plant_prog = 0.0
			elif not holds and carrier == p: carrier = null; plant_prog = 0.0
		if carrier is RemotePlayer: plant_prog += dt / PLANT
		if carrier == null:
			for b in bots:
				if b.alive and b.team == att_team and _site_at(b.global_position) != "" and not _enemy_near(b, 10.0):
					carrier = b; b.busy = true; plant_prog = 0.0; break
		elif carrier is BotPlayer:
			plant_prog += dt / PLANT
			_key_sounds(dt, carrier)
		if carrier != null and plant_prog >= 1.0:
			_plant(_site_at(carrier.global_position))
	# defuse
	if bomb_state == "planted":
		bomb_t -= dt
		# ticking: once a second, faster and faster in the last 10 s (positional: louder up close)
		_beep_t -= dt
		if _beep_t <= 0.0:
			Sfx.play_at("beep", bomb_pos + Vector3(0, 0.3, 0))
			_beep_t = clampf(bomb_t / 10.0, 0.12, 1.0)
		_bomb_light.visible = fmod(bomb_t, 1.0 if bomb_t > 10.0 else 0.35) < 0.15
		if _bomb_screen:
			var bt := maxf(bomb_t, 0.0)
			_bomb_screen.text = "%02d:%02d" % [int(bt) / 60, int(bt) % 60]
			_bomb_screen.modulate = Color(1.0, 0.3, 0.25) if bt < 10.0 else (_bomb_screen.get_meta("col", Color(0.55, 1.0, 0.6)) as Color).lightened(0.2)
		if defuser != null and (not defuser.alive or defuser.global_position.distance_to(bomb_pos) > 2.0):
			if defuser is BotPlayer: defuser.busy = false
			defuser = null; defuse_prog = 0.0
		if player.alive and player.team == def_team and player.global_position.distance_to(bomb_pos) < 1.8:
			Controls.act_label = "해체"
			if Controls.act_held and Controls.move.length() < 0.2:
				defuser = player; defuse_prog += dt / DEFUSE
				_key_sounds(dt, player, "defuse")
			elif defuser == player:
				defuser = null; defuse_prog = 0.0
		for p in _net_people(def_team):              # LAN: a person on another phone holding 해체 at the bomb
			var holds2: bool = _acts.get(p.peer, false) and p.alive and p.global_position.distance_to(bomb_pos) < 1.8 and p._loco < 0.2
			if holds2 and defuser != p and (defuser == null or defuser is BotPlayer):
				if defuser is BotPlayer: defuser.busy = false
				defuser = p; defuse_prog = 0.0
			elif not holds2 and defuser == p: defuser = null; defuse_prog = 0.0
		if defuser is RemotePlayer: defuse_prog += dt / DEFUSE
		if defuser == null:
			for b in bots:
				if b.alive and b.team == def_team and b.global_position.distance_to(bomb_pos) < 1.6 and not _enemy_near(b, 9.0):
					defuser = b; b.busy = true; break
		elif defuser is BotPlayer:
			defuse_prog += dt / DEFUSE
			_key_sounds(dt, defuser, "defuse")
		if defuse_prog >= 1.0:
			if defuser == player: Missions.add("defuse")
			_bomb_light.visible = false
			bomb_state = "gone"
			Sfx.play_at("defused", bomb_pos + Vector3(0, 0.3, 0))
			if _net: _bcast("defused", [_net.key_of(defuser)])
			_end_round(def_team, "폭탄 해체")
			return
		if bomb_t <= 0.0:
			_bcast("boom", [])
			_explode()
			_end_round(att_team, "폭탄 폭발")
			return
	Controls.act_progress = defuse_prog if bomb_state == "planted" else plant_prog
	# eliminations / time
	if _alive(def_team).is_empty():
		_end_round(att_team, "수비 전멸"); return
	if _alive(att_team).is_empty() and bomb_state != "planted":
		_end_round(def_team, "공격 전멸"); return
	if t <= 0.0 and bomb_state != "planted":
		_end_round(def_team, "시간 종료")

func _site_at(p: Vector3) -> String:
	if info.has("site_a_poly"):
		if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), info["site_a_poly"]): return "A"
		if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), info["site_b_poly"]): return "B"
		return ""
	if (info["site_a"] as Rect2).has_point(Vector2(p.x, p.z)): return "A"
	if (info["site_b"] as Rect2).has_point(Vector2(p.x, p.z)): return "B"
	return ""

func _enemy_near(n: Node3D, r: float) -> bool:
	for e in _alive(1 - n.team):
		if e.global_position.distance_to(n.global_position) < r:
			return true
	return false

func _plant(site: String) -> void:
	bomb_state = "planted"; bomb_t = FUSE; plant_prog = 0.0
	if carrier == player: Missions.add("plant")
	if att_team == player.team: MapMemory.site_taken(site, carrier is PlayerBody or carrier is RemotePlayer)   # (people's side: their habit)
	bomb_pos = carrier.global_position
	_bomb_skin = Profile.equipped("bomb") if carrier == player else ("bomb_base" if not carrier is RemotePlayer else String(Net.lobby.get((carrier as RemotePlayer).peer, {}).get("bomb", "bomb_base")))
	if _net: _bcast("plant", [site, bomb_pos, _bomb_skin, _net.key_of(carrier)])
	if carrier is BotPlayer: carrier.busy = false
	_place_bomb(true)
	_show_banner(Lang.t("폭탄 설치됨 — %s 사이트") % site, 2.5)
	Sfx.play_at("armed", bomb_pos + Vector3(0, 0.3, 0))
	_beep_t = 0.6
	_assign_objectives()

func _explode() -> void:
	bomb_state = "gone"
	_bomb_vis.visible = false; _bomb_light.visible = false; _bomb_tag.visible = false
	for n in _members(RED) + _members(BLUE):
		if n.alive and n.global_position.distance_to(bomb_pos) < BLAST_R and not (_net and not Net.is_host()):
			if n is RemotePlayer: Net.pvp_damage.rpc_id((n as RemotePlayer).peer, 999, false, 0)
			else: n.hit(999, false, null)
	var ball := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; ball.mesh = sm
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(1.0, 0.6, 0.2, 0.9)
	ball.material_override = m; add_child(ball); ball.global_position = bomb_pos + Vector3(0, 1, 0)
	ball.scale = Vector3.ONE * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * BLAST_R, 0.5)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.chain().tween_callback(ball.queue_free)
	Sfx.play_at("boom", bomb_pos)
	Controls.add_shake(1.0); Controls.vibrate(300)

# ---------------------------------------------------------------- bots
func _site_center(s: String) -> Vector3:
	var r: Rect2 = info["site_a"] if s == "A" else info["site_b"]
	var c := r.get_center()
	var y := 0.5
	# sample the ground height (the new maps have hills)
	var space := get_world_3d().direct_space_state
	# first floor from the top with head room (not a roof / pagoda top), then onto the navmesh:
	# a target the bots cannot reach makes every one of them re-plan over the whole map
	var top := 30.0
	for k in 8:                                     # the LOWEST floor under the site centre (never a roof / deck top)
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(c.x, top, c.y), Vector3(c.x, -5, c.y)))
		if not h: break
		var py: float = h["position"].y
		if (h["normal"] as Vector3).y > 0.7: y = py + 0.5
		top = py - 0.05
	var p := Vector3(c.x, y, c.y)
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		var np := NavigationServer3D.map_get_closest_point(map, p)
		if np.distance_to(p) < 12.0: p = np + Vector3(0, 0.5, 0)
	return p

var _lanes_v := -1
var _hold_t := 0.0
## attackers split over the routes to the site wait at their meeting points until every one of them still alive is
## there (or 12 s after the first got there), then all go onto the site at once - not one by one into the defenders
func _regroup(dt: float) -> void:
	var waiting := 0; var going := 0
	for b in _members(att_team):
		if not (b is BotPlayer) or not b.alive or b.route_go or b.hold_i < 0: continue
		if b.holding: waiting += 1
		else: going += 1
	if waiting == 0: _hold_t = 0.0; return
	_hold_t += dt
	if going == 0 or _hold_t > 12.0:
		for b in _members(att_team):
			if b is BotPlayer: b.route_go = true
		_hold_t = 0.0
func _assign_objectives() -> void:
	_lanes_v = Lanes.version
	var def_team := 1 - att_team
	var other := "B" if plan_site == "A" else "A"
	var mid: Vector3 = info.get("mid", Vector3(0, 0.5, -15))
	var ab: Array = _members(att_team).filter(func(n): return n is BotPlayer)
	var db: Array = _members(def_team).filter(func(n): return n is BotPlayer)
	match bomb_state:
		"planted":
			var i := 0
			for b in ab + db: b.set_route(PackedVector3Array()); b.post_look = Vector3.INF
			for b in ab:
				var a := TAU * float(i) / maxf(1.0, ab.size())
				b.objective = bomb_pos + Vector3(cos(a), 0, sin(a)) * 6.0; i += 1
				b.post_look = bomb_pos + Vector3(cos(a), 0, sin(a)) * 30.0          # guarding the bomb: face out
			for b in db: b.objective = bomb_pos
		_:
			var i := 0
			var to_site: Array = Lanes.sets.get(plan_site, []); var to_other: Array = Lanes.sets.get(other, [])
			for b in ab:
				var had: Vector3 = b.objective
				if i < 3: b.objective = _site_center(plan_site) + _jit(2.5)
				elif i == 3: b.objective = _site_center(other) + _jit(3.0)
				else: b.objective = mid + _jit(3.0)
				# the push onto the site: spread over the different ways there (not all down the shortest one)
				if had.distance_to(b.objective) > 6.0 or b.obj_route.is_empty():
					if i == 2 and to_site.size() > 1:
						# two go the short way, one comes round another way (a second angle onto the site, not a lone
						# trickle: splitting all three over the routes cut the plants from 6 of 7 rounds to 3-4 of 8)
						var rr: PackedVector3Array = to_site[1]
						b.set_route(rr, maxi(0, rr.size() - 4))
					elif i == 3 and to_other.size() > 1: b.set_route(to_other[1])   # the lurker on the other site: not down the middle
					else: b.set_route(PackedVector3Array())
				i += 1
			for b in db: b.set_route(PackedVector3Array())
			_defense(db, mid)

func _defense(db: Array, mid: Vector3) -> void:
	# posts: two per site, picked from the map analysis (a covered spot near the site that sees the ways the attackers
	# come in), each facing the way in it watches; the 5th holds the middle
	var pa := _posts("A"); var pb := _posts("B")
	var spots := [pa[0], pb[0], pa[1], pb[1], [mid, Vector3.INF]]
	# learnt: people's side keeps going for one site -> the middle defender sits there instead (3 on it, 1 on the other)
	var fav := MapMemory.fav_site() if att_team == player.team and MapMemory.active(Controls.bot_diff) else ""
	if fav != "":
		var pf := _posts(fav)
		spots[4] = pf[2] if pf.size() > 2 else pf[0]
	for i in db.size():
		var sp: Array = spots[i % spots.size()]
		db[i].objective = (sp[0] as Vector3) + (_jit(1.0) if i >= spots.size() else Vector3.ZERO)
		db[i].post_look = sp[1]

## [[post, the point it watches], ...] for a site: map-analysis spots 3..14 m from the site centre, scored by how many
## of the attackers' ways in (route points 12..36 m out from the site) they can see; spread at least 4 m apart; not
## facing a wall. Falls back to fixed offsets while the routes are not worked out yet.
var _post_cache := {}
func _posts(site: String) -> Array:
	var c := _site_center(site)
	var routes: Array = Lanes.sets.get(site, [])
	if _post_cache.has(site) and int(_post_cache[site][0]) == Lanes.version: return _post_cache[site][1]
	var ways: Array = []
	for r in routes:
		var wp: PackedVector3Array = r
		for back in [2, 3, 4]:
			if wp.size() > back: ways.append(wp[wp.size() - 1 - back])
	var space := get_world_3d().direct_space_state
	var sees := func(a: Vector3, b: Vector3) -> bool:
		var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 1.4, 0), b + Vector3(0, 1.2, 0)); q.collision_mask = 1
		return space.intersect_ray(q).is_empty()
	var cands: Array = []
	if not ways.is_empty():
		for q in MapIntel.points:
			var p: Vector3 = q["p"]
			var d := Vector2(p.x - c.x, p.z - c.z).length()
			if d < 3.0 or d > 14.0 or absf(p.y - c.y) > 2.5: continue
			var seen := ways.filter(func(w): return sees.call(p, w))
			if seen.is_empty(): continue
			var score := float(seen.size()) + (0.5 if int(q["cover"]) != 0 or q["peek"] else 0.0) - d * 0.03
			cands.append([score, p, seen[0]])
	cands.sort_custom(func(a, b): return a[0] > b[0])
	var out: Array = []
	for cd in cands:
		var ok := true
		for o in out: if (o[0] as Vector3).distance_to(cd[1]) < 4.0: ok = false; break
		if ok: out.append([cd[1], cd[2]])
		if out.size() >= 3: break
	var fall := [[c + Vector3(-3, 0, -3), Vector3.INF], [c + Vector3(4, 0, 2), Vector3.INF], [c + Vector3(0, 0, 4), Vector3.INF]]
	while out.size() < 3: out.append(fall[out.size()])
	if not routes.is_empty(): _post_cache[site] = [Lanes.version, out]
	return out

func _jit(r: float) -> Vector3:
	return Vector3(randf_range(-r, r), 0, randf_range(-r, r))

# ---------------------------------------------------------------- deaths
func _on_died(attacker, victim) -> void:
	if _net and victim == player and not Net.is_host(): _net.i_died(attacker)
	if _net and Net.is_host() and attacker is RemotePlayer: _net.credit(attacker)
	if attacker == player and victim != player:
		Controls.kills += 1; FxCos.my_kill(victim)
		Missions.add("kill"); if Controls.weapon_id == "knife": Missions.add("knife_kill")

# ---------------------------------------------------------------- bomb visual
func _build_bomb() -> void:
	_bomb_vis = Node3D.new(); add_child(_bomb_vis)
	# charge pack (tools/blender/build_bomb.py): blocks, tape, control unit with a live countdown on its screen
	_set_bomb_model("bomb_base")
	_bomb_screen = Label3D.new(); _bomb_screen.font_size = 64; _bomb_screen.pixel_size = 0.0006
	_bomb_screen.modulate = Color(0.55, 1.0, 0.6); _bomb_screen.outline_size = 0; _bomb_screen.double_sided = false
	_bomb_screen.position = Vector3(0.02, 0.195, 0.0925) * 1.25; _bomb_screen.text = "--:--"
	_bomb_vis.add_child(_bomb_screen)
	_bomb_screen.set_meta("col", Profile.bomb_screen_col("bomb_base"))
	_bomb_light = OmniLight3D.new(); _bomb_light.light_color = Color(1, 0.2, 0.1); _bomb_light.light_energy = 3.0
	_bomb_light.omni_range = 4.0; _bomb_light.position.y = 0.5; _bomb_vis.add_child(_bomb_light)
	_bomb_tag = Label3D.new(); _bomb_tag.text = Lang.t("폭탄"); _bomb_tag.font_size = 28; _bomb_tag.pixel_size = 0.0012
	_bomb_tag.fixed_size = true
	_bomb_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _bomb_tag.no_depth_test = true
	_bomb_tag.modulate = Color(1.0, 0.45, 0.3); _bomb_tag.position.y = 1.0
	_bomb_vis.add_child(_bomb_tag)
	_bomb_vis.visible = false

func _place_bomb(planted: bool) -> void:
	var gy := 0.0                      # sit on the real floor (raised sites, hills)
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(bomb_pos + Vector3(0, 1.0, 0), bomb_pos + Vector3(0, -3.0, 0)))
	if h: gy = (h["position"] as Vector3).y
	_bomb_vis.global_position = Vector3(bomb_pos.x, gy, bomb_pos.z)
	if _bomb_screen: _bomb_screen.text = "%02d:%02d" % [int(FUSE) / 60, int(FUSE) % 60] if planted else "--:--"
	_bomb_vis.visible = true
	_set_bomb_model(_bomb_skin if planted else "bomb_base")
	_bomb_tag.visible = true
	_bomb_tag.text = Lang.t("설치된 폭탄" if planted else "폭탄")
	_bomb_light.visible = planted

# ---------------------------------------------------------------- camera (spectate when dead)
func _camera() -> void:
	if player.alive:
		_spec = null
		CamRig.follow(cam, player)
		return
	var mates := _alive(player.team)
	if _spec == null or not _spec.alive:
		_spec = mates[0] if not mates.is_empty() else null
	# fire button: watch the next living teammate
	var press := Controls.fire_held and not _spec_fire_was
	_spec_fire_was = Controls.fire_held
	if press and mates.size() > 1:
		var i := mates.find(_spec)
		_spec = mates[(i + 1) % mates.size()]
		Sfx.play("ui")
	var focus: Node3D = _spec if _spec else player
	var back := focus.global_transform.basis.z
	var want := focus.global_position + back * 3.8 + Vector3(0, 2.4, 0)
	cam.global_position = cam.global_position.lerp(want, 0.1)
	cam.look_at(focus.global_position + Vector3(0, 1.3, 0), Vector3.UP)
	cam.fov = 65.0

# ---------------------------------------------------------------- HUD
func _show_banner(txt: String, dur: float) -> void:
	_banner.text = txt; _banner.visible = true; _banner_t = dur

func _hud(dt: float) -> void:
	_score_lbl.text = Lang.t("레드 %d  :  %d 블루") % [score[RED], score[BLUE]]
	if bomb_state == "planted" and state == "live":
		_time_lbl.text = Lang.t("폭탄 %d") % ceili(maxf(bomb_t, 0.0))
		_time_lbl.add_theme_color_override("font_color", Color(1.0, 0.35, 0.3))
	else:
		var s := maxf(t, 0.0) if state == "live" else (ROUND_TIME if state == "prep" else 0.0)
		_time_lbl.text = "%d:%02d" % [int(s) / 60, int(s) % 60]
		_time_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	var pips := ""
	for n in _members(RED): pips += "●" if n.alive else "○"
	pips += "   "
	for n in _members(BLUE): pips += "●" if n.alive else "○"
	_alive_lbl.text = pips
	var role := "공격" if att_team == player.team else "수비"
	if bomb_state == "carried" and att_team == player.team and player.alive:
		_carry_lbl.text = Lang.t("%s · 폭탄 보유 — A·B 사이트 안에서 '설치'를 누르고 있기") % Lang.t(role)
	elif not player.alive and state == "live":
		var who: String = _spec.bot_name if _spec != null and "bot_name" in _spec else ""
		_carry_lbl.text = (Lang.t("관전 중: %s · 사격 버튼으로 교체") % who) if who != "" else "관전 중 — 다음 라운드에 부활"
	else:
		_carry_lbl.text = Lang.t(role) + (Lang.t(" · 폭탄을 해체하세요") if bomb_state == "planted" and att_team != player.team else "")
	if _banner_t > 0.0:
		_banner_t -= dt
		if _banner_t <= 0.0: _banner.visible = false

func _end_match() -> void:
	state = "over"
	if _net and Net.is_host(): _net.end_match(0)
	var me: int = player.team
	var won: bool = score[me] > score[1 - me]
	Controls.act_label = ""
	Pause.disarm()
	get_tree().paused = true
	Controls.hide_play_hud()
	_result.visible = true
	var v := _result.get_node("v")
	(v.get_node("t") as Label).text = "승리!" if won else "패배"
	Missions.add("match")
	if won: Missions.add("win")
	Missions.record("폭파미션", SortieScreen.map_name(Controls.sel_map), Lang.t("%s %d : %d · 처치 %d") % [Lang.t("승리" if won else "패배"), score[RED], score[BLUE], Controls.kills], won, "",
		Missions.match_reward(30, Controls.kills, 70, won))
	(v.get_node("s") as Label).text = Lang.t("레드 %d : %d 블루\n내 처치 %d\n획득 코인 +%d") % [score[RED], score[BLUE], Controls.kills, Missions.last_reward]

func _build_hud() -> void:
	var layer := CanvasLayer.new(); add_child(layer)
	var touch := TouchInput.new(); touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(touch)
	var cross := CrossHair.new(); cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(cross)
	var radar := Radar.new().setup(player, info.get("bounds", Rect2(-50, -40, 100, 80)))
	radar.extras = func() -> Array:
		var out: Array = [{"pos": _site_center("A"), "kind": "A"}, {"pos": _site_center("B"), "kind": "B"}]
		if bomb_state == "planted": out.append({"pos": bomb_pos, "kind": "bomb"})
		return out
	layer.add_child(radar)
	layer.add_child(PrepLoadout.new().setup(self))     # weapon change during each round's prep
	_carry_lbl = _lbl(20, Color(1.0, 0.75, 0.45)); _carry_lbl.position = Vector2(26, 268); layer.add_child(_carry_lbl)
	_score_lbl = _lbl(28, Color(1.0, 0.72, 0.38), true); _score_lbl.offset_top = 10; layer.add_child(_score_lbl)
	_time_lbl = _lbl(34, Color(0.95, 0.96, 0.98), true); _time_lbl.offset_top = 44; layer.add_child(_time_lbl)
	_alive_lbl = _lbl(20, Color(0.85, 0.88, 0.92), true); _alive_lbl.offset_top = 88; layer.add_child(_alive_lbl)
	_banner = _lbl(46, Color(1.0, 0.85, 0.55), true); _banner.anchor_top = 0.30; _banner.visible = false
	layer.add_child(_banner)
	_build_result(layer)

func _lbl(size: int, col: Color, centered := false) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		l.anchor_right = 1.0; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _build_result(layer: CanvasLayer) -> void:
	_result = Control.new()
	_result.process_mode = Node.PROCESS_MODE_ALWAYS
	_result.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.07, 0.09, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT); _result.add_child(bg)
	var v := VBoxContainer.new(); v.name = "v"; v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.anchor_left = 0.5; v.anchor_right = 0.5; v.anchor_top = 0.5; v.anchor_bottom = 0.5
	v.offset_left = -320; v.offset_right = 320; v.offset_top = -180; v.offset_bottom = 180
	v.add_theme_constant_override("separation", 22); _result.add_child(v)
	var tl := Label.new(); tl.name = "t"; tl.add_theme_font_size_override("font_size", 46)
	tl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.38)); tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	var s := Label.new(); s.name = "s"; s.add_theme_font_size_override("font_size", 30)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(s)
	var btn := Button.new(); btn.text = "다시 시작"; btn.add_theme_font_size_override("font_size", 30)
	btn.custom_minimum_size = Vector2(280, 66); btn.process_mode = Node.PROCESS_MODE_ALWAYS
	if Net.active(): btn.text = "대기실로"
	btn.pressed.connect(func() -> void:
		Controls.reset(); get_tree().paused = false
		if Net.active(): Net.back_to_room(); return
		get_tree().reload_current_scene())
	v.add_child(btn)
	var mb := Button.new(); mb.text = "메뉴"; mb.add_theme_font_size_override("font_size", 26)
	mb.custom_minimum_size = Vector2(280, 56); mb.process_mode = Node.PROCESS_MODE_ALWAYS
	mb.pressed.connect(func() -> void:
		Controls.reset(); get_tree().paused = false
		if Net.active(): Net.leave()
		get_tree().change_scene_to_file("res://Menu.tscn"))
	v.add_child(mb)
	_result.visible = false
	layer.add_child(_result)

## LAN client: timers, the ticking bomb, my own 설치 / 해체 button (the host decides what it does)
func _client_tick(dt: float) -> void:
	t -= minf(dt, 0.1)
	if state == "prep" and t <= 0.0: player.frozen = false
	if bomb_state == "planted":
		bomb_t -= dt
		_beep_t -= dt
		if _beep_t <= 0.0:
			Sfx.play_at("beep", bomb_pos + Vector3(0, 0.3, 0)); _beep_t = clampf(bomb_t / 10.0, 0.12, 1.0)
		_bomb_light.visible = fmod(bomb_t, 1.0 if bomb_t > 10.0 else 0.35) < 0.15
		if _bomb_screen: _bomb_screen.text = "%02d:%02d" % [int(maxf(bomb_t, 0.0)) / 60, int(maxf(bomb_t, 0.0)) % 60]
	Controls.act_label = ""
	if state == "live" and player.alive:
		if bomb_state == "carried" and player.team == att_team and _site_at(player.global_position) != "": Controls.act_label = "설치"
		elif bomb_state == "planted" and player.team != att_team and player.global_position.distance_to(bomb_pos) < 1.8: Controls.act_label = "해체"
	var holding := Controls.act_label != "" and Controls.act_held and Controls.move.length() < 0.2
	if holding != _my_act:
		_my_act = holding
		Net.p_event.rpc_id(1, "act", [holding])
	if holding: _key_sounds(dt, player, "key" if Controls.act_label == "설치" else "defuse")

func _exit_tree() -> void:
	MapMemory.commit()
	Controls.end_rule()
