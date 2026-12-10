class_name RemotePlayer
extends CharacterBody3D
## Co-op: a teammate's soldier as seen on this phone. Follows the teammate's reports (pose, stance, weapon,
## shots, downed / dead), shows a name tag + health bar. On the host it is also a zombie target: damage a
## zombie deals to it is sent to that teammate's phone. No collider: bullets pass through teammates.

var peer := 0
var combat := false                # PvP: a target (collider, team, hit -> host) instead of a ghost
var team := -1
var ally := true                   # on my side: name tag through walls; enemies only in sight
var use_pvp_load := false
var aim_h := 1.1 * Soldier.WORLD
var invuln_t := 0.0
var frozen := false                # (round prep: the phone freezes its own soldier)
var pname := "?"
var color := Color.WHITE
var alive := true
var downed := false
var net_floor := true
var hp := 100
var shove := Vector3.ZERO:
	set(v):
		if v.length() > 0.01 and Net.is_host(): Net.damage.rpc_id(peer, 0, v)
var _body: Soldier
var _from := Transform3D()
var _to := Transform3D()
var _lerp := 1.0
var _loco := 0.0
var _crouch := false
var _firing := false
var _fire_t := 0.0
var _weapon := ""
var _tag: Label3D
var tracer_id := "tr_basic"
var killfx_id := "kill_none"
var _last_snd := 0
var _bar: Label3D

func setup(id: int, entry: Dictionary, col: Color) -> RemotePlayer:
	peer = id; pname = String(entry.get("name", "?")); color = col
	medic_lv = int(entry.get("mlv", 0))
	# dressed exactly like the teammate dresses on their own phone: character, skin, gear, suit / kit colours,
	# weapon + character effects, gun finishes
	_body = Soldier.new()
	_body.body = String(entry.get("body", "rookie"))
	var sd = entry.get("skin_data", {})
	_body.skin = Workshop.skin_mats(sd) if sd is Dictionary and not sd.is_empty() else Profile.skin_mats(String(entry.get("skin", "")))
	_body.gear = String(entry.get("gear", "helmet"))
	var gd = entry.get("gun_data", {})
	if gd is Dictionary:
		for k in gd: if gd[k] is Dictionary: GunKit.defs[String(k)] = gd[k]      # their 제작 guns
	var fxd = entry.get("fx_data", {})
	if fxd is Dictionary:
		for k in fxd: if fxd[k] is Dictionary: FxCos.defs[String(k)] = fxd[k]     # their 제작 effects
	_body.wfx = String(entry.get("wfx", "")); _body.cfx = String(entry.get("cfx", "")); _body.fx_preview = false
	_body.finishes = entry.get("fin", {})
	var ctr = entry.get("ctr", {}); if ctr is Dictionary: _body.counters = ctr
	tracer_id = String(entry.get("tracer", "tr_basic")); killfx_id = String(entry.get("killfx", "kill_none"))
	add_child(_body); _body.scale = Vector3.ONE * Soldier.WORLD
	var suit: Color = Profile.item(String(entry.get("suit", ""))).get("col", Color(0.95, 0.62, 0.24))
	var kit: Color = Profile.item(String(entry.get("kit", ""))).get("col", Color(0, 0, 0, 0))
	_body.setup(suit, kit)
	var load: Array = entry.get("pload" if use_pvp_load else "load", entry.get("load", ["m4"]))
	_set_weapon(String(load[0]) if load.size() else "m4")
	CosX.add_trail(self, String(entry.get("trail", "")))
	_tag = Label3D.new(); _tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _tag.no_depth_test = true; _tag.fixed_size = true
	_tag.pixel_size = 0.0012; _tag.font_size = 28; _tag.outline_size = 8; _tag.modulate = col; _tag.text = pname
	_tag.position = Vector3(0, 2.75, 0); add_child(_tag)
	_bar = Label3D.new(); _bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _bar.no_depth_test = true; _bar.fixed_size = true
	_bar.pixel_size = 0.0012; _bar.font_size = 22; _bar.outline_size = 6; _bar.position = Vector3(0, 2.55, 0); add_child(_bar)
	return self

