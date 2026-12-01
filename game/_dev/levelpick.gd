extends SceneTree
## a tap with more than one standing height under it asks 위 / 아래 (bridge, cave ledge) or the floors (building);
## a car (no room under it) does not ask; a dragged spawn stays on its level
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	change_scene_to_file("res://Menu.tscn")
	for i in 30: await process_frame
	for fname in ["bridge.glb", "two_storey.glb"]:
		var hub := WorkshopScreen.new(); current_scene.add_child(hub)
		for i in 5: await process_frame
		hub._open_editor("model", "")
		for i in 10: await process_frame
		var scr: ModelImportScreen = hub.get_child(hub.get_child_count() - 1)
		var f: Dictionary = {}
		for x in ModelLib.scan(): if x["name"] == fname: f = x
		await scr._open(f)
		await scr._as_map()
		for i in 20: await process_frame
		var me: MapEditor = null
		for c in hub.get_children(): if c is MapEditor: me = c
		var o0: Array = me._d["objs"][0]
		var ox := float(o0[1]); var oz := float(o0[3])
		var base := me._top_at(ox + 25, oz + 25)          # the open ground
		me._view("3d"); me._target = Vector3(ox, 0, oz); me._dist = 46.0; me._yaw = 0.5; me._pitch = -0.7; me._place_cam()
		for i in 6: await process_frame
		var popup := func() -> Control:
			for c in me.get_children(): if c is ColorRect and c.get_child_count() > 0: return c
			return null
		var tap := func(id: String, w: Vector3) -> Array:      # -> [asked labels]
			me._arm = id
			var sp: Vector2 = me._cam.unproject_position(w) * me.size / Vector2(me._vp.size)
			me._press(sp, true); me._press(sp, false)
			var pp = popup.call()
			if pp == null: return []
			var labels := []
			for b in (pp.get_child(0) as Control).get_children(): if b is Button and (b as Button).text != "취소": labels.append((b as Button).text.replace("   ", " "))
			return labels
		var pick := func(prefix: String) -> void:
			var pp = popup.call()
			for b in (pp.get_child(0) as Control).get_children():
				if b is Button and (b as Button).text.begins_with(prefix): (b as Button).pressed.emit(); break
			pp.get_parent().remove_child(pp)                     # (gone now, not at the end of the frame)
		if fname == "bridge.glb":
			# Blender (x, y, z) -> game (x + ox, z + base, -y + oz)
			var a: Array = tap.call("sp_red", Vector3(0 + ox, base + 5.0, 0 + oz))
			print("BRIDGE tap asks ", a)
			for i in 4: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/lvl_bridge.png")
			pick.call("아래"); print("  아래 -> y %.2f" % float(me._d["objs"][-1][2]))
			a = tap.call("sp_blue", Vector3(0 + ox, base + 5.0, 3 + oz)); pick.call("위"); print("  위 -> y %.2f" % float(me._d["objs"][-1][2]))
			a = tap.call("sp_ffa", Vector3(12 + ox, base + 1.4, 10 + oz)); print("CAR tap asks ", a, " -> y %.2f" % float(me._d["objs"][-1][2]))
			a = tap.call("site_a", Vector3(-15 + ox, base + 3.3, -8 + oz)); print("LEDGE tap asks ", a)
			pick.call("아래"); print("  아래 -> y %.2f" % float(me._d["objs"][-1][2]))
			# drag the spawn under the bridge along the road: it stays under
			var i_red := -1
			for j in me._d["objs"].size(): if me._d["objs"][j][0] == "sp_red": i_red = j
			me._sel = i_red; me._update_sel()
			var p0: Vector2 = me._cam.unproject_position(Vector3(ox, base + 0.05, oz)) * me.size / Vector2(me._vp.size)
			var p1: Vector2 = me._cam.unproject_position(Vector3(ox, base + 0.05, oz - 4.0)) * me.size / Vector2(me._vp.size)
			me._press(p0, true)
			for k in 10: me._drag(p0.lerp(p1, (k + 1) / 10.0), (p1 - p0) / 10.0)
			me._press(p1, false)
			print("DRAG under the bridge -> y %.2f (road %.2f)" % [float(me._d["objs"][i_red][2]), base])
		else:
			var a: Array = tap.call("sp_red", Vector3(-2 + ox, base + 6.85, 1 + oz))
			print("BUILDING tap asks ", a)
			for i in 4: await process_frame
			root.get_viewport().get_texture().get_image().save_png("/tmp/lvl_popup.png")
			pick.call("1층"); print("  1층 -> y %.2f" % float(me._d["objs"][-1][2]))
			root.get_viewport().get_texture().get_image().save_png("/tmp/lvl_pick.png")
		hub.queue_free()
		for i in 10: await process_frame
	quit()
