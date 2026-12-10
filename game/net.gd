extends Node
## Autoload "Net": LAN co-op survival (2..6 players on the same Wi-Fi / hotspot, no internet).
## ENet, host-authoritative: the host runs the waves, zombies and bosses; every player moves and aims its own
## soldier and reports where it is; shots on a zombie are sent to the host, damage to a player is sent to it.
## Discovery: the host broadcasts a small UDP beacon on the LAN every second; a 4-letter room code
## (the host's address) is the fallback when a router / phone filters broadcasts.
## In a match the scene's NetGame node does the per-frame work; RPCs live here (same path on every peer).

const PORT := 27460
const BEACON_PORT := 27461
const MAX_PLAYERS := 6
const CODE_CHARS := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"

signal lobby_changed
signal rooms_changed
signal failed(msg: String)
signal left(msg: String)

var mode := "off"                 # off | host | client
var lobby := {}                   # peer id -> {"name", "ready", "load": [primary, secondary, melee], "body", "skin"}
## mode: coop (survival) | tdm | dm | bomb; bots: AI players the host added ([{"team": 0/1}]), diff = their difficulty
var settings := {"mode": "coop", "map": "ruins", "diff": "reg", "waves": 10, "bots": []}
const MODES := {"coop": {"name": "협동 서바이벌", "sub": "2~6명 · 좀비 방어", "scene": "res://Main.tscn", "teams": 1, "cap": 6, "ready": true},
	"dm": {"name": "데스매치", "sub": "개인전 · 최대 12명", "scene": "res://Deathmatch.tscn", "teams": 1, "cap": 12, "ready": true},
	"tdm": {"name": "팀 데스매치", "sub": "최대 6 vs 6", "scene": "res://TeamDeathmatch.tscn", "teams": 2, "cap": 6, "ready": true},
	"bomb": {"name": "폭파미션", "sub": "최대 6 vs 6 · 설치/해체", "scene": "res://BombMode.tscn", "teams": 2, "cap": 6, "ready": true}}
var rooms := {}                   # host ip -> {"name", "map", "diff", "waves", "count", "playing", "t"}
var playing := false
var game: Node = null             # NetGame of the running match
var _beacon: PacketPeerUDP
var _listen: PacketPeerUDP
var _beacon_t := 0.0

var solo := false          # 싱글 서바이벌 + AI 대원: an offline "room" of one, so the co-op AI (revive, medic, scaling) runs alone

func active() -> bool: return mode != "off"
func is_host() -> bool: return mode == "host"
func me() -> int: return multiplayer.get_unique_id() if active() else 1
func count() -> int: return maxi(1, lobby.size() + settings.get("bots", []).size()) if active() else 1      # humans + AI
func bots() -> Array: return settings.get("bots", []) if active() else []
## everyone on a team (humans + AI) - for capacity checks
func team_count(t: int) -> int:
	var n := 0
	for id in lobby: if int(lobby[id].get("team", 0)) == t: n += 1
	for b in bots(): if int(b["team"]) == t: n += 1
	return n
func cap() -> int: return int(MODES[settings.get("mode", "coop")]["cap"])
func teams() -> int: return int(MODES[settings.get("mode", "coop")]["teams"])

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _reset(); failed.emit("방에 연결하지 못했어요"))
	multiplayer.server_disconnected.connect(func() -> void:
		var was_playing := playing
		_reset(); left.emit("방장과 연결이 끊어졌어요")
		if was_playing: get_tree().change_scene_to_file("res://Menu.tscn"))

static func _zload() -> Array:
	return (Controls.loadout if Controls.zmode else Controls.zloadout).duplicate()
static func _pload() -> Array:
	var l: Array = Controls._pvp_loadout if Controls.zmode else Controls.loadout
	return (l if l.size() == 3 else ["m4", "pistol", "knife"]).duplicate()

