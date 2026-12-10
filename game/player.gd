class_name PlayerBody
extends CharacterBody3D
## M1 player: aim-relative movement, look (yaw/pitch), hitscan shooting with
## dynamic accuracy, ammo + reload. Built in code.

const SPEED := 5.0
const JUMP_VELOCITY := 8.0
const WADE := 0.6                   # speed in shallow water
const GRAVITY := 20.0

# weapon stats come from Weapons (weapons.gd); these are shared rules
const HEAD_MULT := 2.5
const CRIT_CHANCE := 0.08
const CRIT_MULT := 1.8
const BLOOM_RECOVER := 7.0   # deg/sec

signal died(attacker)

const INVULN := 2.0

var alive := true
var invuln_t := 0.0
var shove := Vector3.ZERO          # knocked back (boss charge / slam): added to walking, decays
var team := -1   # -1 = FFA; 0/1 = teams
var _spawn := Vector3.ZERO

var aim_yaw := 0.0     # degrees
var aim_pitch := 0.0   # degrees (camera only)
var _bloom := 0.0
var _ammo := {}            # weapon id -> rounds in the mag
var _swap_t := 0.0
var _fire_was := false
var _steps := Footsteps.new()     # for semi-auto (one shot per press)
var scope_k := 0.0         # 0..1 scope blend (modes read it for the camera)
var _fire_cd := 0.0
var _reload_t := 0.0
var _muzzle: Node3D
var _soldier: Soldier
var _col: CollisionShape3D
var _shape: CapsuleShape3D
var crouched := false
var eye_h := 1.4 * Soldier.WORLD          # camera pivot height (modes read this)
var aim_h := 1.1 * Soldier.WORLD          # where bots aim (chest)
var _aim: GrenadeAim
const CROUCH_SPEED := 0.5
const CROUCH_SPREAD := 0.6
const THROW_UP_DEG := 14.0
# grenade aiming: vertical drag changes the throw angle (= range), not the camera
const NADE_PITCH_MIN := -15.0
const NADE_PITCH_MAX := 45.0      # 45 deg = farthest throw
const NADE_PITCH_SENS := 0.6
var nade_pitch := 0.0
var frozen := false        # round prep (bomb defusal): look around only
var _nade_was := false
var _auto_scope := false
var _was_scoped := false   # scoped by holding fire (sniper hold-to-scope); shoot + scope out on release

func _ready() -> void:
	# never inherit a 'platform' velocity from a body we stood on (e.g. another character that respawned far away)
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	set_collision_mask_value(2, true)   # invisible zone walls (layer 2) stop bodies, not shots
	add_to_group("combatant")
	_build()
	_spawn = global_position
	face(Vector3.ZERO)
	face_open.call_deferred()
	Controls.hp = Controls.hp_max
	for i in 3:
		var id: String = Controls.loadout[i]
		_ammo[id] = _mag_of(id)
	if Controls.rule != "": Controls.grenades = 0        # 저격전 / 칼전: no throwables
	_equip(Controls.slot if Controls.slot_ok(Controls.slot) else Controls.first_slot(), true)

func _wid() -> String:
	return Controls.weapon_id

func _mag_of(id: String) -> int:
	var m := int(Weapons.get_w(id)["mag"])
	if id == "medic": return m                 # 메디 펄스 charges: not a magazine (no 탄창 upgrade)
	return m + Controls.mag_bonus if m > 0 else 0

func _equip(slot: int, instant := false) -> void:
	Controls.slot = slot
	Controls.weapon_id = Controls.loadout[slot]
	Controls.scoped = false
	_reload_t = 0.0; Controls.reloading = false
	_swap_t = 0.0 if instant else Weapons.SWAP_TIME
	Controls.swapping = _swap_t > 0.0
	if _soldier: _soldier.set_weapon(Controls.weapon_id)
	_sync_hud()

func _sync_hud() -> void:
	for i in 3:
		var id: String = Controls.loadout[i]
		Controls.slot_ammo[i] = int(_ammo.get(id, 0))
		Controls.slot_mag[i] = _mag_of(id)
	Controls.ammo = int(_ammo.get(_wid(), 0))
	Controls.ammo_max = _mag_of(_wid())
	if _wid() == "medic":                                           # a used charge's capsule goes dark
		if _soldier: MediPulse.charges(_soldier._wmodel, Controls.ammo)
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		var vm = cam.get_node_or_null("ViewModel") if cam else null
		if vm and vm.get("_gun"): MediPulse.charges(vm._gun, Controls.ammo)
	if _soldier and _soldier._wmodel and _wid() == "xbow":          # the loaded bolt leaves the bow when fired
		var bn := _soldier._wmodel.find_child("Bolt", true, false) as Node3D
		if bn: bn.visible = Controls.ammo > 0

const IMPACT_RANK := {"flesh": 0, "ice": 1, "shield": 1, "tank": 2, "weak": 2, "head": 3}
## what our round lands in, for the impact sound (zombies / bosses by body + side; people = flesh; props keep their own)
func _impact_mat(col: Node, is_head: bool) -> String:
	if col is Node3D and col.is_in_group("zombie"): return BossBase.impact_mat(col, self, is_head)
	if col.is_in_group("combatant") or col.is_in_group("teammate"): return "head" if is_head else "flesh"
	return ""                                  # targets / plates / doors: the old click (they add their own sound)

func hit(dmg: int, _is_head: bool = false, attacker = null) -> void:
	if not alive or invuln_t > 0.0:
		return
	if attacker != null and team != -1 and "team" in attacker and attacker.team == team:
		return   # no friendly fire
	Radar.contact(attacker, self)
	dmg = MediPulse.guarded(self, dmg)                    # 메디 펄스 Lv3+: a little tougher just after a heal
	Controls.hp = maxi(0, Controls.hp - dmg)
	Fx.hurt()
	Sfx.play("hurt")
	Controls.vibrate(120)
	if Controls.hp <= 0:
		alive = false
		Controls.scoped = false; _auto_scope = false; _was_scoped = false; scope_k = 0.0      # dead: the scope comes off at once (spectating / respawn)
		_cancel_nade()
		if _soldier: _soldier.set_dead(true)
		Sfx.play("die")
		Profile.bump("deaths")
		died.emit(attacker)

func take_damage(dmg: int) -> void:   # melee convenience (zombies)
	hit(dmg, false, null)

# turn the view toward a point (spawns face the middle of the map, not a wall)
func face(target: Vector3) -> void:
	var d := target - global_position
	if Vector2(d.x, d.z).length() < 0.5: return
	aim_yaw = rad_to_deg(atan2(-d.x, -d.z))
	aim_pitch = 0.0
	rotation.y = deg_to_rad(aim_yaw)

# look down the longest open line of sight (leaning toward the map centre), so a
# spawn in a side street starts looking along the street, not into a wall
func face_open() -> void:
	if not is_inside_tree(): return
	var space := get_world_3d().direct_space_state
	var eye := global_position + Vector3(0, 0.6, 0)
	var to_mid := Vector3(-global_position.x, 0, -global_position.z).normalized()
	var best := -1e9; var best_d := Vector3.ZERO
	for k in 16:
		var a := TAU * float(k) / 16.0
		var d := Vector3(sin(a), 0, cos(a))
		var q := PhysicsRayQueryParameters3D.create(eye, eye + d * 40.0)
		q.exclude = [get_rid()]
		var h := space.intersect_ray(q)
		var dist := 40.0 if h.is_empty() else eye.distance_to(h["position"])
		var score := minf(dist, 30.0) + 6.0 * d.dot(to_mid)
		if score > best: best = score; best_d = d
	if best_d != Vector3.ZERO: face(global_position + best_d * 10.0)

