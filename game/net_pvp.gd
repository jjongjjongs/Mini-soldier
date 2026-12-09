class_name NetPvP
extends Node
## LAN PvP glue for the team modes (팀 데스매치 now; 데스매치 / 폭파미션 build on it). One per match scene.
##  every phone: moves its own soldier and reports it 20x a second; everyone else (humans and the host's AI) is a
##             RemotePlayer in "combat" role - a target with a collider, a team, a name tag
##  hits:      judged on the shooter's phone. A hit on a puppet goes to the host, which applies it to whoever that is:
##             its own player, one of its AI, or (forwarded) another phone's player.
##  deaths:    each phone notices its own death and tells the host who did it; the host keeps the score, credits kills,
##             ends the match for everyone. The host's AI are real bots there and puppets elsewhere (id -n).

const SEND_HZ := 20.0
const BLUE_TAG := Color(0.45, 0.7, 1.0)
const RED_TAG := Color(1.0, 0.5, 0.42)

var scene: Node                        # the mode scene: _on_died, _make_bot, spawn_for, net_score / net_set_score, net_end, _over
var ffa := false                       # 데스매치: everyone for themselves (team -1)
var player: PlayerBody
var puppets := {}                      # key (peer id, or -AI id) -> RemotePlayer
var bots := {}                         # host: AI id -> BotPlayer
var _send_t := 0.0
var _score_t := 0.0

## lobby team 0 is 블루 in the room; the scene's BLUE constant is 1
static func scene_team(lobby_team: int) -> int: return 1 if lobby_team == 0 else 0

func setup(sc: Node, p: PlayerBody) -> NetPvP:
	scene = sc; player = p; name = "NetPvP"
	return self

func _ready() -> void:
	Net.game = self
	ffa = Net.teams() < 2
	var me_team := -1 if ffa else scene_team(int(Net.lobby.get(Net.me(), {}).get("team", 0)))
	var ids := Net.lobby.keys(); ids.sort()
	for id in ids:
		if id == Net.me(): continue
		var t := -1 if ffa else scene_team(int(Net.lobby[id].get("team", 0)))
		var rp := RemotePlayer.new().setup(id, Net.lobby[id], Color(1.0, 0.75, 0.4) if ffa else (BLUE_TAG if t == 1 else RED_TAG))
		rp.combat = true; rp.team = t; rp.ally = not ffa and t == me_team; rp.use_pvp_load = true
		scene.add_child(rp); rp.global_position = scene.spawn_for(t)
		puppets[id] = rp
	var bl: Array = Net.bots()
	for k in bl.size():
		var aid := k + 1
		var t := -1 if ffa else scene_team(int(bl[k]["team"]))
		var tagc := Color(0.8, 0.8, 0.8) if ffa else (BLUE_TAG if t == 1 else RED_TAG)
		if Net.is_host():
			var b: BotPlayer = scene._make_bot(t, "AI %d" % aid, Color(0.6, 0.6, 0.62) if ffa else (Color(0.33, 0.55, 0.88) if t == 1 else Color(0.86, 0.40, 0.33)), aid)
			bots[aid] = b
		else:
			var body: String = Soldier.CLASSES[(aid - 1) % Soldier.CLASSES.size()]
			var rp2 := RemotePlayer.new().setup(-aid, {"name": "AI %d" % aid, "body": body, "load": ["m4"]}, tagc)
			rp2.combat = true; rp2.team = t; rp2.ally = not ffa and t == me_team
			scene.add_child(rp2); rp2.global_position = scene.spawn_for(t)
			puppets[-aid] = rp2

func peer_left(id: int) -> void:
	if not puppets.has(id): return
	if Net.is_host() and not _over_of(scene):
		get_tree().create_timer(5.0).timeout.connect(_takeover.bind(id))    # a bot takes the place after a short wait
		return
	(puppets[id] as Node).queue_free(); puppets.erase(id)

## host: a player who dropped out -> a bot of their team (every phone re-labels the puppet)
func _takeover(id: int) -> void:
	if not puppets.has(id): return
	var rp: RemotePlayer = puppets[id]
	puppets.erase(id)
	if _over_of(scene) or not is_instance_valid(rp):
		if is_instance_valid(rp): rp.queue_free()
		return
	var aid := 1
	for k in bots: aid = maxi(aid, int(k) + 1)
	aid = maxi(aid, Net.bots().size() + 1)
	var nm := "AI (%s)" % rp.pname
	var t := rp.team
	var b: BotPlayer = scene._make_bot(t, nm, Color(0.6, 0.6, 0.62) if ffa else (Color(0.33, 0.55, 0.88) if t == 1 else Color(0.86, 0.40, 0.33)), aid)
	if rp.alive: b.global_position = rp.global_position + Vector3(0, 0.2, 0)
	bots[aid] = b
	rp.queue_free()
	Net.h_event.rpc("takeover", [id, aid, nm])

func key_of(n: Node) -> int:
	if n == player: return Net.me()
	if n is RemotePlayer: return (n as RemotePlayer).peer
	if n is BotPlayer and Net.is_host():
		for aid in bots: if bots[aid] == n: return -aid
	return 0

func node_of(k: int) -> Node:
	if k == Net.me(): return player
	if puppets.has(k): return puppets[k]
	if k < 0 and bots.has(-k): return bots[-k]
	return null