func _my_entry() -> Dictionary:
	return {"name": Profile.nick(), "ready": false, "load": _zload(), "pload": _pload(), "fin": _finishes(), "mlv": Profile.wlevel("medic"),
		"body": Profile.equipped("body").substr(5), "skin": Profile.equipped("skin"), "skin_data": Workshop.get_item(Profile.equipped("skin")).get("data", {}), "fx_data": _fx_data(), "gun_data": GunKit.mine_in(_zload() + _pload()), "gear": Profile.equipped("gear").substr(5),
		"wfx": Profile.equipped("wfx"), "cfx": Profile.equipped("cfx"), "suit": Profile.equipped("suit"), "kit": Profile.equipped("kit"),
		"tracer": Profile.equipped("tracer"), "killfx": Profile.equipped("killfx"), "bomb": Profile.equipped("bomb"),
		"trail": Profile.equipped("trail"), "ctr": _counters()}

## the guns I carry that wear a kill counter, with their counts
static func _counters() -> Dictionary:
	var out := {}
	for w in _zload() + _pload():
		if CosX.counter_on(String(w)): out[String(w)] = CosX.kills(String(w))
	return out

## effects I made in 제작 and wear (id -> data): the others' phones need them to draw them
static func _fx_data() -> Dictionary:
	var out := {}
	for c in ["wfx", "cfx", "killfx"]:
		var id := Profile.equipped(c)
		if Workshop.is_ws(id): out[id] = Workshop.get_item(id).get("data", {})
	return out

## the finish each weapon I can carry wears (shop finish, or mastery gold)
static func _finishes() -> Dictionary:
	var out := {}
	for w in Weapons.ORDER_PRIMARY + Weapons.ORDER_SECONDARY + Weapons.ORDER_MELEE + Weapons.ORDER_ZOMBIE:
		out[w] = "fin_gold" if Profile.finish_for(w) == Profile.GOLD else Profile.equipped("finish")
	if out.is_empty(): out["*"] = Profile.equipped("finish")
	return out

# ------------------------------------------------------------------ room lifecycle
func host_room() -> bool:
	_reset()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_PLAYERS - 1) != OK:
		failed.emit("방을 만들 수 없어요 (네트워크 확인)"); return false
	multiplayer.multiplayer_peer = peer
	mode = "host"
	lobby = {1: _my_entry()}
	lobby[1]["ready"] = true; lobby[1]["team"] = 0
	settings = {"mode": "coop", "map": Controls.sel_map if Controls.sel_map in ["ruins", "reststop", "school", "bridge"] else "ruins", "diff": Controls.bot_diff, "waves": Controls.wave_mode, "bots": []}
	_beacon = PacketPeerUDP.new(); _beacon.set_broadcast_enabled(true)
	_beacon.set_dest_address("255.255.255.255", BEACON_PORT)
	lobby_changed.emit()
	return true

## 싱글 서바이벌 with AI squad mates: no network, no beacon, nobody can join; the co-op match code runs for me + the AI
func solo_start(mates: int, ai_diff: String) -> void:
	_reset()
	mode = "host"; solo = true
	lobby = {1: _my_entry()}
	lobby[1]["ready"] = true; lobby[1]["team"] = 0
	var bl := []
	for i in clampi(mates, 0, 5): bl.append({"team": 0})
	settings = {"mode": "coop", "map": Controls.sel_map, "diff": Controls.bot_diff, "ai_diff": ai_diff, "waves": Controls.wave_mode, "bots": bl}
	start_match()

## 싱글 + AI: 다시 시작 = the same settings again
func solo_restart() -> void:
	playing = false; game = null
	start_match()

func join(ip: String) -> void:
	browse_stop()
	_reset()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, PORT) != OK:
		failed.emit("방에 연결하지 못했어요"); return
	multiplayer.multiplayer_peer = peer
	mode = "client"; _host_ip = ip

## room code: the last two bytes of the host's LAN address (the first two are the joiner's own)
func room_code() -> String:
	var ip := lan_ip()
	if ip == "": return "----"
	var p := ip.split(".")
	var v := int(p[2]) * 256 + int(p[3])
	var s := ""
	for i in 4:
		s = CODE_CHARS[v % 32] + s; v /= 32
	return s

## Tailscale (100.64.0.0/10, the same "virtual LAN" between phones anywhere): no broadcasts there, and the first
## two numbers differ per phone, so it has its own 5-letter code (the last 22 bits) - or type the 100.x address /
## the device's Tailscale name
static func ts_ip() -> String:
	for a in IP.get_local_addresses():
		if a.count(".") != 3: continue
		var p := a.split(".")
		if int(p[0]) == 100 and int(p[1]) >= 64 and int(p[1]) <= 127: return a
	return ""