func respawn_at(pos: Vector3) -> void:
	alive = true
	invuln_t = INVULN
	Controls.hp = Controls.hp_max
	global_position = pos
	face(Vector3.ZERO)
	face_open()
	velocity = Vector3.ZERO
	visible = true
	Controls.grenades = 0 if Controls.rule != "" else Controls.NADE_MAX
	for i in 3:
		_ammo[Controls.loadout[i]] = _mag_of(Controls.loadout[i])
	_equip(Controls.slot if Controls.slot_ok(Controls.slot) else Controls.first_slot(), true)
	_set_crouch(false)
	if _soldier: _soldier.set_dead(false)

func _build() -> void:
	_soldier = Soldier.new()
	add_child(_soldier); _soldier.scale = Vector3.ONE * Soldier.WORLD
	_soldier.cosmetic = true
	_soldier.body = Profile.equipped("body").substr(5); _soldier.gear = Profile.equipped("gear").substr(5); _soldier.skin = Profile.skin_mats(Profile.equipped("skin"))
	_soldier.wfx = Profile.equipped("wfx"); _soldier.cfx = Profile.equipped("cfx"); _soldier.fx_preview = false
	_soldier.setup(Profile.suit_color(), Profile.kit_color())
	CosX.add_trail(self, Profile.equipped("trail"))
	_muzzle = Node3D.new(); _muzzle.position = Vector3(0.22, 1.3, -0.5) * Soldier.WORLD
	add_child(_muzzle)
	_col = CollisionShape3D.new()
	_shape = CapsuleShape3D.new(); _shape.radius = 0.4 * Soldier.WORLD; _shape.height = 2.15 * Soldier.WORLD
	StepUp.setup(self)
	_col.shape = _shape; _col.position = Vector3(0, 1.075 * Soldier.WORLD, 0)
	add_child(_col)
	_aim = GrenadeAim.new()
	add_child(_aim)

func _set_crouch(c: bool) -> void:
	# standing up needs head room: under something low the taller body would be pushed into the ceiling and wedged
	if not c and crouched and is_inside_tree() and test_move(global_transform, Vector3(0, 0.75 * Soldier.WORLD, 0)): return
	crouched = c
	Controls.crouched = c
	# lower hitbox while crouched (cover actually hides you)
	_shape.height = (1.4 if c else 2.15) * Soldier.WORLD
	_col.position = Vector3(0, (0.7 if c else 1.075) * Soldier.WORLD, 0)
	aim_h = 0.75 if c else 1.1
	if _soldier: _soldier.set_crouch(c)

func _cancel_nade() -> void:
	Controls.nade_aiming = false
	Controls.consume_throw()
	if _aim: _aim.visible = false
	if _soldier: _soldier.windup(false)

func _throw_origin_vel() -> Array:
	var b := Basis.from_euler(Vector3(deg_to_rad(nade_pitch), deg_to_rad(aim_yaw), 0))
	var dir := -b.z
	var origin := global_position + Vector3(0, (1.55 if not crouched else 1.05) * Soldier.WORLD, 0) \
		+ global_transform.basis.x * 0.25 + dir * 0.35
	return [origin, dir * Grenade.SPEED]

var _ally_t := 0.0
func _physics_process(delta: float) -> void:
	_ally_t -= delta
	if _ally_t <= 0.0: _ally_t = 0.5; Allies.refresh(get_tree())       # same side: walk through each other
	if not alive:
		return
	if invuln_t > 0.0:
		invuln_t -= delta
		visible = fmod(invuln_t, 0.2) < 0.1
		if invuln_t <= 0.0:
			visible = true
	# look
	if alive and not frozen: Profile.bump("time", delta)
	var l := Controls.consume_look()
	if scope_k > 0.5: l *= Controls.scope_sens      # own sensitivity through the scope
	aim_yaw -= l.x
	var nade_now := Controls.nade_aiming and Controls.grenades > 0
	if nade_now and not _nade_was:
		nade_pitch = clampf(aim_pitch + THROW_UP_DEG, NADE_PITCH_MIN, NADE_PITCH_MAX)
	_nade_was = nade_now
	if nade_now:
		nade_pitch = clampf(nade_pitch - l.y * NADE_PITCH_SENS, NADE_PITCH_MIN, NADE_PITCH_MAX)
	else:
		aim_pitch = clampf(aim_pitch - l.y, -45.0, 45.0)
	rotation.y = deg_to_rad(aim_yaw)

	# move (aim-relative)
	var inp := Controls.move
	var fwd := -transform.basis.z
	var right := transform.basis.x
	var dir := (right * inp.x + fwd * (-inp.y))
	dir.y = 0.0
	if dir.length() > 1.0:
		dir = dir.normalized()
	var spd := 0.0 if frozen else SPEED * Controls.speed_mult * (CROUCH_SPEED if crouched else 1.0) \
		* float(Weapons.get_w(_wid())["speed"]) * (0.6 if Controls.scoped else 1.0)
	if MapKit.in_water(global_position): spd *= WADE          # shallow water: wading
	velocity.x = dir.x * spd + shove.x
	velocity.z = dir.z * spd + shove.z
	shove = shove.move_toward(Vector3.ZERO, delta * 18.0)
	if Controls.consume_crouch():
		_set_crouch(not crouched)
	# ladder: push toward it = up, away = down, jump = let go
	var lad_push := 0.0
	var la: Ladder = Ladder.at(global_position) if not Ladder.all.is_empty() and not frozen else null
	if la and dir.length() > 0.2: lad_push = -dir.dot(la.out_dir()) / dir.length()
	if la and Ladder.climb(self, lad_push, Vector3.ZERO):
		if not is_on_floor() and Controls.consume_jump(): velocity = la.out_dir() * 4.0 + Vector3(0, 3.0, 0)
	elif is_on_floor():
		if Controls.consume_jump() and not frozen:
			if crouched: _set_crouch(false)     # jump while crouched = stand up
			else:
				velocity.y = JUMP_VELOCITY
				_steps.jumped(self, true)
	else:
		velocity.y -= GRAVITY * delta
	if la == null: StepUp.step(self, delta)                   # real stairs / kerbs: up a step instead of stopping
	move_and_slide()
	_steps.update(self, delta, true)

	# weapon swap (HUD chip) / scope toggle
	var sw := Controls.consume_swap()
	if sw >= 0 and sw != Controls.slot and Controls.slot_ok(sw):
		_equip(sw)
	if _swap_t > 0.0:
		_swap_t -= delta
		if _swap_t <= 0.0: Controls.swapping = false
	var w := Weapons.get_w(_wid())
	var melee := Weapons.is_melee(_wid())
	if Controls.consume_scope() and w.has("scope"):
		Controls.scoped = not Controls.scoped
	if Controls.scoped != _was_scoped:
		_was_scoped = Controls.scoped
		_keep_aim(Controls.scoped)
	scope_k = move_toward(scope_k, 1.0 if Controls.scoped and alive else 0.0, delta * 6.0)

	# reload
	if _reload_t > 0.0:
		_reload_t -= delta
		if _reload_t <= 0.0:
			_ammo[_wid()] = _mag_of(_wid())
			Controls.reloading = false
			_sync_hud()
	elif Controls.consume_reload() and not melee and _wid() != "medic" and int(_ammo.get(_wid(), 0)) < _mag_of(_wid()):
		_start_reload()
	elif not melee and _wid() != "medic" and _mag_of(_wid()) > 0 and int(_ammo.get(_wid(), 0)) <= 0 and _fire_cd <= 0.0 and _swap_t <= 0.0 and alive:
		_start_reload()                        # empty: reload on its own (no extra tap needed)

	_medic_tick(delta)

	# grenade: hold = aim + trajectory preview, release = throw
	eye_h = lerpf(eye_h, (1.0 if crouched else 1.4) * Soldier.WORLD, minf(1.0, delta * 10.0))
	var nade_aim := Controls.nade_aiming and Controls.grenades > 0
	if nade_aim:
		if _soldier: _soldier.nade_kind = Controls.nade_kind()
		var ov: Array = _throw_origin_vel()
		var sim := Grenade.simulate(get_world_3d().direct_space_state, ov[0], ov[1], Allies.own_side(self))
		_aim.show_path(sim["points"], sim["hit"], sim["landed"], Controls.nade_over_cancel)
		_soldier.windup(true)
	else:
		_aim.visible = false
		_soldier.windup(false)
	if Controls.consume_throw() and Controls.grenades > 0:
		var ov2: Array = _throw_origin_vel()
		Grenade.spawn(get_tree().current_scene, ov2[0], ov2[1], self, Controls.nade_kind())
		if Net.game: Net.p_event.rpc("nade", [ov2[0], ov2[1], Controls.nade_kind()])      # co-op: teammates see it fly (a harmless copy)
		Controls.grenades -= 1
		Controls.nade_aiming = false
		_aim.visible = false
		_soldier.throw()
		Sfx.play("throw")

	# fire (not while holding a grenade / swapping)
	_fire_cd = maxf(0.0, _fire_cd - delta)
	var pressed := Controls.fire_held and not _fire_was
	var released := _fire_was and not Controls.fire_held
	_fire_was = Controls.fire_held
	var want_fire := Controls.fire_held if (melee or bool(w.get("auto", false))) else pressed
	var unscope_after := false
	if Controls.sniper_hold and w.has("scope") and not melee:
		# hold fire = look through the scope, let go = shoot, then the scope closes
		want_fire = false
		if pressed and not Controls.scoped and not frozen and not nade_aim and _reload_t <= 0.0 and _swap_t <= 0.0:
			Controls.scoped = true; _auto_scope = true
		elif pressed and Controls.scoped and not _auto_scope:
			want_fire = true; unscope_after = true      # scoped with the scope key: a tap shoots
		if released and _auto_scope:
			_auto_scope = false
			want_fire = true; unscope_after = true
		if not Controls.scoped: _auto_scope = false
	if w.has("spin"):                     # 미니건: the barrels have to wind up before the first round
		var spinning := Controls.fire_held and not frozen and not nade_aim and _reload_t <= 0.0 and _swap_t <= 0.0 and alive
		if spinning and _spin <= 0.0: Sfx.play("spin", -4.0)
		_spin = minf(_spin + delta, 2.0) if spinning else maxf(0.0, _spin - delta * 1.5)
		_spin_barrels(delta)
		if _spin < float(w["spin"]): want_fire = false
	elif _spin > 0.0: _spin = 0.0
	_saw_tick(delta)
	if w.has("burst") and not melee:      # 점사: one pull fires `burst` rounds at the gun's rate, then a short pause
		if _burst_left > 0 and want_fire: want_fire = false
		if _burst_left > 0 and _fire_cd <= 0.0 and not frozen and _reload_t <= 0.0 and _swap_t <= 0.0:
			if int(_ammo.get(_wid(), 0)) > 0:
				_shoot(w); _burst_left -= 1
				_fire_cd = Weapons.interval(_wid()) if _burst_left > 0 else float(w["burst_gap"])
			else: _burst_left = 0
	else: _burst_left = 0
	if want_fire and not frozen and not nade_aim and _fire_cd <= 0.0 and _reload_t <= 0.0 and _swap_t <= 0.0:
		if melee:
			_stab()
			_fire_cd = Weapons.interval(_wid())
		elif int(_ammo.get(_wid(), 0)) > 0:
			_shoot(w)
			_fire_cd = Weapons.interval(_wid())
			if w.has("burst"):
				_burst_left = int(w["burst"]) - 1
				if _burst_left <= 0: _fire_cd = float(w["burst_gap"])
		elif _wid() != "medic":                  # (메디 펄스: charges come back on their own)
			_start_reload()
	if unscope_after: Controls.scoped = false

	# dynamic spread
	var moving := inp.length() > 0.1
	var sp_min: float = w.get("spread", [1.0, 1.0])[0]
	var sp_max: float = w.get("spread", [1.0, 1.0])[1]
	_bloom = maxf(0.0, _bloom - BLOOM_RECOVER * delta)
	var sp := sp_min + (2.0 if moving else 0.0) + _bloom
	if crouched: sp *= CROUCH_SPREAD
	sp = clampf(sp, sp_min * (CROUCH_SPREAD if crouched else 1.0), sp_max)
	if w.has("spread_scoped"):
		sp = lerpf(sp, float(w["spread_scoped"]) + (1.5 if moving else 0.0), scope_k)
	Controls.spread_deg = 0.0 if melee else sp

	# animation
	if _soldier:
		var hspeed := Vector2(velocity.x, velocity.z).length()
		var ratio := hspeed / (SPEED * maxf(0.1, Controls.speed_mult) * (CROUCH_SPEED if crouched else 1.0))
		_soldier.visible = scope_k < 0.5 and not Controls.view_fp   # scoped / 1인칭: no own body
		_soldier.drive(ratio, Controls.fire_held or _reload_t > 0.0)

