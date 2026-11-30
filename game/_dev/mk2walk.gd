extends SceneTree
## 2nd-batch map objects, the real way: a map with each of them, the editor's 점검 (spawns on top of / inside them),
## then the player walks through / up each one in a match (deathmatch, no bots)
const OBJS := [["container_through", -25, -25], ["stairs", 0, -25], ["container_stack", 25, -25], ["watchtower", -25, 10],
	["footbridge", 5, 15], ["warehouse", 30, 15], ["shop_open", -10, 30], ["wall_door", 25, 32], ["container_open", -30, 30], ["wall_window", 10, 32]]
const SPOTS := [["sp_ffa", 0, 0, 0], ["sp_ffa", 2.4, 3.2, -25], ["sp_ffa", 25, 5.2, -25.5], ["sp_ffa", -25, 4.1, 10], ["sp_ffa", 5, 4.2, 15],
	["sp_ffa", 30, 0, 15], ["sp_ffa", -25, 0.1, -25], ["sp_ffa", -10, 0.2, 30]]
# name, start, look-at / walk target, frames
const WALKS := [["컨테이너 앞뒤 통과", Vector3(-31, 1, -25), Vector3(-19, 1, -25), 220],
	["계단", Vector3(-6, 1, -25), Vector3(2.4, 4, -25), 200],
	["컨테이너 2단 계단", Vector3(33, 1, -26.95), Vector3(23.6, 6, -26.95), 300],
	["감시탑", Vector3(-34, 1, 9.25), Vector3(-25, 5, 9.25), 260],
	["육교 넘어가기", Vector3(-9, 1, 15), Vector3(21, 1, 15), 480],
	["창고 관통", Vector3(18, 1, 15), Vector3(42, 1, 15), 380],
	["상가 들어가기", Vector3(-10, 1, 20), Vector3(-10, 1, 29), 160],
	["문 뚫린 벽 통과", Vector3(25, 1, 28), Vector3(25, 1, 36), 140]]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var objs := []
	for o in OBJS: objs.append([o[0], o[1], 0.0, o[2], 0.0, 1.0, "", true])
	for s in SPOTS: objs.append([s[0], s[1], s[2], s[3], 0.0, 1.0, "", false])
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"size": 80, "theme": "city", "objs": objs}; me._rebuild(); me._name.text = "2차 오브젝트 시험"
	for i in 5: await process_frame
	print("CHECK ", me.check()["ok"])
	var map := me._objs_root.get_navigation_map()
	for i in SPOTS.size():
		var a := Vector3(SPOTS[i][1], SPOTS[i][2], SPOTS[i][3])
		var cp := NavigationServer3D.map_get_closest_point(map, a)
		var b := Vector3(0, 0, 0)
		var path := NavigationServer3D.map_get_path(map, cp, b, true)
		print("NAV ", a, " closest ", cp, " path end ", path[path.size() - 1] if path.size() else "none")
	me._view("3d"); me._dist = 70.0; me._place_cam()
	for i in 10: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/mk2w_editor.png")
	var id := me._save()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	var k := 0
	for w in WALKS:
		pl.global_position = w[1]; pl.velocity = Vector3.ZERO
		var tgt: Vector3 = w[2]
		var maxy := -9.0
		for f in int(w[3]):
			pl.face(Vector3(tgt.x, pl.global_position.y + 1.4, tgt.z))
			C.move = Vector2(0, -1)
			await physics_frame
			maxy = maxf(maxy, pl.global_position.y)
			if f == int(w[3]) / 2:
				root.get_viewport().get_texture().get_image().save_png("/tmp/mk2w_%d.png" % k)
			if Vector2(pl.global_position.x - tgt.x, pl.global_position.z - tgt.z).length() < 0.8: break
		C.move = Vector2.ZERO
		var p: Vector3 = pl.global_position
		print("WALK %s  end (%.1f, %.1f, %.1f)  left %.1f m  highest %.2f" % [w[0], p.x, p.y, p.z, Vector2(p.x - tgt.x, p.z - tgt.z).length(), maxy])
		k += 1
	MapEditor.test_bots = -1
	quit()