func _ready() -> void:
	add_to_group("teammate")
	_from = global_transform; _to = global_transform
	if combat:
		add_to_group("combatant")
		collision_layer = 1; collision_mask = 0
		var col := CollisionShape3D.new(); var cs := CapsuleShape3D.new(); cs.radius = 0.4 * Soldier.WORLD; cs.height = 2.15 * Soldier.WORLD
		col.shape = cs; col.position = Vector3(0, 1.075 * Soldier.WORLD, 0); col.name = "Col"; add_child(col)
		_tag.no_depth_test = ally                     # enemies' names only when you can see them
		if not ally: _bar.visible = false

var medic_lv := 0                  # their 메디 펄스 level (how their model looks)
func _set_weapon(w: String) -> void:
	if w == _weapon or w == "": return
	_weapon = w
	_body.set_weapon(w)
	if w == "medic": MediPulse.dress(_body._wmodel, medic_lv)

## d: x, y, z, yaw, pitch, loco, flags (1 crouch, 2 firing, 4 downed, 8 dead, 16 on floor), hp
func state(d: PackedFloat32Array, w: String) -> void:
	if d.size() < 8: return
	_from = global_transform
	_to = Transform3D(Basis(Vector3.UP, d[3]), Vector3(d[0], d[1], d[2]))
	_lerp = 0.0
	_loco = d[5]
	var f := int(d[6])
	_crouch = f & 1 != 0; _firing = f & 2 != 0
	var was_down := downed
	downed = f & 4 != 0; alive = f & 8 == 0 and not downed
	aim_h = 0.75 if f & 1 != 0 else 1.1
	if combat and has_node("Col"): ($Col as CollisionShape3D).disabled = not alive
	if combat: visible = alive
	net_floor = f & 16 != 0
	hp = int(d[7])
	_set_weapon(w)
	if downed != was_down or f & 8 != 0:
		_body.set_dead(downed or f & 8 != 0)
	_bar.text = (Lang.t("쓰러짐") if downed else (Lang.t("사망") if f & 8 != 0 else "▮".repeat(clampi(int(ceil(hp / 10.0)), 0, 10))))
	_bar.modulate = Color(1, 0.4, 0.35) if downed or hp < 35 else Color(0.5, 1, 0.55)

func _physics_process(dt: float) -> void:
	_lerp = minf(1.0, _lerp + dt * 12.0)
	global_transform = _from.interpolate_with(_to, _lerp)
	if not downed:
		_body.set_crouch(_crouch)
		_body.drive(_loco, true)


## a shot this teammate fired: their tracer style from the muzzle to where it hit, the gun's sound, the recoil
func shot(a: Vector3, b: Vector3) -> void:
	if not alive: return
	FxCos.tracer(tracer_id, get_tree().current_scene, a, b)
	if Time.get_ticks_msec() - _last_snd > 45:                 # pellets of one blast: one sound
		_last_snd = Time.get_ticks_msec()
		var snd := "shot_" + Weapons.base(_weapon) if Sfx.has("shot_" + Weapons.base(_weapon)) else "shot"
		Sfx.play_at(snd, global_position, -4.0)
		_body.shoot()

## zombies on the host hurt teammates through this (the hit lands on the teammate's own phone)
func take_damage(dmg: int) -> void:
	if alive and Net.is_host(): Net.damage.rpc_id(peer, dmg, Vector3.ZERO)
func hit(dmg: int, is_head := false, attacker = null) -> void:
	if not combat or not alive: return               # co-op: no friendly fire
	if team != -1 and attacker != null and "team" in attacker and int(attacker.team) == team: return
	Radar.contact(attacker, self)
	if Net.game and Net.game.has_method("route_hit"): Net.game.route_hit(peer, dmg, is_head, attacker)

func respawn_at(_pos: Vector3) -> void:
	pass                                            # a phone respawns its own soldier