# the shoulder camera and the scope look from different spots: re-aim so the scope
# opens (and closes) on exactly the point that was under the crosshair
func _keep_aim(to_scope: bool) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or Controls.view_fp: return
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * 300.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1   # not the invisible zone walls (layer 2)
	q.exclude = [get_rid()]
	var h := Allies.ray(get_world_3d().direct_space_state, q, self)
	var t: Vector3 = h["position"] if h else to
	CamRig.match_aim(self, t, 1.0 if to_scope else 0.0)

## 메디 펄스: one charge back every `recharge` s, whichever weapon is in hand
var _med_t := 0.0
func _medic_tick(dt: float) -> void:
	if not "medic" in Controls.loadout: Controls.medic_left = 0.0; return
	var mag := _mag_of("medic"); var n := int(_ammo.get("medic", 0))
	if n >= mag:
		_med_t = 0.0; Controls.medic_left = 0.0; return
	var rc := float(Weapons.get_w("medic")["recharge"])
	_med_t += dt
	if _med_t >= rc:
		_med_t = 0.0; _ammo["medic"] = n + 1; n += 1
		_sync_hud(); Sfx.play("medic_ready", -8.0)
	Controls.medic_left = maxf(0.0, rc - _med_t) if n < mag else 0.0

func _start_reload() -> void:
	if Weapons.is_melee(_wid()): return
	Controls.scoped = false
	_reload_t = float(Weapons.get_w(_wid())["reload"]) * Controls.reload_mult
	Controls.reloading = true
	if Soldier.wdef(_wid()).get("break", false):
		_eject_shells()                         # reloads are silent (owner's call); the shells still pop out

## break-action: the two spent shells pop out of the breech when it opens
func _eject_shells() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var fwd := -cam.global_transform.basis.z
	var at: Vector3 = (ViewModel.muzzle - fwd * 0.42) if (Controls.view_fp and ViewModel.active) else (_muzzle.global_position - fwd * 0.45)
	var cm := CylinderMesh.new(); cm.top_radius = 0.012; cm.bottom_radius = 0.012; cm.height = 0.06; cm.radial_segments = 10; cm.rings = 1
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.78, 0.14, 0.1); mt.roughness = 0.5; cm.material = mt
	FxCos.burst(get_tree().current_scene, at, {"n": 2, "life": 0.9, "mesh": cm, "mat": mt, "dir": (Vector3.UP - fwd * 0.6).normalized(), "spread": 18.0,
		"vel": Vector2(2.2, 3.0), "grav": Vector3(0, -9.8, 0), "scale": Vector2(1, 1), "curve": FxCos.shrink(1.0, 1.0), "spin": 8.0, "expl": 0.8, "delay": 0.25})

## where the player is looking (for the flash bang)
func look_dir() -> Vector3:
	return Basis.from_euler(Vector3(deg_to_rad(aim_pitch), deg_to_rad(aim_yaw), 0)) * Vector3.FORWARD

