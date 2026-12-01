extends Node3D
## Mode A: free-for-all deathmatch vs bots. Everyone targets the nearest living
## opponent; kills score; dead combatants respawn; first to KILL_TARGET wins.

const N_BOTS := 5
const KILL_TARGET := 20
const RESPAWN_DELAY := 3.0

var player: PlayerBody
var cam: Camera3D
var _over := false
var _spawns: Array[Vector3] = [
	Vector3(16, 1.3, 0), Vector3(-16, 1.3, 0), Vector3(0, 1.3, -18), Vector3(0, 1.3, 18),
	Vector3(14, 1.3, -14), Vector3(-14, 1.3, 14), Vector3(14, 1.3, 14), Vector3(-14, 1.3, -14),
]
var _bots: Array = []
var _player_resp := 0.0
var _hp_fill: ColorRect
var _bounds := Rect2(-35, -35, 70, 70)
var _top_lbl: Label
var _score_lbl: Label
var _respawn_lbl: Label
var _result: Control

var _saved_primary := ""
var _net: NetPvP                   # LAN match
var _nkills := {}                  # LAN host: player key -> kills (everyone: humans by peer id, AI by -id)

func _ready() -> void:
	# 스나전 map: sniper rifles only (player and bots); the saved loadout comes back afterwards
	Controls.lock_primary = "sniper" if Controls.sel_map == "snipe" else ""
	if Controls.lock_primary != "":
		_saved_primary = Controls.loadout[0]; Controls.loadout[0] = Controls.lock_primary
	_build_world()
	player = PlayerBody.new()
	player.position = _spawns[0]
	player.died.connect(_on_died.bind(player))
	add_child(player)
	cam = Camera3D.new(); cam.fov = 65.0; cam.current = true; cam.position = Vector3(0, 2, 5)
	add_child(cam)
	_build_hud()
	Pause.arm()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var good: Array[Vector3] = []
	good.assign(SpawnUtil.grounded(get_world_3d(), SpawnUtil.settle(get_world_3d(), _spawns))); _spawns = good
	Lanes.request(self, {})                      # (no teams: bots roam the map-analysis spots all over the map)
	if not Net.active() or Net.is_host(): MapMemory.begin(Controls.sel_map)   # (bots learn this map from the people on it)
	if Net.active():
		_net = NetPvP.new().setup(self, player); add_child(_net)       # LAN: people + the room's AI
		player.global_position = _free_spawn()
	else:
		_spawn_bots()

## LAN hooks (NetPvP)
func spawn_for(_t: int) -> Vector3: return _free_spawn()
func _make_bot(_team: int, nm: String, tint: Color, net_id := 0) -> BotPlayer:
	var b := BotPlayer.new()
	b.bot_name = nm; b.tint = tint; b.net_id = net_id
	b.position = _free_spawn()
	b.died.connect(_on_died.bind(b))
	add_child(b); _bots.append(b)
	return b
func net_score() -> Array:
	var out := []
	for k in _nkills: out.append_array([k, _nkills[k]])
	return out
func net_set_score(a: Array) -> void:
	_nkills = {}
	for i in range(0, a.size() - 1, 2): _nkills[int(a[i])] = int(a[i + 1])
func net_end(k: int) -> void: _end_match(_net.node_of(k) if _net.node_of(k) else null, k)

func _build_world() -> void:
	var info := MapBuilder.build(Controls.sel_map, self)
	_bounds = info.get("bounds", Rect2(-35, -35, 70, 70))
	_spawns = info["ffa"]
	BotPlayer.roam_pts = info["ffa"]

func _add_box(parent: Node, size: Vector3, pos: Vector3, c: Color) -> void:
	var sb := StaticBody3D.new()
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size; m.mesh = bm
	var mt := StandardMaterial3D.new(); mt.albedo_color = c; m.material_override = mt
	sb.add_child(m)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size; col.shape = bs
	sb.add_child(col); sb.position = pos; parent.add_child(sb)

func _spawn_bots() -> void:
	var tints := [Color(0.82, 0.32, 0.30), Color(0.30, 0.55, 0.85), Color(0.55, 0.40, 0.80),
		Color(0.30, 0.70, 0.45), Color(0.80, 0.60, 0.25)]
	for i in (Controls.dm_count - 1 if MapEditor.test_bots < 0 else MapEditor.test_bots):           # players picked on the sortie screen (6..12, incl. you)
		var b := BotPlayer.new()
		b.bot_name = "봇 %d" % (i + 1)
		b.tint = tints[i % tints.size()]
		b.position = _free_spawn()
		b.died.connect(_on_died.bind(b))
		add_child(b)
		_bots.append(b)

func _free_spawn() -> Vector3:
	# the spawn point farthest from any living combatant (avoid spawning on top)
	var best := _spawns[0]
	var best_clear := -1.0
	for sp in _spawns:
		var clear := 1e9
		for c in get_tree().get_nodes_in_group("combatant"):
			if c != null and "alive" in c and c.alive:
				clear = minf(clear, sp.distance_to((c as Node3D).global_position))
		if clear > best_clear:
			best_clear = clear; best = sp
	return SpawnUtil.near(get_world_3d(), best, get_tree().get_nodes_in_group("combatant"))   # more players than spawn points

