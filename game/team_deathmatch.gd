extends Node3D
## Mode B: team deathmatch. RED (you + ally bots) vs BLUE (enemy bots).
## Target nearest enemy only, no friendly fire, team score to TEAM_TARGET.

const N_ALLIES := 2
const N_ENEMIES := 3
const TEAM_TARGET := 30
const RESPAWN_DELAY := 3.0
const RED := 0
const BLUE := 1

var player: PlayerBody
var cam: Camera3D
var _over := false
var _score := [0, 0]
var _player_resp := 0.0
var _red_spawns: Array[Vector3] = [
	Vector3(-16, 1.3, 0), Vector3(-14, 1.3, -9), Vector3(-14, 1.3, 9), Vector3(-10, 1.3, 0)]
var _blue_spawns: Array[Vector3] = [
	Vector3(16, 1.3, 0), Vector3(14, 1.3, -9), Vector3(14, 1.3, 9), Vector3(10, 1.3, 0)]
var _bots: Array = []
var _hp_fill: ColorRect
var _bounds := Rect2(-35, -35, 70, 70)
var _top_lbl: Label
var _respawn_lbl: Label
var _result: Control

var _saved_primary := ""
var _net: NetPvP                   # LAN match

func _ready() -> void:
	# 스나전 map: sniper rifles only (player and bots); the saved loadout comes back afterwards
	Controls.lock_primary = "sniper" if Controls.sel_map == "snipe" else ""
	if Controls.lock_primary != "":
		_saved_primary = Controls.loadout[0]; Controls.loadout[0] = Controls.lock_primary
	_build_world()
	player = PlayerBody.new()
	player.team = NetPvP.scene_team(int(Net.lobby.get(Net.me(), {}).get("team", 0))) if Net.active() else RED
	player.position = _spawns_for(player.team)[0]
	player.died.connect(_on_died.bind(player))
	add_child(player)
	cam = Camera3D.new(); cam.fov = 65.0; cam.current = true; cam.position = Vector3(0, 2, 5)
	add_child(cam)
	_build_hud()
	Pause.arm()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var r: Array[Vector3] = []; r.assign(SpawnUtil.grounded(get_world_3d(), SpawnUtil.settle(get_world_3d(), _red_spawns))); _red_spawns = r
	var bl: Array[Vector3] = []; bl.assign(SpawnUtil.grounded(get_world_3d(), SpawnUtil.settle(get_world_3d(), _blue_spawns))); _blue_spawns = bl
	Lanes.fwd = {RED: 1, BLUE: -1}
	Lanes.request(self, {"team": [Lanes.mid(_red_spawns), Lanes.mid(_blue_spawns)]})
	if not Net.active() or Net.is_host(): MapMemory.begin(Controls.sel_map)   # (bots learn this map from the people on it)
	if Net.active():
		_net = NetPvP.new().setup(self, player); add_child(_net)       # LAN: people + the room's AI
		player.global_position = _free_spawn(player.team)
	else:
		_spawn_bots()

func _spawn_bots() -> void:
	for i in Controls.team_size - 1:          # team size picked on the sortie screen (3..6)
		_make_bot(RED, "아군 %d" % (i + 1), Color(0.86, 0.40, 0.33))
	for i in Controls.team_size:
		_make_bot(BLUE, "적군 %d" % (i + 1), Color(0.33, 0.55, 0.88))

func _make_bot(team: int, nm: String, tint: Color, net_id := 0) -> BotPlayer:
	var b := BotPlayer.new()
	b.team = team; b.bot_name = nm; b.tint = tint; b.net_id = net_id
	b.position = _free_spawn(team)
	b.died.connect(_on_died.bind(b))
	add_child(b)
	_bots.append(b)
	return b

## LAN hooks (NetPvP)
func spawn_for(t: int) -> Vector3: return _free_spawn(t)
func net_score() -> Array: return [_score[0], _score[1]]
func net_set_score(a: Array) -> void: _score = [int(a[0]), int(a[1])]
func net_end(x: int) -> void: _end_match(x)

func _spawns_for(team: int) -> Array[Vector3]:
	return _red_spawns if team == RED else _blue_spawns

func _free_spawn(team: int) -> Vector3:
	var pool := _spawns_for(team)
	var best := pool[0]
	var best_clear := -1.0
	for sp in pool:
		var clear := 1e9
		for c in get_tree().get_nodes_in_group("combatant"):
			if c != null and "alive" in c and c.alive:
				clear = minf(clear, sp.distance_to((c as Node3D).global_position))
		if clear > best_clear:
			best_clear = clear; best = sp
	return SpawnUtil.near(get_world_3d(), best, get_tree().get_nodes_in_group("combatant"))   # more players than spawn points

func _team_of(n) -> int:
	if n == player:
		return player.team
	if n is BotPlayer or n is RemotePlayer:
		return n.team
	return -1