func _shoot(w: Dictionary) -> void:
	_ammo[_wid()] = int(_ammo[_wid()]) - 1
	_sync_hud()
	if w.get("medic", false):
		if _soldier: _soldier.shoot()
		MediPulse.fire_mine(self, Profile.wlevel("medic")); return
	if w.get("flame", false):
		_flame(w); return
	if w.get("nail", false):
		_nail(w); return
	if w.get("bolt", false):
		_bolt(w); return
	if w.get("harpoon", false):
		_harpoon(w); return
	if w.get("tesla", false):
		_tesla(w); return
	if w.get("cryo", false):
		_cryo(w); return
	if w.get("lob", false):
		_lob(w); return
	if w.has("spin") and int(_ammo.get(_wid(), 0)) % 2 == 1: Sfx.play("shot_minigun", -6.0)
	var snd := "dbarrel" if w.get("big_flash", false) else ("shot_" + Weapons.base(_wid()) if Sfx.has("shot_" + Weapons.base(_wid())) else "shot")
	if not w.has("spin"): Sfx.play(snd, -1.0 if w.get("big_flash", false) else -3.0)
	if Weapons.base(_wid()) in ["shotgun", "sniper"] and int(_ammo.get(_wid(), 0)) > 0:      # pump / work the bolt after the shot
		var wid := _wid(); var pump := Weapons.base(wid) == "shotgun"
		get_tree().create_timer(0.38 if pump else 0.5).timeout.connect(func() -> void: if _wid() == wid: Sfx.play("pump" if pump else "bolt", -4.0))
	Controls.shots += 1
	BotPlayer.noise(global_position, self)
	if _soldier: _soldier.shoot()
	_bloom = minf(_bloom + float(w["bloom"]), float(w["spread"][1]))
	aim_pitch = clampf(aim_pitch + float(w["kick"]) * (0.5 if scope_k > 0.5 else 1.0), -45.0, 45.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var from := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var space := get_world_3d().direct_space_state
	var s := deg_to_rad(Controls.spread_deg)
	var any_hit := false
	var imp := ""                        # the loudest material this shot found (one impact sound per shot)
	var imp_d := 0.0
	var last_end := from + fwd * 200.0
	var shoved := {}                     # zombie -> pellets that landed (knock-back scales with them)
	var npel := int(w.get("pellets", 1))
	for p in npel:
		var ox := randf_range(-s, s); var oy := randf_range(-s, s)
		if npel > 1:                     # shotgun: a round pattern (the square's corners only threw pellets wide)
			var r := s * sqrt(randf()); var an := randf() * TAU; ox = r * cos(an); oy = r * sin(an)
		var dir := fwd.rotated(cam.global_transform.basis.x, ox)
		dir = dir.rotated(cam.global_transform.basis.y, oy)
		var to := from + dir * 200.0
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.collision_mask = 1   # not the invisible zone walls (layer 2)
		q.exclude = [get_rid()]
		var hit := Allies.ray(space, q, self)   # through teammates
		var end := to
		if hit:
			end = hit.position
			_impact(hit.position)
			var col = hit.collider
			if col and col.has_method("hit"):
				var is_head: bool = hit.position.y > (col.global_position.y + Soldier.head_line(col))
				var dmg := randi_range(int(w["dmg"][0]), int(w["dmg"][1]))
				if is_head:
					dmg = int(dmg * HEAD_MULT)
					Missions.add("headshot")
				if randf() < CRIT_CHANCE:
					dmg = int(dmg * CRIT_MULT)
				dmg = int(dmg * Controls.dmg_mult)
				var m := _impact_mat(col, is_head)
				col.hit(dmg, is_head, self)
				Profile.bump("hits")
				any_hit = true
				if IMPACT_RANK.get(m, -1) >= IMPACT_RANK.get(imp, -1): imp = m; imp_d = from.distance_to(hit.position)
				if w.has("knock") and col.has_method("knock"):
					shoved[col] = int(shoved.get(col, 0)) + 1
					if int(shoved[col]) == 1: _blood_fx(hit.position, dir)
		if not GlassPane.all.is_empty(): GlassPane.pierce(from, end)     # windows on the way shatter (the shot flies on)
		if p == 0 or randf() < 0.35:
			_tracer(ViewModel.muzzle if (Controls.view_fp and ViewModel.active and scope_k < 0.5) else _muzzle.global_position, end)
		last_end = end
	for z in shoved:                    # close range = most pellets = thrown back hard
		if is_instance_valid(z) and z.has_method("knock"):
			var push: Vector3 = (z as Node3D).global_position - global_position; push.y = 0.0
			z.knock(push.normalized() * float(w["knock"]) * float(shoved[z]), 0.25 + 0.04 * float(shoved[z]))
	if any_hit:
		Fx.hitmarker()
		if imp == "": Sfx.play("hit")
		else: Sfx.impact(imp, imp_d, 1.5 if npel > 1 else 0.0)
	_muzzle_flash()
	if w.get("big_flash", false): _big_flash()

# knife: short sweep in front; from behind = 'back' damage (one-shot)
var _burst_left := 0
func _stab() -> void:
	if Weapons.get_w(_wid()).get("saw", false):
		_saw(Weapons.get_w(_wid())); return
	if Weapons.get_w(_wid()).has("hits"):
		_swing(); return
	if _soldier: _soldier.shoot()
	Sfx.play("throw", -2.0)
	var w := Weapons.get_w("knife")
	var reach := float(w["range"])
	var fwd := -global_transform.basis.z
	var best: Node3D = null
	var bd := 1e9
	for c in get_tree().get_nodes_in_group("combatant"):
		if c == self or not ("alive" in c and c.alive): continue
		var to: Vector3 = (c as Node3D).global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d > reach + 0.4 or d < 0.01: continue
		if fwd.dot(to / d) < 0.5: continue          # ~60 deg cone in front
		if d < bd: bd = d; best = c
	if best == null:                     # anything else with hit() in front: zombies, training dummies / targets
		var q := PhysicsShapeQueryParameters3D.new(); var sh := SphereShape3D.new(); sh.radius = reach + 0.4; q.shape = sh
		q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, 1.0, 0)); q.exclude = [get_rid()]
		for r in get_world_3d().direct_space_state.intersect_shape(q, 32):
			var z = r["collider"]
			if z == null or not z.has_method("hit"): continue
			var tz: Vector3 = (z as Node3D).global_position - global_position
			tz.y = 0.0
			var dz := tz.length()
			if dz > reach + 0.4 or (dz > 0.3 and fwd.dot(tz / dz) < 0.5): continue
			if dz < bd: bd = dz; best = z
	if best == null or not best.has_method("hit"): return
	var dmg := int(Weapons.knife_damage(self, best) * Controls.dmg_mult)
	var km := _impact_mat(best, false)
	best.hit(dmg, false, self)
	Fx.hitmarker()
	if km == "": Sfx.play("hit")
	else: Sfx.impact("flesh" if km == "head" else km)

## heavy melee (axe): wind-up + swing; at `hit_at` the blade crosses the front: up to `hits` targets in
## a wide cone are hit, shoved back and splashed; a whiff only whooshes
func _swing() -> void:
	var w := Weapons.get_w(_wid())
	if _soldier: _soldier.shoot()
	Sfx.play(String(w.get("snd", "axe")) + "_swing", -2.0)
	var wid := _wid()
	get_tree().create_timer(float(w["hit_at"])).timeout.connect(func() -> void:
		if not is_instance_valid(self) or not alive or _wid() != wid: return
		_swing_hit(w))

## melee arcs also reach things with hit() that are in no group: training dummies, paper / steel targets
func _arc_extras(cands: Array, reach: float, cone: float, fwd: Vector3) -> void:
	var seen := {}
	for e in cands: seen[e[1]] = true
	var q := PhysicsShapeQueryParameters3D.new(); var sh := SphereShape3D.new(); sh.radius = reach + 0.4; q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, 1.0, 0)); q.exclude = [get_rid()]
	for r in get_world_3d().direct_space_state.intersect_shape(q, 32):
		var o = r["collider"]
		if o == null or seen.has(o) or not o.has_method("hit"): continue
		if o.is_in_group("zombie") or o.is_in_group("combatant"): continue
		seen[o] = true
		var to: Vector3 = (o as Node3D).global_position - global_position; to.y = 0.0
		var d := to.length()
		if d > reach + 0.4 or (d > 0.3 and fwd.dot(to / d) < cone): continue
		cands.append([d, o])

