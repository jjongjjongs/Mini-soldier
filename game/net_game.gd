class_name NetGame
extends Node
## Co-op match glue, one per Main scene when Net.active().
##  every peer: sends its own soldier 20x a second, shows teammates (RemotePlayer), revives / downed (below)
##  host:   registers every zombie / boss, streams their positions 15x a second, forwards attack / death events,
##          applies hits reported by clients, picks targets among all players, shares points / wave / zones / the end
##  client: no wave manager; mirrors the host's zombies (NetZombie), wave HUD state, zone gates and points
## Downed: in co-op a player at 0 HP goes down instead of dying - 30 s to be revived by a teammate standing next
## to them for 2.5 s (back up with 50 HP); bleeding out = dead for the rest of the run; everyone down = defeat.

const SEND_HZ := 20.0
const SNAP_HZ := 15.0
const REVIVE_T := 2.5
const REVIVE_R := 2.5
const BLEED_T := 30.0
const COLS := [Color(1.0, 0.55, 0.2), Color(0.35, 0.65, 1.0), Color(0.45, 0.85, 0.6), Color(0.84, 0.55, 1.0), Color(1.0, 0.82, 0.3), Color(1.0, 0.45, 0.5)]

var main: Node3D
var player: PlayerBody
var zones: ZoneGates
var puppets := {}                 # peer id -> RemotePlayer (clients: also the host's AI squad mates, id -n)
var ais := {}                     # host: AI id -> CoopBot
var zmap := {}                    # net id -> zombie (host: Zombie / BossBase, client: NetZombie)
var _next_id := 1
var _send_t := 0.0
var _snap_t := 0.0
var _w_t := 0.0
var _bar: BossBar
var downed := false
var dead := false
var _bleed := 0.0
var _revive := 0.0
var _hud: Label
var _rev_bar: ColorRect
var _rev_back: ColorRect
var _ended := false

func setup(m: Node3D, p: PlayerBody, zg: ZoneGates) -> NetGame:
	main = m; player = p; zones = zg
	name = "NetGame"
	return self

func _ready() -> void:
	Net.game = self
	var ids := Net.lobby.keys(); ids.sort()
	for i in ids.size():
		var id: int = ids[i]
		if id == Net.me(): continue
		var rp := RemotePlayer.new().setup(id, Net.lobby[id], COLS[i % COLS.size()])
		main.add_child(rp)
		rp.global_position = player.global_position + Vector3(1.2 * (i + 1), 0, 0.8)
		puppets[id] = rp
	# spread the squad around the start point
	player.global_position += Vector3(1.2 * ids.find(Net.me()), 0, 0)
	# AI squad mates the host added in the room: real bots on the host, puppets everywhere else
	var bots: Array = Net.bots()
	for k in bots.size():
		var aid := k + 1
		var start: Vector3 = main.player.global_position + Vector3(-1.2 * aid, 0, -1.0)
		if Net.is_host():
			var cb := CoopBot.new(); cb.ai_id = aid; cb.bot_name = "AI %d" % aid; cb.diff = String(Net.settings.get("ai_diff", Net.settings.get("diff", "reg")))
			cb.on_shot = func(b: CoopBot, a: Vector3, e: Vector3) -> void: Net.a_shot.rpc(b.ai_id, a, e)
			main.add_child(cb); cb.global_position = start
			ais[aid] = cb
		else:
			var body: String = ["rookie", "scout", "tech", "sniper", "heavy"][(aid - 1) % 5]
			var rp := RemotePlayer.new().setup(-aid, {"name": "AI %d" % aid, "body": body, "load": ["m4"]}, Color(0.75, 0.8, 0.85))
			main.add_child(rp); rp.global_position = start
			puppets[-aid] = rp
	var layer := CanvasLayer.new(); layer.layer = 7; add_child(layer)
	_hud = Label.new(); _hud.add_theme_font_size_override("font_size", 30)
	_hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9)); _hud.add_theme_constant_override("outline_size", 8)
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _hud.anchor_left = 0.0; _hud.anchor_right = 1.0; _hud.anchor_top = 0.58; _hud.anchor_bottom = 0.58
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(_hud)
	_rev_back = ColorRect.new(); _rev_back.color = Color(0.05, 0.06, 0.07, 0.8); _rev_back.anchor_left = 0.5; _rev_back.anchor_right = 0.5
	_rev_back.anchor_top = 0.64; _rev_back.anchor_bottom = 0.64; _rev_back.offset_left = -180; _rev_back.offset_right = 180; _rev_back.offset_bottom = 14
	_rev_back.visible = false; layer.add_child(_rev_back)
	_rev_bar = ColorRect.new(); _rev_bar.color = Color(0.45, 0.85, 0.6); _rev_bar.position = Vector2(2, 2); _rev_bar.size = Vector2(0, 10); _rev_back.add_child(_rev_bar)
	if Net.is_host():
		for z in main.get_tree().get_nodes_in_group("zombie"): reg_zombie(z)