func ts_code() -> String:
	var ip := ts_ip()
	if ip == "": return ""
	var p := ip.split(".")
	var v := (int(p[1]) - 64) * 65536 + int(p[2]) * 256 + int(p[3])
	var s := ""
	for i in 5:
		s = CODE_CHARS[v % 32] + s; v /= 32
	return s

## what the joiner typed -> an address: a 4-letter LAN code, a 5-letter Tailscale code, an IP, or a name
static func parse_target(text: String, mine: String) -> String:
	var t := text.strip_edges()
	if t.is_valid_ip_address(): return t
	var up := t.to_upper()
	var ok := up.length() in [4, 5]
	for ch in up: if CODE_CHARS.find(ch) < 0: ok = false
	if ok:
		var v := 0
		for ch in up: v = v * 32 + CODE_CHARS.find(ch)
		if up.length() == 5:
			if v >= 64 * 65536: return ""
			return "100.%d.%d.%d" % [64 + v / 65536, (v / 256) % 256, v % 256]
		if mine == "" or v > 65535: return ""
		var p := mine.split(".")
		return "%s.%s.%d.%d" % [p[0], p[1], v / 256, v % 256]
	if t.length() >= 2 and t.find(" ") < 0:                      # a Tailscale / host name (MagicDNS)
		var r := IP.resolve_hostname(t, IP.TYPE_IPV4)
		if r.is_valid_ip_address(): return r
	return ""

func join_code(code: String) -> bool:
	var to := parse_target(code, lan_ip())
	if to == "": return false
	join(to)
	return true

func _old_join_code(code: String) -> bool:
	code = code.strip_edges().to_upper()
	if code.length() != 4: return false
	var v := 0
	for ch in code:
		var k := CODE_CHARS.find(ch)
		if k < 0: return false
		v = v * 32 + k
	var mine := lan_ip()
	if mine == "" or v > 65535: return false
	var p := mine.split(".")
	join("%s.%s.%d.%d" % [p[0], p[1], v / 256, v % 256])
	return true

static func lan_ip() -> String:
	var best := ""
	for a in IP.get_local_addresses():
		if a.count(".") != 3 or a.begins_with("127.") or a.begins_with("169.254.") or a == ts_ip(): continue
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."): return a
		if best == "": best = a
	return best

func leave() -> void:
	_reset()
	left.emit("")

func _reset() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = "off"; lobby = {}; playing = false; game = null; solo = false
	if _beacon: _beacon.close(); _beacon = null

# ------------------------------------------------------------------ discovery
func browse_start() -> void:
	browse_stop()
	_listen = PacketPeerUDP.new()
	if _listen.bind(BEACON_PORT) != OK: _listen = null
	rooms = {}

func browse_stop() -> void:
	if _listen: _listen.close(); _listen = null

func _process(dt: float) -> void:
	if _beacon and mode == "host":
		_beacon_t -= dt
		if _beacon_t <= 0.0:
			_beacon_t = 1.0
			var info := {"g": "minisoldier", "v": 1, "name": Lang.t("%s 의 방") % Profile.nick(), "map": settings["map"], "diff": settings["diff"], "mode": settings.get("mode", "coop"),
				"waves": settings["waves"], "count": lobby.size(), "playing": playing}
			_beacon.put_packet(JSON.stringify(info).to_utf8_buffer())
	if _listen:
		var changed := false
		while _listen.get_available_packet_count() > 0:
			var pkt := _listen.get_packet()
			var ip := _listen.get_packet_ip()
			var d = JSON.parse_string(pkt.get_string_from_utf8())
			if d is Dictionary and d.get("g", "") == "minisoldier":
				d["t"] = Time.get_ticks_msec(); rooms[ip] = d; changed = true
		for ip in rooms.keys():
			if Time.get_ticks_msec() - int(rooms[ip]["t"]) > 3500: rooms.erase(ip); changed = true
		if changed: rooms_changed.emit()

# ------------------------------------------------------------------ lobby
func _on_connected() -> void:
	_hello.rpc_id(1, _my_entry())

func _on_peer_connected(_id: int) -> void:
	pass

func _on_peer_disconnected(id: int) -> void:
	if mode != "host": return
	lobby.erase(id)
	_sync_lobby.rpc(lobby, settings)
	if game: game.peer_left(id)

