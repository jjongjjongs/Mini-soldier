class_name ModelLib
extends RefCounted
## 제작 · 모델 불러오기: the player's own 3D models (.glb / .gltf / .fbx / .zip of those / Unity .unitypackage) from the phone's
## Download/MiniSoldier folder. A model is loaded at run time (GLTFDocument), optionally made lighter, turned / sized,
## and kept as one .glb in user://models/<mid>.glb (+ .json settings, .png card). mid = "um_" + md5 of the source file,
## so the same file gives the same id on every phone. The map editor places it like a catalogue object; a LAN host
## sends the files to the room before a match (Net); a share code carries only its size -> grey box until the file is there.
## No size / count limits (the player's call) - only warnings.

const DIR := "user://models/"
## (tests: a second phone on the same PC keeps its own folder)
static func dir() -> String:
	var e := OS.get_environment("MS_MODEL_DIR")
	return e if e != "" else DIR
const SUB := "MiniSoldier"
const EXTS := ["glb", "gltf", "fbx", "zip", "unitypackage", "usdz"]
const HEAVY_TRIS := 150000          # warn above this (phone frame rate)

static var _meta := {}              # mid -> settings / size (loaded from DIR)
static var _scenes := {}            # mid -> loaded model (template, duplicated per placement)
static var map_meta := {}           # mid -> meta carried by the current map (for a model this phone does not have)

## where the player puts files (Download/MiniSoldier); MS_IMPORT_DIR overrides (tests / PC)
static func folder() -> String:
	var env := OS.get_environment("MS_IMPORT_DIR")
	if env != "": return env
	var dl := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	return (dl if dl != "" else OS.get_user_data_dir()) + "/" + SUB

## Android: all-files access is needed to read Download/ (opens the system page once)
static func ask_permission() -> void:
	if OS.get_name() == "Android": OS.request_permissions()

static func can_read() -> bool:
	if OS.get_name() != "Android": return true
	var g := OS.get_granted_permissions()
	return "android.permission.MANAGE_EXTERNAL_STORAGE" in g or "android.permission.READ_EXTERNAL_STORAGE" in g

## the files in the folder: [{path, name, ext, bytes, status "ok"/"usdz"/"bad", note}]
static func scan() -> Array:
	var dir := folder()
	DirAccess.make_dir_recursive_absolute(dir)
	var out := []
	var da := DirAccess.open(dir)
	if da == null: return out
	for f in da.get_files():
		var ext := f.get_extension().to_lower()
		if not ext in EXTS: continue
		var p := dir + "/" + f
		var fa := FileAccess.open(p, FileAccess.READ)
		var e := {"path": p, "name": f, "ext": ext, "bytes": fa.get_length() if fa else 0, "status": "ok", "note": ""}
		if ext == "usdz": e["status"] = "usdz"; e["note"] = "게임 안에서는 못 열어요 · 대화로 변환 요청"
		elif ext == "zip":
			var inner := _zip_models(p)
			if inner.is_empty(): e["status"] = "bad"; e["note"] = "모델 파일(.glb/.gltf/.fbx)이 없어요"
			else: e["note"] = "ZIP → " + String(inner[0]).get_extension().to_lower()
		elif ext == "unitypackage":                   # not opened yet: one row; opened: a row per model inside
			var idx := UnityPkg.index(p)
			if idx.is_empty(): e["status"] = "pkg"; e["note"] = "유니티 패키지 · 열면 안의 모델이 나와요"
			elif (idx.get("models", []) as Array).is_empty(): e["status"] = "bad"; e["note"] = "유니티 패키지 · 안에 모델(.fbx/.glb)이 없어요"
			else:
				var root := UnityPkg.root_of(p)
				var sk: Dictionary = idx.get("skipped", {})
				var warn := (Lang.t(" · 못 쓰는 텍스처 %d개 (%s)") % [sk.values().reduce(func(a, b): return a + b, 0), ", ".join(sk.keys()).to_upper()]) if not sk.is_empty() else ""
				for rel in idx["models"]:
					var mp := root + "/" + String(rel)
					var mf := FileAccess.open(mp, FileAccess.READ)
					out.append({"path": mp, "name": "%s › %s" % [f.get_basename(), String(rel).get_file()], "ext": String(rel).get_extension().to_lower(),
						"bytes": mf.get_length() if mf else 0, "status": "ok", "pkg": root, "src": p,
						"note": Lang.t("유니티 패키지") + ((" · " + String(rel).get_base_dir()) if String(rel).get_base_dir() != "" else "") + warn})
				continue
		out.append(e)
	out.sort_custom(func(a, b) -> bool: return String(a["name"]) < String(b["name"]))
	return out

