extends SceneTree
func _initialize() -> void:
	_run()
func _shot(sc, pos: Vector3, look: Vector3, name: String) -> void:
	sc.player.global_position = pos
	sc.player.velocity = Vector3.ZERO
	sc.player.face(look)
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/qs_%s.png" % name)
	print(name, " y=", snappedf(sc.player.global_position.y, 0.01))
func _run() -> void:
	await process_frame; await process_frame
	root.get_node("Controls").sel_map = "quarter"
	change_scene_to_file("res://BombMode.tscn")
	for i in 90: await process_frame
	var sc = current_scene
	while sc.state != "live": await process_frame
	for b in sc.bots: b.frozen = true; b.visible = false; b.global_position = Vector3(0, -50, 0)
	sc.player.invuln_t = 9999.0
	await _shot(sc, Vector3(1, 1, 40), Vector3(1, 1, 20), "att")
	await _shot(sc, Vector3(-2, 4.2, -18), Vector3(8, 0, 0), "catwalk")
	await _shot(sc, Vector3(23, -1.8, 6), Vector3(23, -2, 24), "tunnel")
	await _shot(sc, Vector3(42, 3.0, -25), Vector3(25, 0, -15), "dock")
	await _shot(sc, Vector3(-33, 2.8, -6), Vector3(-45, 0, -25), "courtyard")
	await _shot(sc, Vector3(30, 4.5, -35), Vector3(40, 0, -15), "balcony")
	# walk test: up the catwalk stairs (map 50,29 -> 50,21 is down; go up from 50,21)
	sc.player.global_position = Vector3(-5, 1.0, -28)
	quit()