@rpc("any_peer", "reliable")
func _hello(entry: Dictionary) -> void:
	if mode != "host": return
	var id := multiplayer.get_remote_sender_id()
	if playing or lobby.size() >= MAX_PLAYERS:
		_kicked.rpc_id(id, "게임이 이미 시작됐어요" if playing else "방이 가득 찼어요")
		return
	entry["ready"] = false
	entry["team"] = _smaller_team()
	lobby[id] = entry
	_fit_bots()
	_sync_lobby.rpc(lobby, settings)

func _smaller_team() -> int:
	if teams() < 2: return 0
	return 0 if team_count(0) <= team_count(1) else 1

## a new player takes an AI's place when the team is full
func _fit_bots() -> void:
	for t in teams():
		while team_count(t) > cap() * (1 if teams() == 2 else 1):
			var bs: Array = settings["bots"]
			var k := -1
			for i in bs.size(): if int(bs[i]["team"]) == t: k = i
			if k < 0: break
			bs.remove_at(k)

@rpc("authority", "reliable")
func _kicked(msg: String) -> void:
	_reset(); failed.emit(msg)

@rpc("authority", "reliable", "call_local")
func _sync_lobby(l: Dictionary, s: Dictionary) -> void:
	lobby = l; settings = s
	lobby_changed.emit()

## a player changed its ready flag / loadout
func set_ready(r: bool) -> void:
	if mode == "host": lobby[1]["ready"] = true; return
	var e := _my_entry(); e.erase("ready"); e.erase("name")
	_ready_changed.rpc_id(1, r, _zload(), e)       # (looks may have changed in the shop since joining)

@rpc("any_peer", "reliable")
func _ready_changed(r: bool, load: Array, entry_update := {}) -> void:
	if mode != "host": return
	var id := multiplayer.get_remote_sender_id()
	if not lobby.has(id): return
	lobby[id]["ready"] = r; lobby[id]["load"] = load
	var me2: Dictionary = entry_update
	for k in me2: lobby[id][k] = me2[k]
	_sync_lobby.rpc(lobby, settings)

## host: change one room setting (mode / map / diff / waves); a new mode starts on its first map, players re-balanced
func set_opt(key: String, val) -> void:
	if mode != "host": return
	settings[key] = val
	if key == "mode":
		settings["map"] = SortieScreen.maps_for(mode_kind(String(val)))[0]["id"]
		settings["bots"] = []
		settings.erase("tsize")                        # 6명 (dm) means nothing for 3..6 vs (team modes)
		for id in lobby: lobby[id]["team"] = 0
		if teams() == 2:
			var ids := lobby.keys(); ids.sort()
			for i in ids.size(): lobby[ids[i]]["team"] = i % 2
	lobby[1]["load"] = _zload(); lobby[1]["pload"] = _pload()
	_sync_lobby.rpc(lobby, settings)

static func mode_kind(m: String) -> String:
	return {"coop": "survival", "tdm": "team", "dm": "dm", "bomb": "bomb"}.get(m, "survival")

## host: an AI into a free slot of team t / out again
func add_bot(t: int) -> void:
	if mode != "host" or team_count(t) >= cap(): return
	settings["bots"].append({"team": t})
	_sync_lobby.rpc(lobby, settings)
func remove_bot(t: int) -> void:
	if mode != "host": return
	var bs: Array = settings["bots"]
	for i in range(bs.size() - 1, -1, -1):
		if int(bs[i]["team"]) == t: bs.remove_at(i); break
	_sync_lobby.rpc(lobby, settings)

## anyone: move to the other team (if it has room)
func join_team(t: int) -> void:
	if mode == "host": _set_team(1, t)
	else: _want_team.rpc_id(1, t)
@rpc("any_peer", "reliable")
func _want_team(t: int) -> void:
	if mode == "host": _set_team(multiplayer.get_remote_sender_id(), t)
func _set_team(id: int, t: int) -> void:
	if not lobby.has(id) or int(lobby[id].get("team", 0)) == t: return
	if team_count(t) >= cap():                       # full: an AI there makes room, else no
		var had := false
		for i in range(settings["bots"].size() - 1, -1, -1):
			if int(settings["bots"][i]["team"]) == t: settings["bots"].remove_at(i); had = true; break
		if not had: return
	lobby[id]["team"] = t
	_sync_lobby.rpc(lobby, settings)