static func _zip_models(path: String) -> Array:
	var z := ZIPReader.new()
	if z.open(path) != OK: return []
	var out := []
	for f in z.get_files():
		var ext := f.get_extension().to_lower()
		if ext in ["glb", "gltf", "fbx"] and not f.begins_with("__MACOSX"): out.append(f)
	z.close()
	return out

## load a source file -> {ok, node, err, tris, tex, mid}; `pkg` = the unpacked Unity package it came from (its materials)
static func load_source(path: String, pkg := "") -> Dictionary:
	var src := path
	var ext := path.get_extension().to_lower()
	if ext == "usdz": return {"ok": false, "err": "USDZ는 게임 안에서 못 열어요"}
	if not FileAccess.file_exists(path) or FileAccess.open(path, FileAccess.READ) == null: return {"ok": false, "err": "파일을 읽을 수 없어요 (권한?)"}
	var mid := "um_" + _md5_file(path).left(12)
	if ext == "zip":                                  # unpack next to each other (textures stay with the .gltf)
		var inner := _zip_models(path)
		if inner.is_empty(): return {"ok": false, "err": "zip 안에 모델(.glb/.gltf/.fbx)이 없어요"}
		var tmp := OS.get_user_data_dir() + "/import_tmp/" + mid
		DirAccess.make_dir_recursive_absolute(tmp)
		var z := ZIPReader.new(); z.open(path)
		for f in z.get_files():
			if f.ends_with("/"): continue
			var outp := tmp + "/" + f
			DirAccess.make_dir_recursive_absolute(outp.get_base_dir())
			var fw := FileAccess.open(outp, FileAccess.WRITE)
			if fw: fw.store_buffer(z.read_file(f)); fw.close()
		z.close()
		src = tmp + "/" + String(inner[0])
	var fbx := src.get_extension().to_lower() == "fbx"
	var doc: GLTFDocument = FBXDocument.new() if fbx else GLTFDocument.new()
	var st: GLTFState = FBXState.new() if fbx else GLTFState.new()
	if doc.append_from_file(src, st, 0, src.get_base_dir()) != OK: return {"ok": false, "err": "모델을 읽지 못했어요 (깨진 파일?)"}
	var node := doc.generate_scene(st)
	if node == null: return {"ok": false, "err": "모델이 비어 있어요"}
	var n3 := _as3d(node)
	_bake_importer(n3)                                # (FBX gives ImporterMeshInstance3D nodes at run time)
	var ntex := st.get_textures().size()
	if pkg != "": ntex = maxi(ntex, UnityPkg.apply_mats(n3, pkg, src))      # the package's Unity materials
	if meshes(n3).is_empty(): n3.free(); return {"ok": false, "err": "모델 안에 메시가 없어요"}
	var dups := drop_dups(n3)
	var clips := mark_clips(n3)
	return {"ok": true, "node": n3, "tris": tris(n3), "tex": ntex, "mid": mid, "dups": dups, "clips": clips}