func peer_left(id: int) -> void:
	if not puppets.has(id): return
	if Net.is_host() and not _ended and not Controls.game_over:
		get_tree().create_timer(TAKEOVER_T).timeout.connect(_takeover.bind(id))    # an AI takes the place after a short wait
		return
	(puppets[id] as Node).queue_free(); puppets.erase(id)

## host: a teammate who dropped out of the match -> an AI squad mate where they stood (every phone re-labels the puppet)
const TAKEOVER_T := 5.0
func _takeover(id: int) -> void:
	if not puppets.has(id): return
	var rp: RemotePlayer = puppets[id]
	puppets.erase(id)
	if _ended or Controls.game_over or not is_instance_valid(rp):
		if is_instance_valid(rp): rp.queue_free()
		return
	var aid := 1
	for k in ais: aid = maxi(aid, int(k) + 1)
	var nm := "AI (%s)" % rp.pname
	var cb := CoopBot.new(); cb.ai_id = aid; cb.bot_name = nm; cb.diff = String(Net.settings.get("ai_diff", Net.settings.get("diff", "reg")))
	cb.on_shot = func(b: CoopBot, a: Vector3, e: Vector3) -> void: Net.a_shot.rpc(b.ai_id, a, e)
	main.add_child(cb); cb.global_position = rp.global_position + Vector3(0, 0.2, 0)
	ais[aid] = cb
	rp.queue_free()
	Net.h_event.rpc("takeover", [id, aid, nm])

# ================================================================== players
func _physics_process(dt: float) -> void:
	_send_t -= dt
	if _send_t <= 0.0 and is_instance_valid(player):
		_send_t = 1.0 / SEND_HZ
		var flags := (1 if player.crouched else 0) | (2 if Controls.fire_held and not downed and not dead else 0) \
			| (4 if downed else 0) | (8 if dead else 0) | (16 if player.is_on_floor() else 0)
		var loco := clampf(Vector2(player.velocity.x, player.velocity.z).length() / 5.0, 0.0, 1.0)
		Net.p_state.rpc(PackedFloat32Array([player.global_position.x, player.global_position.y, player.global_position.z,
			player.rotation.y, player.aim_pitch, loco, flags, Controls.hp]), Controls.weapon_id)
	_downed_tick(dt)
	if Net.is_host():
		_host_tick(dt)
		if _send_t == 1.0 / SEND_HZ:                   # (same 20 Hz beat as my own report)
			for aid in ais:
				var cb: CoopBot = ais[aid]
				if is_instance_valid(cb): Net.a_state.rpc(aid, cb.report(), cb.wid)

func on_player_state(id: int, d: PackedFloat32Array, w: String) -> void:
	if puppets.has(id): (puppets[id] as RemotePlayer).state(d, w)

func on_player_shot(id: int, a: Vector3, b: Vector3) -> void:
	if puppets.has(id): (puppets[id] as RemotePlayer).shot(a, b)

func on_player_event(_id: int, kind: String, a: Array) -> void:
	match kind:
		"nade": NetFx.play_world(main, ["nade", a[0], a[1], a[2] if a.size() > 2 else "frag"])
		"lob": NetFx.play_world(main, ["lob", a[0], a[1], a[2]])
		"medic": MediPulse.apply(main, a[0], int(a[1]), bool(a[2]))        # a teammate's (or an AI's) heal pulse