## kept for the old callers
func set_settings(map: String, diff: String, waves: int) -> void:
	if mode != "host": return
	settings["map"] = map; settings["diff"] = diff; settings["waves"] = waves
	set_opt("map", map)

func all_ready() -> bool:
	for id in lobby:
		if not lobby[id]["ready"]: return false
	return true

## host: everyone into the match
func start_match() -> void:
	if mode != "host" or not all_ready(): return
	lobby[1]["load"] = _zload(); lobby[1]["pload"] = _pload()
	settings.erase("map_data")
	if Workshop.is_ws(String(settings["map"])): settings["map_data"] = MapCustom.def_of(String(settings["map"]))   # my 제작 map: everyone gets it
	var mids: Array = ModelLib.used_by(settings.get("map_data", {})).filter(func(m) -> bool: return ModelLib.has(m))
	if not mids.is_empty() and not multiplayer.get_peers().is_empty():
		_send_models(mids); return                    # 내 모델 first (every phone needs the files), then the match
	_go.rpc(lobby, settings)

# ------------------------------------------------------------------ 내 모델 files to the room before a match
## The files go over their own TCP connection (port FILE_PORT; the game's ENet channel is made for small messages):
## host offers the ids (RPC) -> each client that lacks some connects, asks for them, gets [header line + bytes] per model,
## writes straight to disk, then reports done (RPC). The host waits for everyone, then starts the match.
const FILE_PORT := 27462
const SEND_PER_FRAME := 1 << 20
var _host_ip := ""
var _want := {}                  # host: peer -> [mids it lacks] (missing key = not answered yet)
var _have := {}                  # host: peer -> true when it has stored everything
var _bar: Label
var sending := false

func _progress(t: String) -> void:
	if not is_instance_valid(_bar):
		var cl := CanvasLayer.new(); cl.layer = 120; get_tree().root.add_child(cl)
		var bg := ColorRect.new(); bg.color = Color(0, 0, 0, 0.7); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); cl.add_child(bg)
		_bar = Label.new(); _bar.add_theme_font_size_override("font_size", 30); _bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _bar.grow_horizontal = Control.GROW_DIRECTION_BOTH; cl.add_child(_bar)
	_bar.text = t
func _progress_end() -> void:
	if is_instance_valid(_bar): _bar.get_parent().queue_free()

func _send_models(mids: Array) -> void:
	sending = true; _want.clear(); _have.clear()
	_progress("내 모델 확인 중…")
	var srv := TCPServer.new()
	if srv.listen(FILE_PORT) != OK: push_warning("model file port busy")
	_models_offer.rpc(mids)
	var conns := []                                   # [{peer: StreamPeerTCP, req: String, queue: [[header, path]], f, left}]
	var t := 0.0; var total := 0; var sent := 0
	for mid in mids: total += FileAccess.open(ModelLib.dir() + mid + ".glb", FileAccess.READ).get_length() if ModelLib.has(mid) else 0
	while t < 600.0:
		if srv.is_listening():
			while srv.is_connection_available(): conns.append({"s": srv.take_connection(), "req": "", "queue": [], "f": null, "left": 0})
		for c in conns:
			var sp: StreamPeerTCP = c["s"]; sp.poll()
			if sp.get_status() != StreamPeerTCP.STATUS_CONNECTED: continue
			if c["queue"].is_empty() and c["f"] == null and String(c["req"]) != "done":
				var n := sp.get_available_bytes()
				if n > 0: c["req"] = String(c["req"]) + sp.get_utf8_string(n)
				if String(c["req"]).ends_with("\n"):
					var want = JSON.parse_string(String(c["req"]).strip_edges())
					for mid in (want if want is Array else []):
						if ModelLib.has(String(mid)): c["queue"].append(String(mid))
					c["req"] = "sending"
			var budget := SEND_PER_FRAME
			while budget > 0:
				if c["f"] == null:
					if c["queue"].is_empty():
						if String(c["req"]) == "sending": c["req"] = "done"
						break
					var mid: String = c["queue"].pop_front()
					var pk := ModelLib.pack(mid)
					var f := FileAccess.open(ModelLib.dir() + mid + ".glb", FileAccess.READ)
					var head := JSON.stringify({"mid": mid, "n": f.get_length(), "json": pk["json"]}) + "\n"
					sp.put_data(head.to_utf8_buffer())
					c["f"] = f; c["left"] = f.get_length()
				var fa: FileAccess = c["f"]
				var part := fa.get_buffer(mini(int(c["left"]), mini(budget, 256 * 1024)))
				if part.is_empty(): c["f"] = null; continue
				var r := sp.put_partial_data(part)
				var wrote: int = r[1] if r[0] == OK else 0
				if wrote < part.size(): fa.seek(fa.get_position() - (part.size() - wrote))
				c["left"] = int(c["left"]) - wrote; sent += wrote; budget -= maxi(wrote, 1)
				if int(c["left"]) <= 0: c["f"] = null
				if wrote < part.size(): break
		var answered := _want.size() >= multiplayer.get_peers().size()
		if answered and _have.size() >= _want.size(): break
		if not answered and t > 20.0: break
		_progress(Lang.t("내 모델 보내는 중 %d%%") % int(100.0 * sent / maxf(total * maxi(1, _want.values().filter(func(w) -> bool: return not (w as Array).is_empty()).size()), 1.0)) if sent > 0 else "내 모델 확인 중…")
		await get_tree().process_frame; t += get_process_delta_time()
	for c in conns: (c["s"] as StreamPeerTCP).disconnect_from_host()
	srv.stop()
	_progress_end(); sending = false
	if mode == "host": _go.rpc(lobby, settings)