func _on_died(attacker, victim) -> void:
	if _over:
		return
	if victim == player:
		_player_resp = RESPAWN_DELAY
	if _net and not Net.is_host():                   # LAN client: the host keeps the score; I only respawn myself
		if victim == player:
			_net.i_died(attacker)
			get_tree().create_timer(RESPAWN_DELAY).timeout.connect(func() -> void:
				if not _over and is_instance_valid(player): player.respawn_at(_free_spawn(player.team)))
		return
	var kt := _team_of(attacker)
	if attacker != null and attacker != victim and kt != -1 and kt != _team_of(victim):
		_score[kt] += 1
		if attacker == player:
			Controls.kills += 1; FxCos.my_kill(victim)
			Missions.add("kill"); if Controls.weapon_id == "knife": Missions.add("knife_kill")
		elif _net: _net.credit(attacker)
		if _score[kt] >= TEAM_TARGET:
			_end_match(kt)
			return
	var vt: int = _team_of(victim)
	get_tree().create_timer(RESPAWN_DELAY).timeout.connect(func() -> void:
		if not _over and is_instance_valid(victim):
			victim.respawn_at(_free_spawn(vt)))

func _process(dt: float) -> void:
	for c in get_tree().get_nodes_in_group("combatant"):    # fell out of the map -> back to a spawn
		if c.alive and (c as Node3D).global_position.y < SpawnUtil.KILL_Y: c.respawn_at(_free_spawn(_team_of(c)))
	if player:
		CamRig.follow(cam, player)
	if _hp_fill:
		_hp_fill.size.x = 360.0 * float(Controls.hp) / float(Controls.hp_max)
	if _top_lbl and not _over:
		_top_lbl.text = "팀전 · 레드 %d : %d 블루 · 목표 %d" % [_score[RED], _score[BLUE], TEAM_TARGET]
	if _respawn_lbl:
		var dead: bool = player != null and not player.alive and not _over
		if dead:
			_player_resp = maxf(0.0, _player_resp - dt)
			_respawn_lbl.text = "부활까지 %d" % ceili(_player_resp)
		_respawn_lbl.visible = dead and not Controls.shop_open   # the loadout panel shows the countdown

func _end_match(winner_team: int) -> void:
	_over = true
	if _net: _net.end_match(winner_team)
	var mine: int = player.team
	Pause.disarm()
	get_tree().paused = true
	Controls.hide_play_hud()
	_result.visible = true
	var v := _result.get_node("v")
	(v.get_node("t") as Label).text = "승리!" if winner_team == mine else "패배"
	Missions.add("match")
	if winner_team == mine: Missions.add("win")
	Missions.record("팀 데스매치", SortieScreen.map_name(Controls.sel_map), "%s %d : %d · 처치 %d" % ["승리" if winner_team == mine else "패배", _score[RED], _score[BLUE], Controls.kills], winner_team == mine, "",
		Missions.match_reward(20, Controls.kills, 50, winner_team == mine))
	(v.get_node("s") as Label).text = "레드 %d : %d 블루\n내 처치 %d\n목표 %d 선취" % [
		_score[RED], _score[BLUE], Controls.kills, TEAM_TARGET] + "\n획득 코인 +%d" % Missions.last_reward

func _build_world() -> void:
	var info := MapBuilder.build(Controls.sel_map, self)
	_bounds = info.get("bounds", Rect2(-35, -35, 70, 70))
	_red_spawns = info["red"]
	_blue_spawns = info["blue"]
	BotPlayer.roam_pts = info.get("ffa", [])

func _add_box(parent: Node, size: Vector3, pos: Vector3, c: Color) -> void:
	var sb := StaticBody3D.new()
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size; m.mesh = bm
	var mt := StandardMaterial3D.new(); mt.albedo_color = c; m.material_override = mt
	sb.add_child(m)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size; col.shape = bs
	sb.add_child(col); sb.position = pos; parent.add_child(sb)

func _build_hud() -> void:
	var layer := CanvasLayer.new(); add_child(layer)
	var touch := TouchInput.new(); touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(touch)
	var cross := CrossHair.new(); cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(cross)

	_top_lbl = Label.new()
	_top_lbl.add_theme_font_size_override("font_size", 30)
	_top_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.38))
	_top_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top_lbl.anchor_right = 1.0; _top_lbl.offset_top = 22
	_top_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_top_lbl)

	layer.add_child(Radar.new().setup(player, _bounds))

	_respawn_lbl = Label.new()
	_respawn_lbl.add_theme_font_size_override("font_size", 52)
	_respawn_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	_respawn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_respawn_lbl.anchor_right = 1.0; _respawn_lbl.anchor_top = 0.42
	_respawn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; _respawn_lbl.visible = false
	layer.add_child(_respawn_lbl)
	layer.add_child(PrepLoadout.new().setup(self, "respawn"))   # change weapons while waiting to respawn

	_build_result(layer)

func _build_result(layer: CanvasLayer) -> void:
	_result = Control.new()
	_result.process_mode = Node.PROCESS_MODE_ALWAYS
	_result.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.07, 0.09, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT); _result.add_child(bg)
	var v := VBoxContainer.new(); v.name = "v"; v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.anchor_left = 0.5; v.anchor_right = 0.5; v.anchor_top = 0.5; v.anchor_bottom = 0.5
	v.offset_left = -320; v.offset_right = 320; v.offset_top = -180; v.offset_bottom = 180
	v.add_theme_constant_override("separation", 22); _result.add_child(v)
	var t := Label.new(); t.name = "t"; t.add_theme_font_size_override("font_size", 46)
	t.add_theme_color_override("font_color", Color(1.0, 0.72, 0.38)); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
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

func _exit_tree() -> void:
	MapMemory.commit()
	if _saved_primary != "":
		Controls.loadout[0] = _saved_primary; Controls.save_settings()   # never leave the sniper saved as your primary
	Controls.lock_primary = ""
