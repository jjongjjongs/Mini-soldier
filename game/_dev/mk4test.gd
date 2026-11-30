extends SceneTree
## scaffold + stairs and the passage pieces, the real way: editor check, walk them, bots
const OBJS := [["scaffold_stairs", 15, -15, 0],
	["tunnel_entrance", -26, 20, 180], ["tunnel_straight", -21.5, 20, 0], ["tunnel_corner", -17, 20, 0],
	["tunnel_straight", -17, 15.5, 90], ["tunnel_entrance", -17, 11, 90], ["container", 10, 15, 30], ["sandbags", 0, 8, 0]]
const SPOTS := [["sp_ffa", 0, 0, 0], ["sp_ffa", 15, 6, -15], ["sp_ffa", -21.5, 0.1, 20], ["sp_ffa", -17, 0.1, 15.5], ["sp_ffa", 20, 0, 20]]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var objs := []
	for o in OBJS: objs.append([o[0], o[1], 0.0, o[2], o[3], 1.0, "", MapKit.default_mode(o[0])])
	for s in SPOTS: objs.append([s[0], s[1], s[2], s[3], 0.0, 1.0, "", 0])
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"size": 60, "theme": "city", "objs": objs}; me._rebuild(); me._name.text = "비계·개구 시험"
	print("CHECK ", me.check())
	var map := me._objs_root.get_navigation_map()
	for i in SPOTS.size():
		var a := Vector3(SPOTS[i][1], SPOTS[i][2], SPOTS[i][3])
		var cp := NavigationServer3D.map_get_closest_point(map, a)
		var path := NavigationServer3D.map_get_path(map, cp, Vector3(0, 0, 0), true)
		print("NAV ", a, " closest ", cp, " end ", path[path.size() - 1] if path.size() else "none")
	me._view("3d"); me._target = Vector3(-2, 0, 3); me._dist = 42.0; me._place_cam()
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mk4_editor.png")
	var id := me._save()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var walk := func(a, b: Vector3, frames: int, shot := "") -> Vector3:
		if a != null: pl.global_position = a; pl.velocity = Vector3.ZERO
		var maxy := -9.0
		for f in frames:
			pl.face(Vector3(b.x, pl.global_position.y + 1.4, b.z)); C.move = Vector2(0, -1)
			await physics_frame
			maxy = maxf(maxy, pl.global_position.y)
			if shot != "" and f == frames / 3: root.get_viewport().get_texture().get_image().save_png("/tmp/mk4_%s.png" % shot)
			if Vector2(pl.global_position.x - b.x, pl.global_position.z - b.z).length() < 0.6: break
		C.move = Vector2.ZERO
		print("   max y %.2f" % maxy)
		return pl.global_position
	var e1: Vector3 = await walk.call(Vector3(4.0, 1, -17.25), Vector3(17.6, 1, -17.25), 420, "scaffold")
	print("SCAFFOLD both flights -> (%.1f, %.2f, %.1f)" % [e1.x, e1.y, e1.z])
	var e1b: Vector3 = await walk.call(null, Vector3(15, 1, -15), 80)
	print("SCAFFOLD onto the 6 m deck -> y %.2f" % e1b.y)
	var e2: Vector3 = await walk.call(Vector3(-30, 1, 20), Vector3(-17, 1, 20), 300, "tunnel")
	var e3: Vector3 = await walk.call(null, Vector3(-17, 1, 7), 260)
	print("TUNNEL in -> corner (%.1f, %.1f) -> out (%.1f, %.1f)" % [e2.x, e2.z, e3.x, e3.z])
	MapEditor.test_bots = -1
	C.sel_map = id; C.reset()
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 30: await process_frame
	sc = current_scene
	sc.player.global_position = Vector3(0, 30, 0)
	var high := 0; var inside := 0
	var seen := {}
	for f in 2400:
		await physics_frame
		if f % 30 == 0:
			for b in sc.find_children("*", "BotPlayer", true, false):
				var p: Vector3 = (b as Node3D).global_position
				if p.y > 2.5: seen["h" + b.name] = true
				if p.x < -15 and p.x > -28 and p.z > 9 and p.z < 22 and p.y < 2: seen["t" + b.name] = true
	for k in seen: if k.begins_with("h"): high += 1
	for k in seen: if k.begins_with("t"): inside += 1
	print("BOTS up the scaffold: ", high, " in the passage: ", inside)
	quit()
