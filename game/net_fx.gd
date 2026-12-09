class_name NetFx
extends RefCounted
## Co-op: boss effects replayed on the clients (the host runs the real attack; clients only see / hear it).
## Host side: NetFx.send(boss, [kind, ...]) / NetFx.world([kind, ...]); client side: play / play_world.

static func send(z: Node, a: Array) -> void:
	if Net.is_host() and Net.game and int(z.get("net_id")) != 0:
		Net.z_event.rpc(z.net_id, "fx", a)

static func world(a: Array) -> void:
	if Net.is_host() and Net.game: Net.h_event.rpc("fx", a)

## an effect attached to a mirrored zombie / boss
static func play(z: Node3D, a: Array) -> void:
	if a.is_empty(): return
	match String(a[0]):
		"snd": Sfx.play_at(String(a[1]), z.global_position + Vector3(0, 1.5, 0), float(a[2]))    # BossBase._snd
		"scream":
			FxCos.shock(z.get_parent(), z.global_position + Vector3(0, 2.4, 0), Color(1.0, 0.45, 0.35), 5.0, 0.6, true)
			FxCos.shock(z.get_parent(), z.global_position + Vector3(0, 0.1, 0), Color(1.0, 0.4, 0.3), 18.0, 0.9)
		"flame":                                        # [flame, nozzle, aim]: keeps a jet lit for ~0.3 s
			if z.has_method("flame"): z.flame(a[1], a[2])
		"stars", "crash":
			FxCos.burst(z.get_parent(), z.global_position + Vector3(0, 1.4, 0), {"n": 18, "life": 0.7, "size": 0.35, "vel": Vector2(1.5, 4), "grav": Vector3(0, -6, 0),
				"mat": FxCos.glow_mat("glow", false), "ramp": FxCos.ramp([Color(0.6, 0.57, 0.52, 0.9), Color(0.45, 0.42, 0.4, 0.0)])})

## an effect in the world (slam rings, fire patches, thrown rocks / grenades, explosions)
static func play_world(root: Node, a: Array) -> void:
	if a.is_empty(): return
	match String(a[0]):
		"slam":
			var p: Vector3 = a[1]
			Sfx.play_at("br_slam", p, 2.0); Controls.shake = maxf(Controls.shake, 0.5)
			FxCos.shock(root, p + Vector3(0, 0.12, 0), Color(0.85, 0.7, 0.5), float(a[2]), 0.5)
		"patch":
			var fp := FirePatch.new(); fp.target = null; fp.dps = 0.0
			root.add_child(fp); fp.global_position = a[1]
			Sfx.play_at("fi_ignite", a[1], -8.0)
		"boom":
			var p2: Vector3 = a[1]
			Sfx.play_at("fi_tank", p2, 3.0)
			FxCos.flash(root, p2, Color(1, 0.6, 0.2), 8.0, 12.0, 0.3)
			FxCos.burst(root, p2, {"n": 30, "life": 0.8, "size": 0.8, "vel": Vector2(3, 7), "grav": Vector3(0, 2, 0), "mat": FxCos.glow_mat("glow"),
				"ramp": FxCos.ramp([Color(1, 0.9, 0.5, 1), Color(1, 0.45, 0.1, 0.8), Color(0.3, 0.1, 0.05, 0.0)])})
		"rock":                                         # [rock, from, to]: a harmless copy of the brute's throw
			var r := BruteDebris.new(); r.target = null; r.dmg = 0
			root.add_child(r); r.launch(a[1], a[2], [])
		"lob":                                          # [lob, from, vel, radius]: a teammate's grenade-launcher round (no damage here)
			var lb := XbowBolt.lob_fire(root, a[1], a[2], null, (a[2] as Vector3).length()); lb.fake = true; lb.radius = float(a[3])
		"nade":                                         # [nade, from, vel]: a harmless copy of the soldier's grenade
			var g := Grenade.spawn(root, a[1], a[2], null, String(a[3]) if a.size() > 3 else "frag"); g.dmg_k = 0.0; g.set_meta("fake", true)
			if a.size() <= 3: g.boom_snd = "ar_nade"           # (the checkpoint soldier's; teammates' grenades send their kind)