func _swing_hit(w: Dictionary) -> void:
	var reach := float(w["range"]); var cone := cos(deg_to_rad(float(w["arc"])))
	var fwd := -global_transform.basis.z; fwd.y = 0.0; fwd = fwd.normalized()
	var cands := []
	for c in get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("combatant"):
		if c == self or not is_instance_valid(c): continue
		if "alive" in c and not c.alive: continue
		if c.get("_dead") == true: continue
		var to: Vector3 = (c as Node3D).global_position - global_position
		if absf(to.y) > 1.6: continue
		to.y = 0.0
		var d := to.length()
		if d > reach + 0.4 or d < 0.01 or fwd.dot(to / d) < cone: continue
		cands.append([d, c])
	_arc_extras(cands, reach, cone, fwd)
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var n := 0
	for e in cands:
		if n >= int(w["hits"]): break
		var t: Node3D = e[1]
		if not t.has_method("hit"): continue
		var dmg := int(float(w["dmg"][0]) * Controls.dmg_mult)
		var at: Vector3 = t.global_position + Vector3(0, 1.1, 0)
		t.hit(dmg, false, self)
		var push: Vector3 = (t.global_position - global_position); push.y = 0.0
		if t.has_method("knock"): t.knock(push.normalized() * float(w["knock"]))
		_melee_fx(at, push.normalized())
		n += 1
	if n > 0:
		Fx.hitmarker(); Sfx.play(String(w.get("snd", "axe")) + "_hit", 1.0); Sfx.impact("flesh", 0.0, -4.0); Controls.add_shake(0.35); Controls.vibrate(40)

## flamethrower tick (every 0.08 s while held): a burst of fire rolling out of the nozzle, and every
## zombie inside the cone (range / half-angle) that the wall does not hide is singed and set alight
var _jet: FlameJet
func _flame(w: Dictionary) -> void:
	if _soldier: _soldier.shoot()
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var sc := get_tree().current_scene
	var fwd := -cam.global_transform.basis.z
	var fp := Controls.view_fp and ViewModel.active and scope_k < 0.5
	var mz: Vector3 = ViewModel.muzzle if fp else _muzzle.global_position
	var aim_to: Vector3 = cam.global_position + fwd * float(w["range"])
	var dir := (aim_to - mz).normalized()
	if not is_instance_valid(_jet):
		_jet = FlameJet.new(); sc.add_child(_jet)
	_jet.fp = fp
	_jet.feed(mz + dir * (0.25 if fp else 0.05), dir)
	var space := get_world_3d().direct_space_state
	var cone := cos(deg_to_rad(float(w["cone"])))
	var any := false
	for z in get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("combatant"):
		if z == self or not is_instance_valid(z) or not z.has_method("hit"): continue
		if "alive" in z and not z.alive: continue
		if z.get("_dead") == true: continue
		var c: Vector3 = (z as Node3D).global_position + Vector3(0, 1.0, 0)
		var to := c - mz; var d := to.length()
		if d > float(w["range"]) or d < 0.01 or dir.dot(to / d) < cone: continue
		var q := PhysicsRayQueryParameters3D.create(mz, c); q.exclude = [get_rid(), (z as CollisionObject3D).get_rid()]; q.collision_mask = 1
		if not space.intersect_ray(q).is_empty(): continue
		z.hit(int(float(w["dmg"][0]) * Controls.dmg_mult), false, self)
		if z.has_method("burn"): z.burn(float(w["burn"][0]), float(w["burn"][1]) * Controls.dmg_mult, self)
		any = true
	if any and Engine.get_physics_frames() % 4 == 0: Fx.hitmarker()

## nail gun: one nail along the aim (with spread); it passes through up to `pierce` zombies, a nail stays
## stuck in each one it hits (a spark, a tiny blood puff), the last one / a wall stops it with a spark
func _nail(w: Dictionary) -> void:
	Sfx.play("nail", -2.0)
	Controls.shots += 1
	if _soldier: _soldier.shoot()
	_bloom = minf(_bloom + float(w["bloom"]), float(w["spread"][1]))
	aim_pitch = clampf(aim_pitch + float(w["kick"]), -45.0, 45.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var sc := get_tree().current_scene
	var s := deg_to_rad(Controls.spread_deg)
	var dir := (-cam.global_transform.basis.z).rotated(cam.global_transform.basis.x, randf_range(-s, s))
	dir = dir.rotated(cam.global_transform.basis.y, randf_range(-s, s))
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var ex: Array[RID] = [get_rid()]
	var left := int(w["pierce"]); var end := from + dir * 60.0; var any := false
	while true:
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 60.0); q.exclude = ex
		q.collision_mask = 1   # not the invisible zone walls (layer 2)
		var h := Allies.ray(space, q, self)   # through teammates
		if h.is_empty(): break
		var col = h.collider
		if col and col.has_method("hit") and left > 0:
			var head: bool = h.position.y > (col.global_position.y + Soldier.head_line(col))
			var dmg := int(randi_range(int(w["dmg"][0]), int(w["dmg"][1])) * (HEAD_MULT if head else 1.0) * Controls.dmg_mult)
			col.hit(dmg, head, self); any = true
			_stick_nail(col, h.position, dir)
			FxCos.burst(sc, h.position, {"n": 10, "life": 0.35, "size": 0.1, "mat": FxCos.glow_mat("glow", false), "dir": -dir, "spread": 50.0,
				"vel": Vector2(1.5, 3.5), "grav": Vector3(0, -10, 0), "color": Color(0.6, 0.04, 0.04)})
			FxCos.burst(sc, h.position, {"n": 8, "life": 0.22, "size": 0.06, "dir": -dir, "spread": 70.0, "vel": Vector2(3.0, 6.0),
				"grav": Vector3(0, -9, 0), "color": Color(1.0, 0.85, 0.45)})
			FxCos.pop(sc, h.position, Color(1.0, 0.9, 0.6), 0.5, 0.08)
			left -= 1
			ex.append((col as CollisionObject3D).get_rid()); from = h.position
			if left <= 0: end = h.position; break
		else:
			end = h.position
			FxCos.burst(sc, h.position, {"n": 8, "life": 0.25, "size": 0.05, "dir": h.normal, "spread": 60.0, "vel": Vector2(2.0, 4.0),
				"grav": Vector3(0, -9, 0), "color": Color(1.0, 0.8, 0.4)})
			break
	var mz: Vector3 = ViewModel.muzzle if (Controls.view_fp and ViewModel.active and scope_k < 0.5) else _muzzle.global_position
	_fly_nail(mz, end)
	FxCos.pop(sc, mz, Color(1.0, 0.9, 0.6), 0.35, 0.05)
	if any:
		Fx.hitmarker(); Sfx.impact("flesh", 0.0, -3.0)

## explosive crossbow: the bolt leaves the bow toward what the crosshair is on (the camera ray), flies on its own
func _bolt(w: Dictionary) -> void:
	Sfx.play("twang", -1.0)
	Controls.shots += 1
	if _soldier: _soldier.shoot()
	aim_pitch = clampf(aim_pitch + float(w["kick"]), -45.0, 45.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var fwd := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + fwd * 80.0); q.exclude = [get_rid()]
	q.collision_mask = 1   # not the invisible zone walls (layer 2)
	var h := Allies.ray(get_world_3d().direct_space_state, q, self)
	var aim: Vector3 = h["position"] if h else cam.global_position + fwd * 80.0
	var mz: Vector3 = ViewModel.muzzle if (Controls.view_fp and ViewModel.active and scope_k < 0.5) else _muzzle.global_position
	var bd := (aim - mz + Vector3(0, mz.distance_to(aim) * 0.07, 0)).normalized()
	var b := XbowBolt.fire(get_tree().current_scene, mz + bd * 0.5, bd, self)       # starts past the bow (no giant fletching on screen)
	b.radius = float(w["radius"]); b.dmg_max = float(w["dmg"][0]); b.dmg_min = float(w["dmg"][1])