## zombies on the host hit this phone's player
func on_damage(dmg: int, shove: Vector3) -> void:
	if not is_instance_valid(player) or downed or dead: return
	if dmg > 0: player.hit(dmg, false, null)
	if shove.length() > 0.01: player.shove = shove

## all the players a zombie on the host may go for (alive, not downed)
func targets() -> Array:
	var out := []
	if is_instance_valid(player) and player.alive and not downed and not dead: out.append(player)
	for id in puppets:
		var rp: RemotePlayer = puppets[id]
		if rp.alive: out.append(rp)
	for aid in ais:
		var cb: CoopBot = ais[aid]
		if is_instance_valid(cb) and cb.alive: out.append(cb)
	return out

func nearest(pos: Vector3) -> Node3D:
	var best: Node3D = null; var bd := INF
	for t in targets():
		var d := (t as Node3D).global_position.distance_squared_to(pos)
		if d < bd: bd = d; best = t
	return best

# ---- spectating (dead in co-op): the camera follows a teammate who is still up, the fire button cycles
var spec: Node3D = null
var _spec_fire_was := false
func _spec_mates() -> Array:
	var out := []
	for id in puppets:
		var rp: RemotePlayer = puppets[id]
		if is_instance_valid(rp) and (rp.alive or rp.downed): out.append(rp)
	for aid in ais:
		var cb: CoopBot = ais[aid]
		if is_instance_valid(cb) and (cb.alive or cb.downed): out.append(cb)
	out.sort_custom(func(a, b): return a.alive and not b.alive)          # mates who are up first
	return out
func _spec_name() -> String:
	if spec is RemotePlayer: return (spec as RemotePlayer).pname
	if spec is CoopBot: return (spec as CoopBot).bot_name
	return ""
## true = the camera is placed here (the caller skips the normal follow)
func spectate(cam: Camera3D) -> bool:
	if not dead:
		if spec:
			spec = null
			var vm0 := cam.get_node_or_null("ViewModel")
			if vm0: vm0.visible = true
		return false
	var mates := _spec_mates()
	if mates.is_empty(): spec = null; return false
	if spec == null or not is_instance_valid(spec) or not mates.has(spec): spec = mates[0]
	var press := Controls.fire_held and not _spec_fire_was
	_spec_fire_was = Controls.fire_held
	if press and mates.size() > 1:
		spec = mates[(mates.find(spec) + 1) % mates.size()]
		Sfx.play("ui")
	var vm := cam.get_node_or_null("ViewModel")
	if vm: vm.visible = false
	var back := spec.global_transform.basis.z; back.y = 0.0
	back = back.normalized() if back.length() > 0.01 else Vector3.BACK
	var pivot := spec.global_position + Vector3(0, 1.4, 0)
	var want := spec.global_position + back * 3.8 + Vector3(0, 2.4, 0)
	var q := PhysicsRayQueryParameters3D.create(pivot, want); q.collision_mask = 1        # walls pull the camera in
	var h := cam.get_world_3d().direct_space_state.intersect_ray(q)
	if h: want = (h["position"] as Vector3) + (pivot - want).normalized() * 0.3
	cam.near = 0.05
	cam.global_position = want if h else cam.global_position.lerp(want, 0.1)
	cam.look_at(spec.global_position + Vector3(0, 1.3, 0), Vector3.UP)
	cam.fov = 65.0
	return true

# ---- downed / revive (each phone handles its own player; teammates are seen through their puppets)
func player_fell() -> void:
	if downed or dead: return
	downed = true; _bleed = BLEED_T; _revive = 0.0
	player.alive = false
	if player._soldier: player._soldier.set_dead(true)
	Sfx.play("die")

## 메디 펄스 Lv5: a pulse got me up
func revive_me(hp: int) -> void:
	if not downed: return
	downed = false; player.alive = true; Controls.hp = clampi(hp, 1, Controls.hp_max); player.invuln_t = 1.5; _revive = 0.0
	if player._soldier: player._soldier.set_dead(false)

