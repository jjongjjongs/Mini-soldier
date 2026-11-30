extends SceneTree
## indoor props, the real way: editor (실내 category, window wall) -> 점검 -> match: the first shot through a window
## shatters the pane and still hits the bot behind it; shelves / lockers / desk block; chairs are decoration
const OBJS := [["window_wall", 0, 0, 0, 0], ["wall_conc", -3.5, 0, 0, 0], ["wall_conc", 3.5, 0, 0, 0],
	["shelf_tall", -6, 0, -5, 0], ["shelf_long", -2, 0, -6, 0], ["pallet_rack", 4, 0, -7, 0], ["lockers", 7, 0, -3, 270],
	["desk_office", -4, 0, 4, 0], ["chair_office", -4, 0, 4.8, 180], ["desk_school", 2, 0, 4, 0], ["chair_fold", 2, 0, 4.6, 0], ["drum1", 6, 0, 4, 0]]
const SPOTS := [["sp_ffa", 0, 0, 8], ["sp_ffa", 0, 0, -10]]
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var objs := []
	for o in OBJS: objs.append([o[0], o[1], o[2], o[3], o[4], 1.0, "", MapKit.default_mode(o[0])])
	for s in SPOTS: objs.append([s[0], s[1], s[2], s[3], 0.0, 1.0, "", 0])
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"size": 40, "w": 40, "h": 40, "theme": "city", "objs": objs}; me._rebuild(); me._name.text = "실내 시험"
	print("CHECK ", me.check())
	me._cat = "실내"; me._catalog()
	me._view("3d"); me._target = Vector3(0, 0, -1); me._dist = 22.0; me._place_cam()
	for i in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/pr_editor.png")
	var id := me._save()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 1
	change_scene_to_file("res://Deathmatch.tscn")
	for i in 60: await process_frame
	var sc = current_scene; var pl = sc.player
	var bots: Array = sc.find_children("*", "BotPlayer", true, false)
	print("PANES ", GlassPane.all.size(), " bots ", bots.size())
	var b = bots[0]
	b.frozen = true; b.global_position = Vector3(0.4, 0.05, -3.0); b.velocity = Vector3.ZERO
	pl.global_position = Vector3(-0.4, 0.05, 5.0); pl.velocity = Vector3.ZERO
	for i in 20:
		pl.face(Vector3(0.4, 1.6, -3.0)); await physics_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/pr_before.png")
	var hp0: int = b.hp
	var cam := root.get_viewport().get_camera_3d()
	print("CAM y %.2f" % cam.global_position.y)
	var f := -cam.global_transform.basis.z
	var dq := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + f * 50.0); dq.collision_mask = 1; dq.exclude = [pl]
	var dh: Dictionary = pl.get_world_3d().direct_space_state.intersect_ray(dq)
	print("AIM from ", cam.global_position, " dir ", f, " hits ", dh.get("collider"), " at ", dh.get("position"))
	C.spread_deg = 0.0; pl._fire_cd = 0.0; pl._shoot(Weapons.get_w("pistol"))
	for i in 3: await physics_frame
	var brk := []
	for g in GlassPane.all: brk.append((g as GlassPane).broken)
	print("SHOT 1: panes broken ", brk, " bot hp %d -> %d" % [hp0, b.hp])
	for i in 30: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/pr_after.png")
	# solid / decoration
	var sp: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	for t in [["locker", Vector3(7, 1.0, -1.5), Vector3(7, 1.0, -4.5)], ["desk top", Vector3(-4, 2, 4), Vector3(-4, 0, 4)], ["shelf board", Vector3(-6, 3, -5), Vector3(-6, 0, -5)],
			["chair (deco)", Vector3(2, 2, 4.6), Vector3(2, 0.05, 4.6)], ["pane (intact, layer 2)", Vector3(-0.4, 1.5, 2), Vector3(-0.4, 1.5, -2)]]:
		var q := PhysicsRayQueryParameters3D.create(t[1], t[2]); q.collision_mask = 3
		var h: Dictionary = sp.intersect_ray(q)
		print("RAY %s: %s" % [t[0], ("hit y %.2f" % (h["position"] as Vector3).y) if h else "clear"])
	# grenade blast breaks the other pane
	Grenade.spawn(sc, Vector3(-0.4, 0.3, 1.0), Vector3.ZERO, pl)
	for i in 200: await physics_frame
	print("GRENADE: left pane broken ", (GlassPane.all[0] as GlassPane).broken)
	quit()