## 작살총: the spear leaves the gun along the crosshair (aimed at what the centre ray hits)
func _harpoon(w: Dictionary) -> void:
	Sfx.play("harpoon_fire", -1.0)
	Controls.shots += 1
	if _soldier: _soldier.shoot()
	aim_pitch = clampf(aim_pitch + float(w["kick"]), -45.0, 45.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var fwd := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + fwd * float(w["range"])); q.exclude = [get_rid()]
	q.collision_mask = 1
	var h := Allies.ray(get_world_3d().direct_space_state, q, self)
	var aim: Vector3 = h["position"] if h else cam.global_position + fwd * float(w["range"])
	var mz: Vector3 = ViewModel.muzzle if (Controls.view_fp and ViewModel.active and scope_k < 0.5) else _muzzle.global_position
	var hp := Harpoon.fire(get_tree().current_scene, mz, (aim - mz).normalized(), self)
	hp.dmg = float(w["dmg"][0]); hp.pierce = int(w["pierce"]); hp.pin = float(w["pin"])

## tesla gun: a bolt from the electrodes to what the crosshair is on (or the zombie nearest the aim line in
## a narrow cone); then it jumps to the nearest not-yet-hit zombie within `jump` m, up to `chain` zombies,
## each jump a bit weaker; every one hit is stunned and crackles. A miss still throws a short arc forward.
func _tesla(w: Dictionary) -> void:
	Sfx.play("zap", -1.0)
	Controls.shots += 1
	if _soldier: _soldier.shoot()
	aim_pitch = clampf(aim_pitch + float(w["kick"]), -45.0, 45.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var sc := get_tree().current_scene
	var fwd := -cam.global_transform.basis.z
	var mz: Vector3 = ViewModel.muzzle if (Controls.view_fp and ViewModel.active and scope_k < 0.5) else _muzzle.global_position
	var space := get_world_3d().direct_space_state
	var rng := float(w["range"])
	var zs: Array = []
	for z in get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("combatant"):
		if z == self or not is_instance_valid(z) or not z.has_method("hit"): continue
		if ("alive" in z and not z.alive) or z.get("_dead") == true: continue
		zs.append(z)
	# first target: smallest angle off the crosshair (within ~9 deg), in range, not behind a wall
	var first: Node3D = null; var best := cos(deg_to_rad(9.0))
	for z in zs:
		var c: Vector3 = (z as Node3D).global_position + Vector3(0, 1.0, 0)
		var to := c - cam.global_position; var d := to.length()
		if d > rng or d < 0.1: continue
		var dot := fwd.dot(to / d)
		if dot < best: continue
		var q := PhysicsRayQueryParameters3D.create(mz, c); q.exclude = [get_rid(), (z as CollisionObject3D).get_rid()]; q.collision_mask = 1
		if not space.intersect_ray(q).is_empty(): continue
		best = dot; first = z
	if first == null:
		var q2 := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + fwd * 7.0); q2.exclude = [get_rid()]
		var h := space.intersect_ray(q2)
		var end: Vector3 = h["position"] if h else cam.global_position + fwd * 7.0
		_arc(sc, mz, end, 0.022)
		FxCos.pop(sc, end, Color(0.5, 0.75, 1.0), 0.6, 0.1)
		return
	var hit: Array = [first]; var from := mz; var cur: Node3D = first; var dmg := float(w["dmg"][0])
	while true:
		var at: Vector3 = cur.global_position + Vector3(0, 1.1, 0)
		_arc(sc, from, at, 0.03 if hit.size() == 1 else 0.024)
		cur.hit(int(dmg * Controls.dmg_mult), false, self)
		if cur.has_method("stun"): cur.stun(float(w["stun"]))
		FxCos.pop(sc, at, Color(0.55, 0.8, 1.0), 1.0, 0.14)
		FxCos.burst(sc, at, {"n": 10, "life": 0.25, "size": 0.06, "dir": Vector3.UP, "spread": 180.0, "vel": Vector2(2.0, 5.0),
			"grav": Vector3(0, -6, 0), "color": Color(0.7, 0.9, 1.0)})
		if hit.size() >= int(w["chain"]): break
		var nxt: Node3D = null; var nd := float(w["jump"])
		for z in zs:
			if z in hit: continue
			var d := (z as Node3D).global_position.distance_to(cur.global_position)
			if d < nd: nd = d; nxt = z
		if nxt == null: break
		hit.append(nxt); from = at; cur = nxt; dmg *= float(w["falloff"])
	FxCos.flash(sc, mz, Color(0.5, 0.7, 1.0), 3.0, 6.0, 0.12)
	Fx.hitmarker(); Sfx.impact("flesh", 0.0, -6.0)

# ------------------------------------------------------------------ 좀비 모드 신무기
var _spin := 0.0
var _saw_on := 0.0               # >0: the chainsaw is biting (chain glow, engine snarl)
var _saw_smoke_t := 0.0

## the barrels on the third-person and the first-person minigun turn with the wind-up
func _spin_barrels(delta: float) -> void:
	var rate := _spin * 28.0
	if rate <= 0.01: return
	for m in [_soldier._wmodel if _soldier else null, _vm_gun()]:
		if m == null or not is_instance_valid(m): continue
		var b := (m as Node3D).find_child("Barrels", true, false) as Node3D
		if b: b.rotate_object_local(Vector3.RIGHT, rate * delta)

func _vm_gun() -> Node3D:
	var cam := get_viewport().get_camera_3d()
	var vm = cam.get_node_or_null("ViewModel") if cam else null
	return vm._gun if vm and vm.visible and is_instance_valid(vm._gun) else null

## 전기톱 held: chain glow on while biting, exhaust puffs now and then
var _saw_snd: AudioStreamPlayer
var _saw_cut_t := 0.0
func _saw_tick(delta: float) -> void:
	_saw_on = maxf(0.0, _saw_on - delta)
	_saw_cut_t -= delta
	_saw_engine(delta)
	if _wid() != "chainsaw": return
	for m in [_soldier._wmodel if _soldier else null, _vm_gun()]:
		if m == null or not is_instance_valid(m): continue
		var ch: MeshInstance3D = (m as Node3D).get_meta("chain") if (m as Node3D).has_meta("chain") else null
		if ch == null or not is_instance_valid(ch):
			ch = ZFx.saw_chain(m); (m as Node3D).set_meta("chain", ch)
		ch.visible = _saw_on > 0.0
		if ch.visible: ch.transparency = randf_range(0.0, 0.5)
	_saw_smoke_t -= delta
	if _saw_smoke_t <= 0.0 and _soldier and _soldier._wmodel and not Controls.view_fp:
		_saw_smoke_t = 0.25 if _saw_on > 0.0 else 0.9
		ZFx.saw_smoke(get_tree().current_scene, _soldier._wmodel.global_position + Vector3(0, 0.12, 0))

## 전기톱 engine: a burbling idle while the saw is in hand; the trigger throttles up to a ~200 Hz scream,
## and it bogs down to ~160 Hz while the chain is in a zombie (two loops cross-faded by the throttle)
var _saw_idle: AudioStreamPlayer
var _saw_thr := 0.0
func _saw_engine(delta: float) -> void:
	var on := _wid() == "chainsaw" and alive and Controls.sfx_on and _swap_t <= 0.0
	if not on:
		if _saw_snd and _saw_snd.playing: _saw_snd.stop(); _saw_idle.stop()
		_saw_thr = 0.0
		return
	if _saw_snd == null:
		_saw_snd = AudioStreamPlayer.new(); _saw_snd.stream = Sfx.stream("saw_loop"); add_child(_saw_snd)
		_saw_idle = AudioStreamPlayer.new(); _saw_idle.stream = Sfx.stream("saw_idle"); add_child(_saw_idle)
	if not _saw_snd.playing: _saw_snd.play(); _saw_idle.play()
	var rev := _saw_on > 0.0
	var biting := _saw_cut_t > -0.1
	var want := (0.642 if biting else 1.0) if rev else 0.0    # (cutting ~150 Hz)
	_saw_thr = move_toward(_saw_thr, want, delta * (4.0 if want > _saw_thr else 1.8))   # quick on the throttle, slower to wind down
	var thr := _saw_thr
	_saw_snd.pitch_scale = lerpf(0.55, 1.0286, thr) + randf_range(-0.01, 0.01)        # 175 Hz loop: ~96 -> 180 Hz wide open
	_saw_snd.volume_db = lerpf(-34.0, -4.0, clampf(thr / 0.35, 0.0, 1.0))
	_saw_idle.pitch_scale = 1.0 + thr * 0.8
	_saw_idle.volume_db = lerpf(-9.0, -40.0, clampf(thr / 0.3, 0.0, 1.0))