func _downed_tick(dt: float) -> void:
	if not is_instance_valid(player): return
	var txt := ""
	_rev_back.visible = false
	if downed:
		_bleed -= dt
		var helper := false
		for id in puppets:
			var rp: RemotePlayer = puppets[id]
			if rp.alive and rp.global_position.distance_to(player.global_position) < REVIVE_R: helper = true
		for aid in ais:
			var cb: CoopBot = ais[aid]
			if is_instance_valid(cb) and cb.alive and cb.global_position.distance_to(player.global_position) < REVIVE_R: helper = true
		_revive = _revive + dt if helper else maxf(0.0, _revive - dt * 2.0)
		txt = Lang.t("쓰러짐 · 동료를 기다리는 중 %d초") % ceili(_bleed) if not helper else "부활 중…"
		_rev_back.visible = _revive > 0.0; _rev_bar.size.x = 356.0 * clampf(_revive / REVIVE_T, 0.0, 1.0)
		if _revive >= REVIVE_T:
			downed = false; player.alive = true; Controls.hp = 50; player.invuln_t = 1.5
			if player._soldier: player._soldier.set_dead(false)
			Sfx.play("ui")
		elif _bleed <= 0.0:
			downed = false; dead = true
			txt = "사망 · 동료가 버티면 다음 판에"
	elif dead:
		txt = (Lang.t("관전 중: %s · 사격 버튼으로 교체") % _spec_name()) if spec else "사망 · 관전 중"
	else:
		# helping: a downed teammate next to me
		for id in puppets:
			var rp: RemotePlayer = puppets[id]
			if rp.downed and rp.global_position.distance_to(player.global_position) < REVIVE_R:
				txt = Lang.t("%s 부활 중…") % rp.pname; break
	_hud.text = txt
	_hud.add_theme_color_override("font_color", Color(1, 0.45, 0.4) if downed or dead else Color(0.55, 1, 0.6))
	# everyone down / dead -> defeat (the host decides)
	if Net.is_host() and not _ended and not Controls.game_over and not RescueEscape.active:
		var any_up := player.alive and not downed and not dead
		for id in puppets:
			if (puppets[id] as RemotePlayer).alive: any_up = true
		for aid in ais:
			if is_instance_valid(ais[aid]) and (ais[aid] as CoopBot).alive: any_up = true
		if not any_up:
			_end(false)

# ================================================================== host
func reg_zombie(z: Node) -> void:
	if not Net.is_host() or z is NetZombie or z.get("net_id") == null: return
	if int(z.net_id) != 0: return
	z.net_id = _next_id; _next_id += 1
	zmap[z.net_id] = z
	var title: String = z.title if z is BossBase else ""
	Net.z_spawn.rpc(z.net_id, z.body_id, z.body_scale, (z as Node3D).global_position, title)

func zombie_event(z: Node, kind: String, a := []) -> void:
	if Net.is_host() and int(z.get("net_id")) != 0:
		Net.z_event.rpc(z.net_id, kind, a)
		if kind == "die": zmap.erase(z.net_id)

var dbg_hits := 0
func on_zhit(sender: int, id: int, kind: String, a: Array) -> void:
	dbg_hits += 1
	if not zmap.has(id): return
	var z = zmap[id]
	if not is_instance_valid(z) or z._dead: return
	var by: Node = puppets.get(sender, null)
	match kind:
		"hit": z.hit(int(a[0]), bool(a[1]), by)
		"burn": z.burn(float(a[0]), float(a[1]), by)
		"stun": z.stun(float(a[0]))
		"knock": z.knock(a[0], float(a[1]))
		"slow": z.slow(float(a[0]), float(a[1]))
		"chill": z.chill(float(a[0]), float(a[1]), float(a[2]))
		"freeze": z.freeze(float(a[0]), float(a[1]))
		"lure": z.lure(a[0], float(a[1]))

func _host_tick(dt: float) -> void:
	_snap_t -= dt
	if _snap_t <= 0.0 and not zmap.is_empty():
		_snap_t = 1.0 / SNAP_HZ
		var d := PackedFloat32Array()
		for id in zmap:
			var z = zmap[id]
			if not is_instance_valid(z): continue
			var p: Vector3 = z.global_position
			var frac: float = z.hp_frac() if z is BossBase else 1.0
			d.append_array([id, p.x, p.y, p.z, z.rotation.y, clampf(Vector2(z.velocity.x, z.velocity.z).length() / 4.0, 0.0, 0.9), frac])
		Net.z_snap.rpc(d)
	_w_t -= dt
	if _w_t <= 0.0:
		_w_t = 0.25
		Net.w_state.rpc([Controls.wave, Controls.wave_total, Controls.prep_left, Controls.zombies_left, Controls.cleared])
	if Controls.game_over and not _ended: _end(Controls.victory)