func _on_died(attacker, victim) -> void:
	if _over:
		return
	if victim == player:
		_player_resp = RESPAWN_DELAY
	if _net and not Net.is_host():                   # LAN client: the host counts the kills; I only respawn myself
		if victim == player:
			_net.i_died(attacker)
			get_tree().create_timer(RESPAWN_DELAY).timeout.connect(func() -> void:
				if not _over and is_instance_valid(player): player.respawn_at(_free_spawn()))
		return
	# credit the killer
	var killer_kills := -1
	if _net and attacker != null and attacker != victim:
		var k := _net.key_of(attacker)
		if k != 0:
			_nkills[k] = int(_nkills.get(k, 0)) + 1; killer_kills = _nkills[k]
			_net.credit(attacker)
	if attacker == player:
		Controls.kills += 1; FxCos.my_kill(victim)
		Missions.add("kill"); if Controls.weapon_id == "knife": Missions.add("knife_kill")
		killer_kills = Controls.kills
	elif attacker is BotPlayer and attacker != victim and not _net:
		attacker.kills += 1
		killer_kills = attacker.kills
	if killer_kills >= KILL_TARGET:
		_end_match(attacker)
		return
	# respawn the victim after a delay (pick a clear spawn at that moment)
	get_tree().create_timer(RESPAWN_DELAY).timeout.connect(func() -> void:
		if not _over and is_instance_valid(victim):
			victim.respawn_at(_free_spawn()))

func _leader() -> Array:   # [name, kills]
	var best_name := "나"
	var best := Controls.kills
	if _net:
		for k in _nkills:
			if int(_nkills[k]) > best: best = int(_nkills[k]); best_name = _net.name_of(k)
		return [best_name, best]
	for b in _bots:
		if b.kills > best:
			best = b.kills; best_name = b.bot_name
	return [best_name, best]

func _process(dt: float) -> void:
	for c in get_tree().get_nodes_in_group("combatant"):    # fell out of the map -> back to a spawn
		if c.alive and (c as Node3D).global_position.y < SpawnUtil.KILL_Y: c.respawn_at(_free_spawn())
	if player:
		CamRig.follow(cam, player)
	# respawn countdown overlay
	if _respawn_lbl:
		var dead: bool = player != null and not player.alive and not _over
		if dead:
			_player_resp = maxf(0.0, _player_resp - dt)
			_respawn_lbl.text = "부활까지 %d" % ceili(_player_resp)
		_respawn_lbl.visible = dead and not Controls.shop_open   # the loadout panel shows the countdown
	if _hp_fill:
		_hp_fill.size.x = 360.0 * float(Controls.hp) / float(Controls.hp_max)
	if _score_lbl:
		_score_lbl.text = "나 %d" % Controls.kills
	if _top_lbl and not _over:
		var ld := _leader()
		_top_lbl.text = "데스매치 · 목표 %d · 1위 %s %d" % [KILL_TARGET, ld[0], ld[1]]

func _end_match(winner, wkey := 0) -> void:
	_over = true
	if _net and Net.is_host(): _net.end_match(_net.key_of(winner) if winner else 0)
	Pause.disarm()
	get_tree().paused = true
	var win: bool = (winner == player) or (_net != null and wkey == Net.me())
	Missions.add("match")
	if win: Missions.add("win")
	Missions.record("데스매치", SortieScreen.map_name(Controls.sel_map), "%s · 처치 %d" % ["1위" if win else "패배", Controls.kills], win, "1위" if win else "패배",
		Missions.match_reward(20, Controls.kills, 50, win))
	Controls.hide_play_hud()
	_result.visible = true
	var r := _result.get_node("v")
	(r.get_node("t") as Label).text = "승리!" if win else "패배"
	var ld := _leader()
	(r.get_node("s") as Label).text = "최종 처치 — 나 %d\n1위 %s · %d킬\n목표 %d 선취" % [
		Controls.kills, ld[0], ld[1], KILL_TARGET] + "\n획득 코인 +%d" % Missions.last_reward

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

	_score_lbl = Label.new()
	_score_lbl.text = "나 0"; _score_lbl.add_theme_font_size_override("font_size", 32)
	_score_lbl.add_theme_color_override("font_color", Color(1.0, 0.8, 0.35))
	_score_lbl.anchor_left = 1.0; _score_lbl.anchor_right = 1.0
	_score_lbl.offset_left = -340; _score_lbl.offset_right = -104; _score_lbl.offset_top = 22   # left of pause
	_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layer.add_child(_score_lbl)

	layer.add_child(Radar.new().setup(player, _bounds))

	_respawn_lbl = Label.new()
	_respawn_lbl.add_theme_font_size_override("font_size", 52)
	_respawn_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	_respawn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_respawn_lbl.anchor_left = 0.0; _respawn_lbl.anchor_right = 1.0
	_respawn_lbl.anchor_top = 0.42
	_respawn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_respawn_lbl.visible = false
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
	var v := VBoxContainer.new(); v.name = "v"
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_preset(Control.PRESET_CENTER); v.add_theme_constant_override("separation", 22)
	v.anchor_left = 0.5; v.anchor_right = 0.5; v.anchor_top = 0.5; v.anchor_bottom = 0.5
	v.offset_left = -320; v.offset_right = 320; v.offset_top = -180; v.offset_bottom = 180
	_result.add_child(v)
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
