extends SceneTree
func _initialize() -> void:
	_run()
func _w(n): 
	for i in n: await physics_frame
func _bots():
	var a = []
	for n in root.get_tree().get_nodes_in_group("combatant"):
		if n.has_method("_throw_nade"): a.append(n)
	return a
func _player():
	for n in root.get_tree().get_nodes_in_group("combatant"):
		if n.has_method("_set_crouch"): return n
func _drop(at: Vector3, by):
	var G = load("res://grenade.gd")
	return G.spawn(current_scene, at, Vector3.ZERO, by)
func _run() -> void:
	var C = root.get_node("Controls")
	# --- FFA ---
	change_scene_to_file("res://Deathmatch.tscn"); await _w(20)
	var p = _player(); var b = _bots()[0]
	for x in _bots(): x.set_physics_process(false)          # freeze bots (no shooting)
	b.invuln_t = 0.0; b.global_position = Vector3(0, 0, 12); p.invuln_t = 0.0
	p.global_position = Vector3(0, 0, -12); p.set_physics_process(false)
	await _w(3)
	_drop(b.global_position + Vector3(0.8, 0.3, 0), p); await _w(170)
	print("FFA bot hp after nade@0.8m (expect ~", 100 - 83, "):", b.hp, " alive:", b.alive)
	C.hp = 100
	_drop(p.global_position + Vector3(0.6, 0.3, 0), p); await _w(170)
	print("self dmg (expect ~41-42 lost):", 100 - C.hp)
	# --- TDM ---
	change_scene_to_file("res://TeamDeathmatch.tscn"); await _w(20)
	p = _player()
	for x in _bots(): x.set_physics_process(false)
	var ally = null; var enemy = null
	for x in _bots():
		if x.team == p.team and ally == null: ally = x
		if x.team != p.team and enemy == null: enemy = x
	ally.invuln_t = 0.0; enemy.invuln_t = 0.0
	ally.global_position = Vector3(-6, 0, -12); enemy.global_position = Vector3(6, 0, -12)
	p.global_position = Vector3(0, 0, 14); await _w(3)
	_drop(ally.global_position + Vector3(0.8, 0.3, 0), p)
	_drop(enemy.global_position + Vector3(0.8, 0.3, 0), p); await _w(170)
	print("TDM ally hp (expect 100):", ally.hp, "  enemy hp (expect ~17):", enemy.hp)
	# cover: box at (8,1.5,4) size 3 spans z 2.5..5.5
	var e2 = null
	for x in _bots():
		if x.team != p.team and x != enemy: e2 = x
	e2.invuln_t = 0.0; e2.hp = 100; e2.global_position = Vector3(8, 0, 6.0); await _w(3)
	_drop(Vector3(8, 0.3, 2.2), p); await _w(170)
	print("behind cover hp (expect 100):", e2.hp)
	# bots use grenades
	change_scene_to_file("res://TeamDeathmatch.tscn"); await _w(1500)
	var used = 0
	for x in _bots(): used += 2 - x.nades
	print("bot grenades thrown in ~25s:", used)
	quit()
