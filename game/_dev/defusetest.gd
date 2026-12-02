extends SceneTree
## 폭탄전: plant at the player's feet, hold 해체 as the defender: how long until it is defused
var C
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	C = root.get_node("Controls")
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for sp in ["res://door_use.gd", "res://door.gd", "res://radar.gd", "res://jump_piece.gd"]: (load(sp) as GDScript).reload()
	C.reset(); C.set_zmode(false); C.view_fp = false; C.sel_map = "oldtown"
	change_scene_to_file("res://BombMode.tscn")
	var sc: Node = null
	for i in 600:
		await process_frame
		sc = current_scene
		if sc and sc.get("state") == "live": break
	var pl: CharacterBody3D = sc.player
	for b in sc.bots: (b as Node).set_physics_process(false); (b as Node).set_process(false)
	sc.att_team = 1 - pl.team
	sc.bomb_state = "planted"; sc.bomb_t = 40.0; sc.bomb_pos = pl.global_position
	var t0 := Time.get_ticks_msec(); var frames := 0
	while sc.bomb_state == "planted" and frames < 900:
		C.act_held = true; C.move = Vector2.ZERO
		await physics_frame; frames += 1
		if frames % 60 == 0: print("  t ", frames / 60, " state ", sc.state, " prog %.2f" % sc.defuse_prog, " dist %.2f" % pl.global_position.distance_to(sc.bomb_pos), " alive ", pl.alive, " team ", pl.team, " att ", sc.att_team, " label '", C.act_label, "'")
	C.act_held = false
	print("DEFUSE done ", sc.bomb_state, " after %.2f s of game time (%d physics frames)" % [frames / 60.0, frames])
	quit()