## the same object twice in one file (same mesh size / place within 5 cm - e.g. a game's render mesh + its collider
## copy): keep one -> how many dropped
static func drop_dups(root: Node3D) -> int:
	var seen := {}; var drop := []
	for mi in meshes(root):
		var b: AABB = _rel(mi as Node3D, root) * (mi as MeshInstance3D).mesh.get_aabb()
		var k := "%d|%d|%s|%s" % [tris(mi), (mi as MeshInstance3D).mesh.get_surface_count(), (b.position / 0.05).round(), (b.size / 0.05).round()]
		if seen.has(k): drop.append(mi)
		else: seen[k] = true
	for mi in drop: (mi as Node).get_parent().remove_child(mi); (mi as Node).free()
	return drop.size()

## invisible walls: collision-only shapes a game kept in the scene - in a model that is mostly textured, a mesh with
## no texture and no chosen colour (plain white / grey: Unity's "Default-Diffuse", a collision hull), or a name like
## collider / clip / blocker / UCX_. A plain grey model (mostly untextured) stays as it is.
## Marked by a "__msclip" name suffix (kept in the saved .glb); the import setting "clip" decides: wall / off / show.
const CLIP_SUFFIX := "__msclip"
static func mark_clips(root: Node3D) -> int:
	var all := meshes(root)
	var textured := 0; var cands := []
	var rx := RegEx.create_from_string("(?i)(collid|collision|^clip|_clip|blocker|invisible|^ucx_|-col$|_col$|trigger)")
	for mi in all:
		var m: Mesh = (mi as MeshInstance3D).mesh
		var tex := false; var plain := true
		for s in m.get_surface_count():
			var mt := m.surface_get_material(s)
			if mt is BaseMaterial3D and (mt as BaseMaterial3D).albedo_texture: tex = true
			if mt is BaseMaterial3D:                   # no picture and no chosen colour: white / light grey
				var c := (mt as BaseMaterial3D).albedo_color
				if c.s > 0.12 or c.v < 0.6: plain = false
		if tex: textured += 1
		elif plain or rx.search(String((mi as Node).name)): cands.append(mi)
	if cands.is_empty() or textured < (all.size() - cands.size()) * 3 / 4: return 0
	for mi in cands: (mi as Node).name = String((mi as Node).name) + CLIP_SUFFIX
	return cands.size()

## a door leaf / door frame part by its name (door01, Door_L, gate_door ...; not "outdoor" / "indoor")
static func is_door(n: Node) -> bool:
	return RegEx.create_from_string("(?i)(^|[^a-z])door").search(String(n.name)) != null
static func doors(root: Node) -> int:
	var k := 0
	for mi in meshes(root): if is_door(mi): k += 1
	return k

## the import setting for the marked walls: "wall" (hidden, still blocks) / "off" (gone) / "show"
static func apply_clips(root: Node, mode: String) -> void:
	for mi in meshes(root):
		if not String((mi as Node).name).contains(CLIP_SUFFIX): continue
		if mode == "off": (mi as Node).get_parent().remove_child(mi); (mi as Node).free()
		else: (mi as Node3D).visible = mode == "show"

static func is_clip(n: Node) -> bool: return String(n.name).contains(CLIP_SUFFIX)

## ImporterMeshInstance3D -> MeshInstance3D (same name, place, skin)
static func _bake_importer(n: Node) -> void:
	for c in n.get_children(): _bake_importer(c)
	if n is ImporterMeshInstance3D:
		var im := n as ImporterMeshInstance3D
		var mi := MeshInstance3D.new()
		mi.name = im.name; mi.transform = im.transform; mi.visible = im.visible
		if im.mesh: mi.mesh = im.mesh.get_mesh()
		mi.skin = im.skin; mi.skeleton = im.skeleton_path
		var par := im.get_parent()
		if par:
			var at := im.get_index()
			par.remove_child(im); par.add_child(mi); par.move_child(mi, at)
			for ch in im.get_children(): im.remove_child(ch); mi.add_child(ch)
			mi.owner = im.owner
			im.free()