## points earned on the host go to everyone (each spends their own in the upgrade shop)
func earn(n: int) -> void:
	if Net.is_host(): Net.h_event.rpc("earn", [n])

func zone_opened(wave: int) -> void:
	if Net.is_host(): Net.h_event.rpc("zone", [wave])

func credit(by: Node, head: bool, at := Vector3.ZERO) -> void:
	if by is RemotePlayer: Net.h_event.rpc_id((by as RemotePlayer).peer, "kill", [head])
	# everyone else sees the killer's kill effect where the zombie fell (the host played its own already)
	var killer := (by as RemotePlayer).peer if by is RemotePlayer else 1
	if by is RemotePlayer or by == player: Net.h_event.rpc("killfx", [killer, at])
	if by is RemotePlayer: _play_killfx(killer, at)

func _end(win: bool) -> void:
	_ended = true
	if OS.get_environment("COOP_DEBUG") != "":
		var ps := []
		for id in puppets: ps.append([id, puppets[id].alive, puppets[id].downed])
		print("END win=", win, " me alive ", player.alive, " downed ", downed, " game_over ", Controls.game_over, " puppets ", ps)
	Net.h_event.rpc("end", [win])
	if not Controls.game_over: Controls.end_run(win)

# ================================================================== client
func on_zspawn(id: int, body: String, scale: float, pos: Vector3, title: String) -> void:
	var z := NetZombie.new(); z.net_id = id; z.body_id = body; z.body_scale = scale; z.title = title
	z.position = pos
	main.add_child(z)
	zmap[id] = z
	if title != "":
		if _bar == null: _bar = BossBar.new(); main.add_child(_bar)
		_bar.add_boss(z, title)          # (its roar: NetZombie._ready, the boss's own)

func on_zsnap(d: PackedFloat32Array) -> void:
	var i := 0
	while i + 6 < d.size():
		var id := int(d[i])
		if zmap.has(id) and is_instance_valid(zmap[id]):
			(zmap[id] as NetZombie).snap(Vector3(d[i + 1], d[i + 2], d[i + 3]), d[i + 4], d[i + 5], d[i + 6])
		i += 7

func on_zevent(id: int, kind: String, a: Array) -> void:
	if not zmap.has(id) or not is_instance_valid(zmap[id]): return
	(zmap[id] as NetZombie).event(kind, a)
	if kind == "die": zmap.erase(id)

func on_wstate(d: Array) -> void:
	if Net.is_host(): return
	Controls.wave = int(d[0]); Controls.wave_total = int(d[1]); Controls.prep_left = float(d[2])
	Controls.zombies_left = int(d[3]); Controls.cleared = bool(d[4])

func on_hevent(kind: String, a: Array) -> void:
	match kind:
		"takeover":                                   # a player dropped out: their puppet now shows the AI in their place
			var id := int(a[0]); var aid := int(a[1])
			if puppets.has(id):
				var rp: RemotePlayer = puppets[id]; puppets.erase(id)
				rp.peer = -aid; rp.pname = String(a[2]); puppets[-aid] = rp
				if rp._tag: rp._tag.text = rp.pname
		"earn": Controls.points += int(a[0])
		"zone": if zones: zones.open_for_wave(int(a[0]))
		"kill":
			Controls.kills += 1
			if bool(a[0]): Controls.headshots += 1
		"end":
			_ended = true
			if bool(a[0]) and RescueEscape.active: return      # our own rescue scene ends the run when it is over
			if not Controls.game_over: Controls.end_run(bool(a[0]))
		"fx": NetFx.play_world(main, a)
		"killfx": _play_killfx(int(a[0]), a[1])

func _play_killfx(killer: int, at: Vector3) -> void:
	var id := Profile.equipped("killfx") if killer == Net.me() else String(Net.lobby.get(killer, {}).get("killfx", "kill_none"))
	if id == "kill_none" or id == "": return
	FxCos.kill(id, main, at, Color(0.35, 0.55, 0.28))
