extends SceneTree
## 스폰 세워보기 finds spawns that will not stand where they were put; and the game does the same with them
## (a spawn inside the 8 m block is pushed up onto its top - the phone screenshot)
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	var res := ModelLib.load_source(OS.get_environment("MS_IMPORT_DIR") + "/low_hall.glb")
	var mid := String(Workshop.get_item(ModelLib.add(res, "낮은 홀", {"height": 0.0, "unit": 1.0, "rx": 0, "ry": 0, "col": "shape", "floor": true}, null))["data"]["mid"])
	ModelLib.map_meta = {}
	var m := MapKit.info(mid); var off: Array = m["off"]
	var ox := -float(off[0]); var oz := -float(off[1])
	var objs := [[mid, ox, 0.05, oz, 0.0, 1.0, "", 1],
		["sp_red", -8.0 + ox, 0.25, -4.0 + oz, 0.0, 1.0, "", 0],          # in the hall: fine
		["sp_red", -4.0 + ox, 5.0, 2.0 + oz, 0.0, 1.0, "", 0],             # inside the 2.4 .. 10.4 m block
		["sp_blue", 20.0 + ox, 0.25, -20.0 + oz, 0.0, 1.0, "", 0],         # open ground: fine
		["sp_blue", 22.0 + ox, 0.25, 20.0 + oz, 0.0, 1.0, "", 0]]
	var me := MapEditor.new(); current_scene.add_child(me)
	for i in 10: await process_frame
	me._d = {"size": 60, "w": 60, "h": 60, "theme": "city", "as_is": true, "models": {mid: m}, "objs": objs}; me._rebuild()
	for i in 5: await physics_frame
	var bad: Array = await me.stand_check()
	print("STAND CHECK ", bad.map(func(x): return x[1]))
	var id := me._save()
	me.queue_free()
	var C = root.get_node("Controls")
	C.sel_map = id; C.reset(); C.view_fp = false
	MapEditor.test_bots = 0
	change_scene_to_file("res://TeamDeathmatch.tscn")
	for i in 60: await process_frame
	var pl = current_scene.player
	pl.respawn_at(Vector3(-4.0 + ox, 5.0 + 1.0, 2.0 + oz))                 # the match puts you there (marker + 1 m)
	for i in 120: await physics_frame
	print("GAME: spawned inside the block -> ends at y %.2f (block top 10.65)" % pl.global_position.y)
	Workshop.remove(id)
	quit()