static func _md5_file(path: String) -> String:
	var ctx := HashingContext.new(); ctx.start(HashingContext.HASH_MD5)
	var f := FileAccess.open(path, FileAccess.READ)
	while f and not f.eof_reached(): ctx.update(f.get_buffer(1 << 20))
	return ctx.finish().hex_encode()

static func _as3d(n: Node) -> Node3D:
	if n is Node3D: return n
	var r := Node3D.new(); r.add_child(n); return r

static func meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D and (n as MeshInstance3D).mesh: out.append(n)
	for c in n.get_children(): out += meshes(c)
	return out

static func tris(n: Node) -> int:
	var t := 0
	for mi in meshes(n):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var idx = a[Mesh.ARRAY_INDEX]
			t += (idx.size() if idx != null and idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t

## 가볍게 줄이기: every mesh down to about `keep` of its triangles (meshoptimizer, through ImporterMesh LODs)
static func lighten(n: Node, keep := 0.35) -> void:
	for mi in meshes(n):
		var src: Mesh = (mi as MeshInstance3D).mesh
		var im := ImporterMesh.new()
		for s in src.get_surface_count():
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s), [], {}, src.surface_get_material(s))
		im.generate_lods(25.0, 60.0, [])
		var out := ArrayMesh.new()
		for s in im.get_surface_count():
			var arr := im.get_surface_arrays(s)
			var full: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var best := full
			for l in im.get_surface_lod_count(s):
				var li := im.get_surface_lod_indices(s, l)
				if li.size() >= 3 and li.size() <= max(3, int(full.size() * keep)): best = li; break
				if li.size() >= 3: best = li
			if best.size() >= 3: arr = _compact(arr, best)
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(s, im.get_surface_material(s))
		(mi as MeshInstance3D).mesh = out

## keep only the vertices the (fewer) triangles use - the saved file shrinks too
static func _compact(arr: Array, idx: PackedInt32Array) -> Array:
	var remap := {}; var order := PackedInt32Array()
	var ni := PackedInt32Array(); ni.resize(idx.size())
	for i in idx.size():
		var v := idx[i]
		if not remap.has(v): remap[v] = order.size(); order.append(v)
		ni[i] = remap[v]
	var out := arr.duplicate()
	for k in arr.size():
		var a = arr[k]
		if a == null or k == Mesh.ARRAY_INDEX: continue
		if k in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS] or k >= Mesh.ARRAY_CUSTOM0 and k <= Mesh.ARRAY_CUSTOM3: out[k] = null; continue
		var stride := 4 if k == Mesh.ARRAY_TANGENT else 1
		var n := order.size()
		match typeof(a):
			TYPE_PACKED_VECTOR3_ARRAY:
				var o := PackedVector3Array(); o.resize(n)
				for i in n: o[i] = a[order[i]]
				out[k] = o
			TYPE_PACKED_VECTOR2_ARRAY:
				var o := PackedVector2Array(); o.resize(n)
				for i in n: o[i] = a[order[i]]
				out[k] = o
			TYPE_PACKED_COLOR_ARRAY:
				var o := PackedColorArray(); o.resize(n)
				for i in n: o[i] = a[order[i]]
				out[k] = o
			TYPE_PACKED_FLOAT32_ARRAY:
				var o := PackedFloat32Array(); o.resize(n * stride)
				for i in n:
					for j in stride: o[i * stride + j] = a[order[i] * stride + j]
				out[k] = o
			_: out[k] = null
	out[Mesh.ARRAY_INDEX] = ni
	return out

## the box of a node's meshes in its own space
static func aabb(n: Node3D) -> AABB:
	var box := AABB(); var first := true
	var inv := n.global_transform.affine_inverse() if n.is_inside_tree() else Transform3D()
	for mi in meshes(n):
		var t := _rel(mi as Node3D, n)
		var b: AABB = t * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b); first = false
	return box