@rpc("authority", "reliable")
func _models_offer(mids: Array) -> void:
	var miss := mids.filter(func(m) -> bool: return not ModelLib.has(String(m)))
	_models_want.rpc_id(1, miss)
	if miss.is_empty(): return
	_progress("방장 맵의 모델 받는 중 0%")
	var sp := StreamPeerTCP.new()
	var ip := _host_ip if _host_ip != "" else "127.0.0.1"
	for i in 3:
		if sp.connect_to_host(ip, FILE_PORT) == OK: break
		await get_tree().create_timer(0.5).timeout
	var t := 0.0
	while sp.get_status() == StreamPeerTCP.STATUS_CONNECTING and t < 10.0:
		sp.poll(); await get_tree().process_frame; t += get_process_delta_time()
	if sp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_progress_end(); _models_done.rpc_id(1); return        # (the match still runs: grey boxes)
	sp.put_data((JSON.stringify(miss) + "\n").to_utf8_buffer())
	DirAccess.make_dir_recursive_absolute(ModelLib.dir())
	var head := PackedByteArray(); var cur := {}; var f: FileAccess = null
	var left := 0; var got := 0; var done := 0; var total := 0
	t = 0.0
	while done < miss.size() and t < 900.0:
		sp.poll()
		if sp.get_status() != StreamPeerTCP.STATUS_CONNECTED and sp.get_available_bytes() == 0: break
		var n := sp.get_available_bytes()
		while n > 0:
			if f == null:                                 # reading a header line
				var r := sp.get_partial_data(1)
				var b: PackedByteArray = r[1]; n -= 1
				if b.is_empty(): break
				if b[0] == 10:
					cur = JSON.parse_string(head.get_string_from_utf8()); head = PackedByteArray()
					left = int(cur["n"]); total += left
					f = FileAccess.open(ModelLib.dir() + String(cur["mid"]) + ".part", FileAccess.WRITE)
				else: head.append(b[0])
			else:
				var r := sp.get_partial_data(mini(n, left))
				var data: PackedByteArray = r[1]
				f.store_buffer(data); left -= data.size(); got += data.size(); n -= data.size()
				if left <= 0:
					f.close(); f = null
					ModelLib.store_received(String(cur["mid"]), String(cur["json"])); done += 1
		_progress(Lang.t("방장 맵의 모델 받는 중 %d%%  (%.1f MB)") % [int(100.0 * done / miss.size()) if left <= 0 else int(100.0 * (done + 1.0 - float(left) / maxf(float(cur.get("n", 1)), 1.0)) / miss.size()), got / 1048576.0])
		await get_tree().process_frame; t += get_process_delta_time()
	sp.disconnect_from_host()
	_progress_end(); _models_done.rpc_id(1)