## 전기톱 tick (every `interval` s while held): up to `hits` zombies along the bar take a bite each, are held in place
## (a short stagger) and splash; 5강: they stay slowed after
func _saw(w: Dictionary) -> void:
	if _soldier: _soldier.shoot()
	_saw_on = 0.15
	var reach := float(w["range"]); var cone := cos(deg_to_rad(float(w["arc"])))
	var fwd := -global_transform.basis.z; fwd.y = 0.0; fwd = fwd.normalized()
	var cands := []
	for c in get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("combatant"):
		if c == self or not is_instance_valid(c) or not c.has_method("hit"): continue
		if ("alive" in c and not c.alive) or c.get("_dead") == true: continue
		var to: Vector3 = (c as Node3D).global_position - global_position
		if absf(to.y) > 1.6: continue
		to.y = 0.0
		var d := to.length()
		if d > reach + 0.4 or d < 0.01 or fwd.dot(to / d) < cone: continue
		cands.append([d, c])
	_arc_extras(cands, reach, cone, fwd)
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var n := 0; var sc := get_tree().current_scene
	for e in cands:
		if n >= int(w["hits"]): break
		var t: Node3D = e[1]
		t.hit(int(round(float(w["dmg"][0]) * Controls.dmg_mult)), false, self)
		var push: Vector3 = t.global_position - global_position; push.y = 0.0
		if t.has_method("knock"): t.knock(push.normalized() * 0.6, 0.12)
		if float(w.get("slow", 0.0)) > 0.0 and t.has_method("slow"): t.slow(float(w["slow"]), 0.5)
		if (Engine.get_physics_frames() + n) % 2 == 0:
			ZFx.saw_bite(sc, t.global_position + Vector3(0, 0.85, 0) - push.normalized() * 0.3, push.normalized())
		n += 1
	if n > 0:
		if _saw_cut_t <= 0.0: _saw_cut_t = 0.22; Sfx.play("saw_cut", -3.0)
		if Engine.get_physics_frames() % 6 == 0: Fx.hitmarker()
		Controls.add_shake(0.06); Controls.vibrate(15)

## 냉동총 tick: the frost stream; every zombie in the cone (not behind a wall) is nicked and chills a step;
## a full second and a half of it freezes them solid (frozen: double damage from everything)
var _cjet: CryoJet
func _cryo(w: Dictionary) -> void:
	if _soldier: _soldier.shoot()
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var sc := get_tree().current_scene
	var fwd := -cam.global_transform.basis.z
	var fp := Controls.view_fp and ViewModel.active and scope_k < 0.5
	var mz: Vector3 = ViewModel.muzzle if fp else _muzzle.global_position
	var dir := (cam.global_position + fwd * float(w["range"]) - mz).normalized()
	if not is_instance_valid(_cjet):
		_cjet = CryoJet.new(); sc.add_child(_cjet)
	_cjet.fp = fp
	_cjet.feed(mz + dir * (0.25 if fp else 0.05), dir)
	if Engine.get_physics_frames() % 10 == 0: Sfx.play("flame", -9.0)
	var space := get_world_3d().direct_space_state
	var cone := cos(deg_to_rad(float(w["cone"])))
	var step := Weapons.interval(_wid()) / float(w["freeze"][0])
	var any := false
	for z in get_tree().get_nodes_in_group("zombie") + get_tree().get_nodes_in_group("combatant"):
		if z == self or not is_instance_valid(z) or not z.has_method("hit"): continue
		if ("alive" in z and not z.alive) or z.get("_dead") == true: continue
		var c: Vector3 = (z as Node3D).global_position + Vector3(0, 1.0, 0)
		var to := c - mz; var d := to.length()
		if d > float(w["range"]) or d < 0.01 or dir.dot(to / d) < cone: continue
		var q := PhysicsRayQueryParameters3D.create(mz, c); q.exclude = [get_rid(), (z as CollisionObject3D).get_rid()]; q.collision_mask = 1
		if not space.intersect_ray(q).is_empty(): continue
		z.hit(int(round(float(w["dmg"][0]) * Controls.dmg_mult)), false, self)
		if z.has_method("chill"): z.chill(step, float(w["freeze"][1]), float(w.get("frozen_mult", 2.0)))
		any = true
	if any and Engine.get_physics_frames() % 4 == 0: Fx.hitmarker()

## 유탄발사기: the round leaves toward the crosshair point, lifted a little so it lands there, and bursts on contact
func _lob(w: Dictionary) -> void:
	Sfx.play("launch", -1.0)
	Controls.shots += 1
	if _soldier: _soldier.shoot()
	aim_pitch = clampf(aim_pitch + float(w["kick"]), -45.0, 45.0)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var fwd := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + fwd * 60.0); q.exclude = [get_rid()]
	q.collision_mask = 1
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var aim: Vector3 = h["position"] if h else cam.global_position + fwd * 60.0
	var mz: Vector3 = ViewModel.muzzle if (Controls.view_fp and ViewModel.active and scope_k < 0.5) else _muzzle.global_position
	var v := float(w["vel"])
	var dir := _lob_dir(mz, aim, v, get_world_3d().direct_space_state, [get_rid()])
	var b := XbowBolt.lob_fire(get_tree().current_scene, mz + dir * 0.4, dir, self, v)
	b.radius = float(w["radius"]); b.dmg_max = float(w["dmg"][0]); b.dmg_min = float(w["dmg"][1])
	if Net.game: Net.p_event.rpc("lob", [mz + dir * 0.4, dir * v, float(w["radius"])])
	FxCos.pop(get_tree().current_scene, mz + dir * 0.3, Color(1.0, 0.8, 0.5), 0.8, 0.08)
	FxCos.burst(get_tree().current_scene, mz + dir * 0.4, {"n": 8, "life": 0.8, "size": 0.3, "mat": FxCos.glow_mat("glow", false), "dir": dir, "spread": 25.0,
		"vel": Vector2(0.8, 2.0), "grav": Vector3(0, 0.5, 0), "color": Color(0.85, 0.85, 0.83, 0.35)})
	Controls.add_shake(0.25); Controls.vibrate(30)

## launch direction at speed v that lands on `to`: the flat arc, or - when a low wall / car is in its way - the
## lowest steeper one that clears it (a lob over cover); out of reach = 45 deg toward it
static func _lob_dir(from: Vector3, to: Vector3, v: float, space: PhysicsDirectSpaceState3D = null, ex: Array[RID] = []) -> Vector3:
	var d := to - from; var flat := Vector3(d.x, 0, d.z); var x := flat.length(); var y := d.y; var g := 9.8
	if x < 0.05: return d.normalized()
	var disc := v * v * v * v - g * (g * x * x + 2.0 * y * v * v)
	if disc < 0.0: return (flat / x * cos(PI / 4.0) + Vector3.UP * sin(PI / 4.0)).normalized()
	var lo := atan((v * v - sqrt(disc)) / (g * x)); var hi := atan((v * v + sqrt(disc)) / (g * x))
	var mk := func(a: float) -> Vector3: return (flat / x * cos(a) + Vector3.UP * sin(a)).normalized()
	if space == null: return mk.call(lo)
	for k in 9:                                       # flat first, then steeper toward the high arc
		var a := lerpf(lo, hi, k / 8.0)
		if _lob_clear(space, from, mk.call(a) * v, to, ex): return mk.call(a)
	return mk.call(lo)

