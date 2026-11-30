class_name ArmorBoss
extends BossBase
## Boss: 검문소 군인 (armoured checkpoint soldier). Plate carrier, helmet, riot shield held in front.
##  - shield: hits from the front do only 30% (a ringing "ding"); the sides / back take full damage (back 1.3x) -
##            one player draws his attention, another flanks
##  - bash: shield shove at close range (walls in between block it)
##  - grenades: lobbed at the player every few seconds; the blast is blocked by walls / cover (like the player's grenade),
##            and out of reach (on a roof) he throws them higher so they land up there
## He walks slower than the brute and keeps turning to face the player, so flanking takes a little movement.

const BASH_DMG := 20

func _init() -> void:
	body_id = "armor"; body_scale = 1.4; cap_r = 0.45; cap_h = 2.5
	max_hp = 3200.0; kill_points = 100; reach_pose = true; aim_pose = true
	walk_speed = 1.7; title = "검문소 군인"
	cd = {"bash": 0.0, "nade": 3.0}

func _ready() -> void:
	super._ready()
	add_shield(_body)

## riot shield: held upright in front of the chest, a little to his left (a node, not skinned to the arm: stays vertical)
static func add_shield(body: Node3D) -> void:
	var sh := Node3D.new(); body.add_child(sh); sh.position = Vector3(0.12, 1.28, -0.55)
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color(0.55, 0.68, 0.76, 0.85); glass.roughness = 0.12; glass.metallic = 0.2
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.07, 0.07, 0.08)
	var white := StandardMaterial3D.new(); white.albedo_color = Color(0.9, 0.9, 0.9)
	for part in [[Vector3(0.62, 1.0, 0.05), Vector3.ZERO, glass], [Vector3(0.66, 0.05, 0.07), Vector3(0, 0.5, 0), dark], [Vector3(0.66, 0.05, 0.07), Vector3(0, -0.5, 0), dark],
			[Vector3(0.44, 0.06, 0.06), Vector3(0, 0.3, -0.01), dark], [Vector3(0.32, 0.06, 0.06), Vector3(0, 0.02, -0.03), white]]:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = part[0]; mi.mesh = bm; mi.material_override = part[2]
		mi.position = part[1]; sh.add_child(mi)

func _damage_mul(attacker, _is_head: bool) -> float:
	var d := _side_dot(attacker)
	if d > 0.35:                                    # into the shield
		_spark(global_position + Vector3(0, 1.8, 0) - global_transform.basis.z * 0.9, Color(0.85, 0.95, 1.0))
		if randf() < 0.3: Sfx.play_at("ding", global_position, -8.0)
		return 0.3
	if d < -0.35: return 1.3
	return 1.0

func _pick(to_p: Vector3, dist: float, dy: float, clear: bool) -> bool:
	if dist < 2.6 and dy < 0.8 and dy > -1.6 and ready_cd("bash") and clear:
		state = "bash"; _t = 0.55; cd["bash"] = 1.8; _done = false; return true
	if dist > 4.0 and dist < 22.0 and ready_cd("nade"):
		state = "nade"; _t = 0.7; cd["nade"] = 5.5 if _unreach < 3.0 else 4.0; _done = false; _anim_throw(); return true
	return false

func _stop_dist() -> float: return 2.0

func _act(_delta: float, to_p: Vector3, dist: float, dy: float) -> void:
	match state:
		"bash":
			_hold(); _face(to_p)
			_body.rotation.x = 0.2 * (1.0 - _t / 0.55)
			if _t <= 0.2 and not _done:
				_done = true
				Sfx.play_at("axe_hit", global_position)
				if dist < 2.9 and dy < 0.8 and _reach_clear(): _hurt(BASH_DMG, to_p.normalized() * 10.0)
			if _t <= 0.0: state = "walk"; _body.rotation.x = 0.0
		"nade":
			_hold(); _face(to_p)
			if _t <= 0.25 and not _done:
				_done = true; _throw_nade()
			if _t <= 0.0: state = "walk"
		_: state = "walk"

## lob a grenade to land at the player's feet (a higher arc when the player is up on something)
func _throw_nade() -> void:
	var from := global_position + Vector3(0, 2.6, 0) - global_transform.basis.z * 0.5 + global_transform.basis.x * 0.4
	var to: Vector3 = player.global_position + Vector3(randf_range(-0.8, 0.8), 0.15, randf_range(-0.8, 0.8))
	var d := to - from
	var flat := Vector2(d.x, d.z).length()
	var t := clampf(flat / 11.0, 0.7, 1.5) + (0.35 if _unreach > 3.0 else 0.0)
	var g := Grenade.G
	var v := Vector3(d.x / t, (d.y + 0.5 * g * t * t) / t, d.z / t)
	var gr := Grenade.spawn(get_parent(), from, v, self)
	gr.dmg_k = 0.4
	NetFx.world(["nade", from, v])
	Sfx.play_at("throw", global_position)