static func _rel(a: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D(); var n: Node = a
	while n != null and n != root:
		if n is Node3D: t = (n as Node3D).transform * t
		n = n.get_parent()
	return t

## settings -> the transform that stands the model up, sizes it to `height` m (0 = as is) and sits it on the
## ground centred: rx = 세우기 (x°), ry = 앞 돌리기 (y°)
static func fit(raw: AABB, s: Dictionary) -> Transform3D:
	var b := Basis.from_euler(Vector3(deg_to_rad(float(s.get("rx", 0))), deg_to_rad(float(s.get("ry", 0))), 0))
	var rb: AABB = Transform3D(b, Vector3.ZERO) * raw
	var h := float(s.get("height", 0.0))
	var k := h / maxf(rb.size.y, 0.001) if h > 0.0 else float(s.get("unit", 1.0))      # set height, else the file's unit
	var bs := b.scaled(Vector3.ONE * k)
	var sb: AABB = Transform3D(bs, Vector3.ZERO) * raw
	var off := Vector3(-sb.get_center().x, -sb.position.y if bool(s.get("floor", true)) else 0.0, -sb.get_center().z)
	return Transform3D(bs, off)

## keep it: a .glb of the (lightened) model + settings + card picture -> the Workshop item id
static func add(res: Dictionary, name: String, s: Dictionary, card: Image) -> String:
	DirAccess.make_dir_recursive_absolute(dir())
	var mid: String = res["mid"]
	var node: Node3D = res["node"]
	if String(s.get("clip", "wall")) == "off": apply_clips(node, "off")          # 투명 벽 없애기: not saved at all
	for mi in meshes(node): if is_clip(mi): (mi as Node3D).visible = true       # (saved visible; hidden again when placed)
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_scene(node, st)
	doc.write_to_filesystem(st, dir() + mid + ".glb")
	var raw := aabb(node)
	var m := _meta_of(raw, s, int(res.get("tris", 0)))
	m["name"] = name
	var f := FileAccess.open(dir() + mid + ".json", FileAccess.WRITE); f.store_string(JSON.stringify(m)); f.close()
	if card: card.save_png(dir() + mid + ".png")
	_meta[mid] = m; _scenes.erase(mid)
	for it in Workshop.items("model"):                 # the same file again: update that item
		if String(it["data"].get("mid", "")) == mid: return Workshop.save_item("model", name, {"mid": mid}, String(it["id"]))
	return Workshop.save_item("model", name, {"mid": mid})

static func _meta_of(raw: AABB, s: Dictionary, t: int) -> Dictionary:
	var fx := fit(raw, s)
	var b: AABB = fx * raw
	return {"name": "", "cat": "내 모델", "size": [snappedf(b.size.x, 0.01), snappedf(b.size.y, 0.01), snappedf(b.size.z, 0.01)],
		"off": [snappedf(b.get_center().x, 0.01), snappedf(b.get_center().z, 0.01)], "ymin": snappedf(b.position.y, 0.001), "main": "",
		"tris": t, "col": String(s.get("col", "box")), "set": s, "raw": [raw.position.x, raw.position.y, raw.position.z, raw.size.x, raw.size.y, raw.size.z],
		"solid": 0 if String(s.get("col", "box")) == "deco" else 1}

static func remove(mid: String) -> void:
	for e in [".glb", ".json", ".png"]: DirAccess.remove_absolute(dir() + mid + e)
	_meta.erase(mid); _scenes.erase(mid)

static func is_model(id: String) -> bool: return id.begins_with("um_")
static func has(mid: String) -> bool: return FileAccess.file_exists(dir() + mid + ".glb") and FileAccess.file_exists(dir() + mid + ".json")

## my models' catalogue entries (+ the current map's models this phone lacks: grey boxes)
static func metas() -> Dictionary:
	if _meta.is_empty():
		var da := DirAccess.open(dir())
		if da:
			for f in da.get_files():
				if f.ends_with(".json"):
					var d = JSON.parse_string(FileAccess.get_file_as_string(dir() + f))
					if d is Dictionary: _meta[f.get_basename()] = d
	var out := _meta.duplicate()
	for k in map_meta:                               # the map's own copy wins: it keeps the size / turn it was made with
		if map_meta[k] is Dictionary and (map_meta[k] as Dictionary).has("set"): out[k] = map_meta[k]
		elif not out.has(k): out[k] = map_meta[k]
	return out

static func reload() -> void: _meta.clear(); _scenes.clear()

static func card(mid: String) -> Texture2D:
	if not FileAccess.file_exists(dir() + mid + ".png"): return null
	var img := Image.load_from_file(dir() + mid + ".png")
	return ImageTexture.create_from_image(img) if img else null

## a placed copy: the model under a node carrying its fit transform (or a grey box of its size when missing)
static func instance(mid: String) -> Node3D:
	var m: Dictionary = metas().get(mid, {})
	var root := Node3D.new(); root.name = "Model"
	if not has(mid):
		var s: Array = m.get("size", [1, 1, 1]); var off: Array = m.get("off", [0, 0])
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(float(s[0]), float(s[1]), float(s[2])); mi.mesh = bm
		mi.position = Vector3(float(off[0]), float(m.get("ymin", 0.0)) + float(s[1]) * 0.5, float(off[1])); mi.name = "Col_missing"
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.55, 0.56, 0.58); mi.material_override = mat
		root.add_child(mi)
		return root
	if not _scenes.has(mid):
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(dir() + mid + ".glb", st) != OK: return root
		_scenes[mid] = _as3d(doc.generate_scene(st))
	var model: Node3D = (_scenes[mid] as Node3D).duplicate()
	apply_clips(model, String((m.get("set", {}) as Dictionary).get("clip", "wall")))
	var r: Array = m.get("raw", [0, 0, 0, 1, 1, 1])
	model.transform = fit(AABB(Vector3(r[0], r[1], r[2]), Vector3(r[3], r[4], r[5])), m.get("set", {}))
	root.add_child(model)
	return root