@rpc("any_peer", "reliable")
func _models_want(miss: Array) -> void:
	_want[multiplayer.get_remote_sender_id()] = miss
	if miss.is_empty(): _have[multiplayer.get_remote_sender_id()] = true

@rpc("any_peer", "reliable")
func _models_done() -> void:
	_have[multiplayer.get_remote_sender_id()] = true

@rpc("authority", "reliable", "call_local")
func _go(l: Dictionary, s: Dictionary) -> void:
	lobby = l; settings = s
	if s.get("map_data") is Dictionary: MapCustom.defs[String(s["map"])] = s["map_data"]
	playing = true
	browse_stop()
	Controls.reset()
	var m: String = s.get("mode", "coop")
	Controls.set_zmode(m == "coop")
	Controls.sel_map = s["map"]; Controls.bot_diff = s["diff"]; Controls.wave_mode = int(s["waves"])
	get_tree().change_scene_to_file(String(MODES[m]["scene"]))

## a door opened / shut / broken on one phone (제작 maps): the same door on every other phone
@rpc("any_peer", "reliable")
func door_sync(idx: int, t: float, br: bool) -> void:
	Door.remote(idx, t, br)

## a window shattered on one phone (제작 maps): the same pane on every other phone
@rpc("any_peer", "reliable")
func glass_sync(idx: int) -> void:
	GlassPane.remote(idx)

## after a match: back to the room (the peer stays connected)
func back_to_room() -> void:
	playing = false; game = null
	for id in lobby: lobby[id]["ready"] = id == 1
	get_tree().change_scene_to_file("res://Menu.tscn")

# ------------------------------------------------------------------ in-match relays (NetGame does the work)
@rpc("any_peer", "unreliable_ordered")
func p_state(d: PackedFloat32Array, w: String) -> void:
	if game: game.on_player_state(multiplayer.get_remote_sender_id(), d, w)

## one shot of a teammate: muzzle -> where it landed (their tracer style is in the lobby entry)
@rpc("any_peer", "unreliable")
func p_shot(a: Vector3, b: Vector3) -> void:
	if game: game.on_player_shot(multiplayer.get_remote_sender_id(), a, b)

## co-op AI squad mates (host -> clients)
@rpc("authority", "unreliable_ordered")
func a_state(id: int, d: PackedFloat32Array, w: String) -> void:
	if game: game.on_player_state(-id, d, w)
@rpc("authority", "unreliable")
func a_shot(id: int, a: Vector3, b: Vector3) -> void:
	if game: game.on_player_shot(-id, a, b)

@rpc("any_peer", "reliable")
func p_event(kind: String, a: Array) -> void:
	if game: game.on_player_event(multiplayer.get_remote_sender_id(), kind, a)

@rpc("authority", "unreliable_ordered")
func z_snap(d: PackedFloat32Array) -> void:
	if game: game.on_zsnap(d)

@rpc("authority", "reliable")
func z_spawn(id: int, body: String, scale: float, pos: Vector3, title: String) -> void:
	if game: game.on_zspawn(id, body, scale, pos, title)

@rpc("authority", "reliable")
func z_event(id: int, kind: String, a: Array) -> void:
	if game: game.on_zevent(id, kind, a)

@rpc("any_peer", "reliable")
func z_hit(id: int, kind: String, a: Array) -> void:
	if game and mode == "host": game.on_zhit(multiplayer.get_remote_sender_id(), id, kind, a)

@rpc("authority", "unreliable_ordered")
func w_state(d: Array) -> void:
	if game: game.on_wstate(d)

@rpc("authority", "reliable")
func h_event(kind: String, a: Array) -> void:
	if game: game.on_hevent(kind, a)

## PvP: a client hit someone (host routes it) / the host tells a phone its player was hit
@rpc("any_peer", "reliable")
func pvp_hit(k: int, dmg: int, head: bool) -> void:
	if game and mode == "host" and game.has_method("on_pvp_hit"): game.on_pvp_hit(multiplayer.get_remote_sender_id(), k, dmg, head)
@rpc("authority", "reliable")
func pvp_damage(dmg: int, head: bool, attacker_key: int) -> void:
	if game and game.has_method("on_pvp_damage"): game.on_pvp_damage(dmg, head, attacker_key)

@rpc("authority", "reliable")
func damage(dmg: int, shove: Vector3) -> void:
	if game: game.on_damage(dmg, shove)
