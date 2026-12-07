extends SceneTree
## shotgun spread, real fire path: 데스매치, player's own _shoot() at a bot standing d metres away (open air, chest aim).
## per distance: pellets that hit per shot, one-shot kills (body), standing and moving spread.
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var C = root.get_node("Controls")
	C.sel_map = "downtown"; C.reset(); C.view_fp = true; C.loadout = ["shotgun", "pistol", "knife"]; C.dm_count = 2
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 90: await process_frame
	var sc = current_scene; var pl = sc.player
	var bot = sc.get_tree().get_nodes_in_group("bots")[0]
	bot.set_physics_process(false); pl.set_physics_process(false)
	var wid: String = OS.get_environment("GUN") if OS.has_environment("GUN") else "shotgun"
	var w := Weapons.get_w(wid)
	for moving in [false, true]:
		var line := "%s %s:" % [wid, "move " if moving else "stand"]
		for d in [3.0, 6.0, 10.0, 15.0]:
			var hits := 0; var kills := 0; var n := 40
			for k in n:
				var base := Vector3(0, 60, 0)
				if not bot.alive: bot.respawn_at(base + Vector3(0, 0, -d))
				bot.global_position = base + Vector3(0, 0, -d); bot.hp = 100000; bot.invuln_t = 0.0; bot.set_physics_process(false)
				pl.global_position = base
				pl.face(bot.global_position + Vector3(0, 0.9, 0))
				await physics_frame; await physics_frame; await process_frame
				var cam := root.get_viewport().get_camera_3d()
				cam.global_position = base + Vector3(0, 1.3, 0); cam.look_at(bot.global_position + Vector3(0, 0.95, 0))
				C.spread_deg = float(w["spread"][0]) + (2.0 if moving else 0.0)
				C.spread_deg = minf(C.spread_deg, float(w["spread"][1]))
				var hp0: int = bot.hp
				var hpb: int = bot.hp
				pl._shoot(w)
				var dealt: int = hp0 - int(bot.hp)
				hits += mini(int(w["pellets"]), int(round(float(dealt) / float(w["dmg"][0]))))
				if dealt >= 100: kills += 1
				await process_frame
			line += "  %dm %.1f발 %d%%킬" % [d, float(hits) / n, kills * 100 / n]
		print(line)
	quit()