## LAN: the files of a model as bytes ({glb, json, png}) / store what arrived
static func pack(mid: String) -> Dictionary:
	var m = JSON.parse_string(FileAccess.get_file_as_string(dir() + mid + ".json"))
	if m is Dictionary and FileAccess.file_exists(dir() + mid + ".png"): m["card64"] = Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(dir() + mid + ".png"))
	return {"glb": FileAccess.get_file_as_bytes(dir() + mid + ".glb"), "json": JSON.stringify(m)}

static func store_received(mid: String, json: String) -> void:
	DirAccess.rename_absolute(dir() + mid + ".part", dir() + mid + ".glb")
	var dm = JSON.parse_string(json)
	if dm is Dictionary and dm.has("card64"):
		var pf := FileAccess.open(dir() + mid + ".png", FileAccess.WRITE); pf.store_buffer(Marshalls.base64_to_raw(String(dm["card64"]))); pf.close()
		dm.erase("card64"); json = JSON.stringify(dm)
	var j := FileAccess.open(dir() + mid + ".json", FileAccess.WRITE); j.store_string(json); j.close()
	reload()
	var d = JSON.parse_string(json)
	var nm := String(d.get("name", Lang.t("받은 모델"))) if d is Dictionary else Lang.t("받은 모델")
	for it in Workshop.items("model"):
		if String(it["data"].get("mid", "")) == mid: return
	Workshop.save_item("model", nm, {"mid": mid, "got": true})

## the models a map uses (ids) and their catalogue entries (carried in the map's data)
static func used_by(d: Dictionary) -> Array:
	var out := []
	for o in d.get("objs", []):
		if is_model(String(o[0])) and not String(o[0]) in out: out.append(String(o[0]))
	return out