# ------------------------------------------------------------------ per frame
func _physics_process(dt: float) -> void:
	_send_t -= dt
	if _send_t <= 0.0 and is_instance_valid(player):
		_send_t = 1.0 / SEND_HZ
		var flags := (1 if player.crouched else 0) | (2 if Controls.fire_held and player.alive else 0) | (8 if not player.alive else 0) | (16 if player.is_on_floor() else 0)
		Net.p_state.rpc(PackedFloat32Array([player.global_position.x, player.global_position.y, player.global_position.z,
			player.rotation.y, player.aim_pitch, clampf(Vector2(player.velocity.x, player.velocity.z).length() / 5.0, 0.0, 1.0), flags, Controls.hp]), Controls.weapon_id)
		if Net.is_host():
			for aid in bots:
				var b: BotPlayer = bots[aid]
				if not is_instance_valid(b): continue
				var bf := (8 if not b.alive else 0) | (16 if b.is_on_floor() else 0)
				Net.a_state.rpc(aid, PackedFloat32Array([b.global_position.x, b.global_position.y, b.global_position.z, b.rotation.y, 0.0,
					clampf(Vector2(b.velocity.x, b.velocity.z).length() / 5.0, 0.0, 1.0), bf, b.hp]), b.wid)
	if Net.is_host():
		_score_t -= dt
		if _score_t <= 0.0:
			_score_t = 0.5
			Net.h_event.rpc("score", scene.net_score())

func on_player_state(id: int, d: PackedFloat32Array, w: String) -> void:
	if puppets.has(id): (puppets[id] as RemotePlayer).state(d, w)

func on_player_shot(id: int, a: Vector3, b: Vector3) -> void:
	if puppets.has(id): (puppets[id] as RemotePlayer).shot(a, b)

## a hit landed on puppet `k` on this phone
func route_hit(k: int, dmg: int, head: bool, attacker: Node) -> void:
	if Net.is_host():
		# the host's own player / AI shot a teammate-phone's soldier: forward the damage to that phone
		if k > 0: Net.pvp_damage.rpc_id(k, dmg, head, key_of(attacker))
	elif attacker == player:
		Net.pvp_hit.rpc_id(1, k, dmg, head)

## host: a client says it hit `k`
func on_pvp_hit(sender: int, k: int, dmg: int, head: bool) -> void:
	var by: Node = puppets.get(sender, null)
	if k == 1: player.hit(dmg, head, by)
	elif k < 0 and bots.has(-k): (bots[-k] as BotPlayer).hit(dmg, head, by)
	elif k > 1: Net.pvp_damage.rpc_id(k, dmg, head, sender)

## this phone's player was hit by `attacker_key` (judged on the shooter's phone)
func on_pvp_damage(dmg: int, head: bool, attacker_key: int) -> void:
	if is_instance_valid(player): player.hit(dmg, head, node_of(attacker_key))

## this phone's player died: tell the host who did it (it keeps the score)
func i_died(attacker: Node) -> void:
	if not Net.is_host(): Net.p_event.rpc_id(1, "died", [key_of(attacker)])

static func _over_of(sc: Node) -> bool:
	return bool(sc.get("_over")) if "_over" in sc else sc.get("state") == "over"

func on_player_event(sender: int, kind: String, a: Array) -> void:
	if scene.has_method("net_player_event"): scene.net_player_event(sender, kind, a)
	match kind:
		"died":
			if Net.is_host() and puppets.has(sender):
				scene._on_died(node_of(int(a[0])), puppets[sender])
		"nade": NetFx.play_world(scene, ["nade", a[0], a[1], a[2] if a.size() > 2 else "frag"])

## host: credit a kill to a phone's player
func credit(attacker: Node) -> void:
	if Net.is_host() and attacker is RemotePlayer and (attacker as RemotePlayer).peer > 0:
		Net.h_event.rpc_id((attacker as RemotePlayer).peer, "kill", [false])

## host: the match is over - `winner` is a team (team modes) or a player key (데스매치)
func end_match(winner: int) -> void:
	if Net.is_host(): Net.h_event.rpc("end", [winner])

func name_of(k: int) -> String:
	if k == Net.me(): return "나"
	if k < 0 and bots.has(-k) and is_instance_valid(bots[-k]): return String((bots[-k] as BotPlayer).bot_name)
	if k < 0: return String(puppets[k].pname) if puppets.has(k) else "AI %d" % -k
	return String(Net.lobby.get(k, {}).get("name", "?"))

func on_hevent(kind: String, a: Array) -> void:
	match kind:
		"takeover":
			var id := int(a[0]); var aid := int(a[1])
			if puppets.has(id):
				var rp: RemotePlayer = puppets[id]; puppets.erase(id)
				rp.peer = -aid; rp.pname = String(a[2]); puppets[-aid] = rp
				if rp._tag: rp._tag.text = rp.pname
		"score": scene.net_set_score(a)
		"kill":
			Controls.kills += 1
			Missions.add("kill")
		"end":
			if not _over_of(scene): scene.net_end(int(a[0]))
		_:
			if scene.has_method("net_event"): scene.net_event(kind, a)

func on_damage(_dmg: int, _shove: Vector3) -> void: pass
func on_wstate(_d: Array) -> void: pass
