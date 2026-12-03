class_name WaveManager
extends Node
## M3 wave flow: prep countdown -> spawn a scheduled batch -> wait for clear ->
## prep next (escalating) -> ... -> cleared. Kills/clears feed Controls.points.

const PREP := 9.0
const CLEAR_BONUS := 50
const WAVES := [
	{"count": 6, "interval": 0.9, "hp_mul": 1.0, "spd_mul": 1.0},
	{"count": 9, "interval": 0.8, "hp_mul": 1.0, "spd_mul": 1.05},
	{"count": 13, "interval": 0.7, "hp_mul": 1.1, "spd_mul": 1.1},
	{"count": 16, "interval": 0.6, "hp_mul": 1.2, "spd_mul": 1.15},
	{"count": 22, "interval": 0.5, "hp_mul": 1.35, "spd_mul": 1.2},
]

var arena: Node3D
var player: Node3D
var zspawns: Array = []            # 제작 · 맵: [centre, radius, what 0 normal / 1 + bosses / 2 bosses only, from wave] - else spawn_points
## the spawn areas open this wave, for zombies (bosses = true: those that send bosses)
func _areas(bosses: bool) -> Array:
	var out := zspawns.filter(func(z): return int(z[3]) <= _wave + 1 and (int(z[2]) >= 1 if bosses else int(z[2]) != 2))
	if out.is_empty() and bosses: out = zspawns.filter(func(z): return int(z[3]) <= _wave + 1)
	if out.is_empty(): out = zspawns.filter(func(z): return int(z[2]) != 2)
	if out.is_empty(): out = zspawns
	return out
func _open_points() -> Array[Vector3]:
	var r: Array[Vector3] = []
	for z in _areas(false): r.append(z[0])
	return r if not r.is_empty() else spawn_points
var spawn_points: Array[Vector3] = [
	Vector3(17, 0.1, 0), Vector3(-17, 0.1, 0),
	Vector3(0, 0.1, -19), Vector3(0, 0.1, 19),
	Vector3(15, 0.1, -15), Vector3(-15, 0.1, 15),
]

var _state := "prep"
var _wave := -1
var _to_spawn := 0
var _spawn_cd := 0.0
var _alive := 0
var _prep := PREP
var zones: ZoneGates           # survival maps that open up area by area

## bosses: one every 5th wave (endless: two from wave 20), drawn from a shuffled bag so each appears
## once before any repeats
const BOSSES := {"brute": "철근 거한", "fire": "소방관 좀비", "armor": "검문소 군인", "scream": "비명꾼"}
var _bag: Array = []
var _boss_due := 0
var _boss_cd := 0.0
var _bar: BossBar

const MAX_ALIVE := 28          # long waves trickle in: never more than this many at once (phones)

## wave n (0-based): the hand-made five, then more / tougher / faster each wave
static func wave_def(n: int) -> Dictionary:
	if n < WAVES.size(): return WAVES[n]
	var k := n - WAVES.size() + 1
	return {"count": mini(22 + 3 * k, 60), "interval": maxf(0.25, 0.5 - 0.02 * k),
		"hp_mul": 1.35 + 0.08 * k, "spd_mul": minf(1.45, 1.2 + 0.025 * k)}

func _ready() -> void:
	Controls.wave_total = Controls.wave_mode          # 0 = endless
	_start_prep()

func _start_prep() -> void:
	_state = "prep"
	_prep = PREP
	Controls.prep_left = PREP
	if zones:
		zones.open_for_wave(_wave + 2)       # the area for the coming wave opens now
		if not zones.made: spawn_points = zones.spawns()

func _start_wave() -> void:
	_wave += 1
	if Controls.wave_mode > 0 and _wave >= Controls.wave_mode:
		_state = "done"
		Controls.cleared = true
		Controls.prep_left = -1.0
		Controls.end_run(true)
		return
	Controls.wave = _wave + 1
	Controls.prep_left = -1.0
	var cur: Dictionary = wave_def(_wave)
	_to_spawn = int(round(float(cur["count"]) * squad()[0]))
	_spawn_cd = 0.3
	if (_wave + 1) % 5 == 0:
		_boss_due = 2 if (Controls.wave_mode == 0 and _wave + 1 >= 20) else 1
		_boss_cd = 2.5
	_state = "spawning"

func _process(dt: float) -> void:
	match _state:
		"prep":
			_prep -= dt
			Controls.prep_left = maxf(0.0, _prep)
			if _prep <= 0.0:
				_start_wave()
		"spawning", "fighting":
			if _boss_due > 0:
				_boss_cd -= dt
				if _boss_cd <= 0.0:
					_spawn_boss(); _boss_due -= 1; _boss_cd = 6.0
	match _state:
		"spawning":
			_spawn_cd -= dt
			if _spawn_cd <= 0.0 and _to_spawn > 0 and _alive < MAX_ALIVE:
				_spawn_one()
				_to_spawn -= 1
				_spawn_cd = float(wave_def(_wave)["interval"])
				if _to_spawn == 0:
					_state = "fighting"
			Controls.zombies_left = _alive + _to_spawn + _boss_due
		"fighting":
			Controls.zombies_left = _alive + _to_spawn + _boss_due
			if _alive <= 0 and _boss_due <= 0:
				Controls.points += CLEAR_BONUS
				if Net.game: Net.game.earn(CLEAR_BONUS)
				if Controls.wave_mode > 0 and _wave + 1 >= Controls.wave_mode:
					_state = "done"                  # the last wave: main plays the rescue (RescueEscape), then the result
					Controls.cleared = true
					Controls.prep_left = -1.0
				else:
					_start_prep()