## does a round fired with `vel` from `from` reach (about) `to` before touching anything else?
static func _lob_clear(space: PhysicsDirectSpaceState3D, from: Vector3, vel: Vector3, to: Vector3, ex: Array[RID]) -> bool:
	var p := from; var v := vel
	for i in 60:
		var n := p + v * 0.05; v.y -= 9.8 * 0.05
		var q := PhysicsRayQueryParameters3D.create(p, n); q.exclude = ex; q.collision_mask = 1
		var h := space.intersect_ray(q)
		if h: return (h["position"] as Vector3).distance_to(to) < 1.5
		if n.distance_to(to) < 0.6: return true
		p = n
	return false

## a jagged lightning bolt a -> b (two flickers, offsets across the line, fattest in the middle)
static func _arc(sc: Node, a: Vector3, b: Vector3, w: float) -> void:
	var d := b - a; var L := d.length()
	if L < 0.05: return
	var side := d.cross(Vector3.UP).normalized(); if side.length() < 0.1: side = Vector3.RIGHT
	var up := side.cross(d / L)
	for flick in 2:
		var n := maxi(4, int(L / 0.6))
		var pts := [a]
		for i in range(1, n):
			var t := float(i) / n; var amp := sin(PI * t) * minf(0.35, L * 0.08)
			pts.append(a + d * t + side * randf_range(-amp, amp) + up * randf_range(-amp, amp))
		pts.append(b)
		if flick == 0: FxCos._bolt_line(sc, pts, w, 0.14)
		else: sc.get_tree().create_timer(0.05).timeout.connect(func() -> void: if is_instance_valid(sc): FxCos._bolt_line(sc, pts, w * 0.8, 0.12))

static var _nail_mesh: CylinderMesh
static func _nail_m() -> CylinderMesh:
	if _nail_mesh == null:
		_nail_mesh = CylinderMesh.new(); _nail_mesh.top_radius = 0.022; _nail_mesh.bottom_radius = 0.009; _nail_mesh.height = 0.2   # chunky so it reads on a phone
		_nail_mesh.radial_segments = 6; _nail_mesh.rings = 1
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.85, 0.87, 0.9); m.metallic = 0.6; m.roughness = 0.25
		m.emission_enabled = true; m.emission = Color(0.35, 0.36, 0.4); _nail_mesh.material = m
	return _nail_mesh

## the nail itself flying (fast, but you see it) with a thin bright streak
func _fly_nail(a: Vector3, b: Vector3) -> void:
	var n := MeshInstance3D.new(); n.mesh = _nail_m(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(n)
	var d := (b - a); var L := d.length()
	if L < 0.05: n.queue_free(); return
	n.global_transform = Transform3D(Basis.looking_at(d / L) * Basis(Vector3.RIGHT, PI * 0.5), a)
	var tw := n.create_tween(); tw.tween_property(n, "global_position", b, L / 38.0); tw.tween_callback(n.queue_free)
	FxCos.tracer("tr_basic", get_tree().current_scene, a, b)

## a nail left sticking out of the zombie where it went in (falls away with it)
func _stick_nail(z: Node, at: Vector3, dir: Vector3) -> void:
	var n := MeshInstance3D.new(); n.mesh = _nail_m(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z.add_child(n)
	n.global_transform = Transform3D(Basis.looking_at(dir) * Basis(Vector3.RIGHT, PI * 0.5), at - dir * 0.04)
	get_tree().create_timer(4.0).timeout.connect(func() -> void: if is_instance_valid(n): n.queue_free())

## double barrel: a big orange flash + a puff of grey smoke at the muzzle, a hard camera kick
func _big_flash() -> void:
	var sc := get_tree().current_scene
	var mz: Vector3 = ViewModel.muzzle if (Controls.view_fp and ViewModel.active and scope_k < 0.5) else _muzzle.global_position
	var fwd := -get_viewport().get_camera_3d().global_transform.basis.z
	FxCos.pop(sc, mz + fwd * 0.25, Color(1.0, 0.7, 0.3), 1.3, 0.08)
	FxCos.flash(sc, mz, Color(1.0, 0.75, 0.4), 2.5, 4.0, 0.08)
	var sm := FxCos.glow_mat("glow", false)
	FxCos.burst(sc, mz + fwd * 0.9, {"n": 12, "life": 0.9, "size": 0.32, "mat": sm, "dir": fwd, "spread": 22.0, "vel": Vector2(1.0, 2.6),
		"grav": Vector3(0, 0.6, 0), "damp": Vector2(2, 3), "scale": Vector2(0.8, 1.8), "color": Color(0.9, 0.9, 0.88, 0.32)})
	Controls.add_shake(0.5); Controls.vibrate(60)

## a smaller splash where shot lands on a zombie
func _blood_fx(at: Vector3, dir: Vector3) -> void:
	var bm := FxCos.glow_mat("glow", false)
	FxCos.burst(get_tree().current_scene, at, {"n": 16, "life": 0.45, "size": 0.1, "mat": bm, "dir": (dir + Vector3(0, 0.4, 0)).normalized(), "spread": 35.0,
		"vel": Vector2(2.0, 4.5), "grav": Vector3(0, -12, 0), "scale": Vector2(0.6, 1.3), "color": Color(0.6, 0.04, 0.04)})

## blood splash + a short white impact ring where a heavy blow lands
func _melee_fx(at: Vector3, dir: Vector3) -> void:
	var sc := get_tree().current_scene
	var bm := FxCos.glow_mat("glow", false)          # soft round drops, not squares
	FxCos.burst(sc, at, {"n": 34, "life": 0.55, "size": 0.12, "mat": bm, "dir": (dir + Vector3(0, 0.6, 0)).normalized(), "spread": 40.0,
		"vel": Vector2(2.5, 5.5), "grav": Vector3(0, -12, 0), "scale": Vector2(0.6, 1.4), "color": Color(0.6, 0.04, 0.04)})
	FxCos.burst(sc, at, {"n": 10, "life": 0.35, "size": 0.22, "mat": bm, "dir": Vector3.UP, "spread": 180.0,
		"vel": Vector2(0.5, 1.5), "grav": Vector3(0, -4, 0), "color": Color(0.45, 0.02, 0.02)})
	FxCos.shock(sc, at, Color(1, 0.95, 0.85, 0.8), 0.28, 0.16, true)
	FxCos.pop(sc, at, Color(1.0, 0.85, 0.6), 0.9, 0.12)

func _impact(pos: Vector3) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.08; sm.height = 0.16; m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.8, 0.3); mat.emission_enabled = true; mat.emission = Color(1, 0.6, 0.1)
	m.material_override = mat
	get_tree().current_scene.add_child(m)
	m.global_position = pos
	get_tree().create_timer(0.25).timeout.connect(m.queue_free)

func _tracer(a: Vector3, b: Vector3) -> void:
	FxCos.tracer(Profile.equipped("tracer"), get_tree().current_scene, a, b)
	if Net.game: Net.p_shot.rpc(_muzzle.global_position, b)       # co-op: teammates see the shot in my tracer style
	return
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.03, 0.03, (b - a).length()); m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.85, 0.4); mat.emission_enabled = true; mat.emission = Color(1, 0.7, 0.2)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	get_tree().current_scene.add_child(m)
	m.global_position = (a + b) * 0.5
	if a.distance_to(b) > 0.01:
		m.look_at(b, Vector3.UP)
	get_tree().create_timer(0.04).timeout.connect(m.queue_free)

func _muzzle_flash() -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.8, 0.4); l.light_energy = 3.0; l.omni_range = 4.0
	_muzzle.add_child(l)
	get_tree().create_timer(0.04).timeout.connect(l.queue_free)