func _spawn_one() -> void:
	var cur: Dictionary = wave_def(_wave)
	var z := Zombie.new()
	z.hp_scale = float(cur["hp_mul"]) * squad()[1]
	z.spd_scale = float(cur["spd_mul"])
	z.player = player
	z.respawn_pts = spawn_points
	# a free spot near a spawn point (zombies spawned inside each other get shoved through the floor)
	var base: Vector3 = spawn_points[randi() % spawn_points.size()]
	var rad := 1.6
	if not zspawns.is_empty():
		var ar: Array = _areas(false); var area: Array = ar[randi() % ar.size()]
		base = area[0]; rad = maxf(0.5, float(area[1]) * 0.85)
		z.respawn_pts = _open_points()
	var pos := base
	for tries in 10:
		pos = base + Vector3(randf_range(-rad, rad), 0.0, randf_range(-rad, rad))
		if not _same_side(base, pos): continue   # never pushed through a wall into the street behind it
		var free := true
		for o in arena.get_tree().get_nodes_in_group("zombie"):
			if Vector2((o as Node3D).global_position.x - pos.x, (o as Node3D).global_position.z - pos.z).length() < 1.0:
				free = false; break
		if free: break
	if not _same_side(base, pos): pos = base
	z.position = pos
	z.died.connect(_on_zombie_died)
	arena.add_child(z)
	_alive += 1

## pos is on the navmesh next to base and walkable from it within a short detour (not behind a wall / fence)
func _same_side(base: Vector3, pos: Vector3) -> bool:
	var map := arena.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0: return true
	var nb := NavigationServer3D.map_get_closest_point(map, base)
	var np := NavigationServer3D.map_get_closest_point(map, pos)
	if Vector2(np.x - pos.x, np.z - pos.z).length() > 0.5: return false
	var path := NavigationServer3D.map_get_path(map, nb, np, true)
	if path.is_empty() or path[path.size() - 1].distance_to(np) > 0.5: return false
	var L := 0.0
	for i in range(1, path.size()): L += path[i - 1].distance_to(path[i])
	return L < nb.distance_to(np) * 1.6 + 1.0

func _spawn_boss() -> void:
	if _bag.is_empty():
		_bag = BOSSES.keys(); _bag.shuffle()
	var id: String = _bag.pop_back()
	var b: BossBase = make_boss(id)
	b.summon = _summon
	b.hp_scale = (1.0 + 0.3 * float((_wave + 1) / 5 - 1)) * squad()[2]
	b.player = player
	b.respawn_pts = spawn_points
	var pool: Array = spawn_points
	if not zspawns.is_empty(): pool = _areas(true).map(func(z): return z[0])
	var far: Array = pool.filter(func(p: Vector3) -> bool: return p.distance_to(player.global_position) > 12.0)
	var base: Vector3 = (far if not far.is_empty() else pool)[randi() % (far.size() if not far.is_empty() else pool.size())]
	b.position = base + Vector3(0, 0.3, 0)
	b.died.connect(_on_zombie_died)
	arena.add_child(b)
	_alive += 1
	if _bar == null:
		_bar = BossBar.new(); arena.add_child(_bar)
	_bar.add_boss(b, BOSSES[id])

## co-op head-count scaling: [zombie count, zombie hp, boss hp] (CoopScreen.SCALE shows the same table)
static func squad() -> Array:
	var n := Net.count()
	var t: Array = CoopScreen.SCALE[clampi(n, 1, 6)]
	return [t[0], t[1], 1.0 + 0.4 * float(n - 1)]

static func make_boss(id: String) -> BossBase:
	match id:
		"fire": return FireBoss.new()
		"armor": return ArmorBoss.new()
		"scream": return ScreamBoss.new()
	return BruteBoss.new()

## a zombie called up by a boss (screamer): this wave's stats, counted like the others
func _summon(at: Vector3) -> Zombie:
	if _alive >= MAX_ALIVE + 6: return null
	var cur: Dictionary = wave_def(_wave)
	var z := Zombie.new()
	z.hp_scale = float(cur["hp_mul"]); z.spd_scale = float(cur["spd_mul"])
	z.player = player; z.respawn_pts = spawn_points
	var map := arena.get_world_3d().navigation_map
	var q := NavigationServer3D.map_get_closest_point(map, at)
	z.position = (q if q.distance_to(at) < 2.5 else at) + Vector3(0, 0.2, 0)
	z.died.connect(_on_zombie_died)
	arena.add_child(z)
	z.haste = 6.0
	_alive += 1
	FxCos.burst(arena, z.position + Vector3(0, 0.3, 0), {"n": 12, "life": 0.6, "size": 0.4, "vel": Vector2(1, 3), "mat": FxCos.glow_mat("glow", false),
		"ramp": FxCos.ramp([Color(0.25, 0.2, 0.15, 0.8), Color(0.2, 0.18, 0.15, 0.0)])})
	return z

func _on_zombie_died() -> void:
	_alive -= 1
