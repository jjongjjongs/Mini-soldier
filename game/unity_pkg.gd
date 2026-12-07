class_name UnityPkg
extends RefCounted
## 유니티 패키지 (.unitypackage) 불러오기: the file is a gzip'd tar of <guid>/asset, <guid>/asset.meta, <guid>/pathname.
## unpack() streams it (no whole-file copy in memory) into user://import_tmp/up_<key>/ as the original folder tree
## (Assets/ dropped) + index.json {guids: guid -> path, models: [...]}. The models inside (.fbx / .glb / .gltf)
## are then opened like loose files; apply_mats() puts the Unity materials' (.mat) main texture / colour / normal map /
## cut-out on the loaded model: by the model's .meta material remap, else by material name, else a texture named like it.
## Not carried over: Unity shaders' special effects, prefab assemblies (each model comes in on its own).

const MODEL_EXTS := ["fbx", "glb", "gltf"]
const IMG_EXTS := ["png", "jpg", "jpeg", "tga", "bmp", "webp"]
const IMG_MAX := 2048                  # textures above this are scaled down (phone memory)

## a key for this package file (name + size + time: no need to read 100s of MB to know we unpacked it already)
static func key(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	var n := f.get_length() if f else 0
	return ("%s|%d|%d" % [path.get_file(), n, FileAccess.get_modified_time(path)]).md5_text().left(12)

static func root_of(path: String) -> String:
	return OS.get_user_data_dir() + "/import_tmp/up_" + key(path)

## unpacked already? -> its index ({} when not)
static func index(path: String) -> Dictionary:
	var ip := root_of(path) + "/index.json"
	if not FileAccess.file_exists(ip): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(ip))
	return d if d is Dictionary else {}

## unpack -> index, or {"err": ...}
static func unpack(path: String) -> Dictionary:
	var root := root_of(path)
	var raw := root + "/_raw"
	DirAccess.make_dir_recursive_absolute(raw)
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return {"err": "파일을 읽을 수 없어요 (권한?)"}
	var gz := StreamPeerGZIP.new()
	if gz.start_decompression(false, 1 << 16) != OK: return {"err": "압축을 풀 수 없어요"}
	var tar := _Tar.new(); tar.out = raw
	while f.get_position() < f.get_length():
		var chunk := f.get_buffer(1 << 16)
		var off := 0
		while off < chunk.size():
			var r: Array = gz.put_partial_data(chunk.slice(off))
			if int(r[0]) != OK: return {"err": "유니티 패키지가 아니거나 깨진 파일이에요"}
			off += int(r[1])
			if not _drain(gz, tar): return {"err": "패키지 안의 파일을 풀지 못했어요"}
			if int(r[1]) == 0 and gz.get_available_bytes() == 0: break
	_drain(gz, tar)
	tar.close()
	if tar.count == 0: return {"err": "유니티 패키지가 아니거나 깨진 파일이에요"}
	# <guid>/{asset, asset.meta, pathname} -> the original tree
	var guids := {}; var models := []; var skipped := {}
	var da := DirAccess.open(raw)
	if da == null: return {"err": "패키지가 비어 있어요"}
	for g in da.get_directories():
		var gp := raw + "/" + g
		if not FileAccess.file_exists(gp + "/pathname"): continue
		var rel := _clean(FileAccess.get_file_as_string(gp + "/pathname").split("\n")[0])
		if rel == "": continue
		guids[g] = rel
		var dst := root + "/" + rel
		if FileAccess.file_exists(gp + "/asset"):
			DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
			DirAccess.rename_absolute(gp + "/asset", dst)
			var ext := rel.get_extension().to_lower()
			if ext in MODEL_EXTS: models.append(rel)
			elif ext in ["psd", "tif", "tiff", "exr", "dds"]: skipped[ext] = int(skipped.get(ext, 0)) + 1
		if FileAccess.file_exists(gp + "/asset.meta"):
			DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
			DirAccess.rename_absolute(gp + "/asset.meta", dst + ".meta")
	_rmrf(raw)
	models.sort()
	var idx := {"guids": guids, "models": models, "skipped": skipped, "src": path.get_file()}
	var w := FileAccess.open(root + "/index.json", FileAccess.WRITE); w.store_string(JSON.stringify(idx)); w.close()
	return idx

static func _drain(gz: StreamPeerGZIP, tar: _Tar) -> bool:
	while gz.get_available_bytes() > 0:
		var r: Array = gz.get_partial_data(gz.get_available_bytes())
		if int(r[0]) != OK: return false
		if not tar.feed(r[1]): return false
	return true

## "Assets/Art/Tree.fbx" -> "Art/Tree.fbx" (no way out of the folder)
static func _clean(p: String) -> String:
	p = p.strip_edges().replace("\\", "/")
	if p.begins_with("Assets/"): p = p.substr(7)
	var parts := []
	for s in p.split("/", false):
		if s in ["..", "."]: continue
		parts.append(s.replace(":", "_"))
	return "/".join(parts)

static func _rmrf(d: String) -> void:
	var da := DirAccess.open(d)
	if da == null: return
	for f in da.get_files(): DirAccess.remove_absolute(d + "/" + f)
	for s in da.get_directories(): _rmrf(d + "/" + s)
	DirAccess.remove_absolute(d)

## streaming tar reader: headers (ustar, GNU long names, pax skipped) and file bodies straight to disk
class _Tar:
	var out := ""
	var count := 0
	var _buf := PackedByteArray()
	var _left := 0              # body bytes still to come for the current entry
	var _pad := 0               # then this much padding (to 512)
	var _f: FileAccess = null
	var _long := ""             # GNU 'L': the next entry's name
	var _long_buf := PackedByteArray()
	var _mode := ""             # "" (header), "file", "long", "skip"

	func feed(data: PackedByteArray) -> bool:
		_buf.append_array(data)
		while true:
			if _mode == "pad":
				if _buf.size() < _pad: _pad -= _buf.size(); _buf = PackedByteArray(); return true
				_buf = _buf.slice(_pad); _pad = 0; _mode = ""
				continue
			if _mode == "":
				if _buf.size() < 512: return true
				var h := _buf.slice(0, 512); _buf = _buf.slice(512)
				if _zero(h): continue
				var name := _str(h, 0, 100)
				var pre := _str(h, 345, 155)
				if pre != "" and _str(h, 257, 6).begins_with("ustar"): name = pre + "/" + name
				var size := _oct(h, 124, 12)
				var typ := char(h[156]) if h[156] != 0 else "0"
				if _long != "": name = _long; _long = ""
				_left = size; _pad = (512 - size % 512) % 512
				if typ == "L": _mode = "long"; _long_buf = PackedByteArray()
				elif typ in ["0", "7"] and _ok(name):
					var p := out + "/" + name.trim_prefix("./")
					DirAccess.make_dir_recursive_absolute(p.get_base_dir())
					_f = FileAccess.open(p, FileAccess.WRITE)
					_mode = "file"; count += 1
				else: _mode = "skip"
				if _left == 0: _end()
				continue
			if _left > 0:
				if _buf.is_empty(): return true
				var n := mini(_left, _buf.size())
				var part := _buf.slice(0, n); _buf = _buf.slice(n); _left -= n
				if _mode == "file" and _f: _f.store_buffer(part)
				elif _mode == "long": _long_buf.append_array(part)
				if _left > 0: return true
			_end()
		return true

	func _end() -> void:
		if _f: _f.close(); _f = null
		if _mode == "long": _long = _long_buf.get_string_from_utf8().strip_edges().trim_suffix(char(0))
		_mode = "pad" if _pad > 0 else ""

	func close() -> void:
		if _f: _f.close(); _f = null

	static func _ok(name: String) -> bool:      # <guid>/asset | asset.meta | pathname only
		var p := name.trim_prefix("./").split("/", false)
		return p.size() == 2 and p[1] in ["asset", "asset.meta", "pathname"] and p[0].is_valid_hex_number()

	static func _zero(h: PackedByteArray) -> bool:
		for b in h: if b != 0: return false
		return true

	static func _str(h: PackedByteArray, a: int, n: int) -> String:
		var s := h.slice(a, a + n)
		var z := s.find(0)
		if z >= 0: s = s.slice(0, z)
		return s.get_string_from_utf8()

	static func _oct(h: PackedByteArray, a: int, n: int) -> int:
		if h[a] & 0x80:                            # GNU base-256 big sizes
			var v := 0
			for i in range(a + 1, a + n): v = (v << 8) | h[i]
			return v
		var s := _str(h, a, n).strip_edges()
		var v := 0
		for c in s:
			if c < "0" or c > "7": break
			v = v * 8 + (c.unicode_at(0) - 48)
		return v

# ---------------------------------------------------------------- materials
## put the package's Unity materials on a model loaded from `model_path` (inside an unpacked package at `root`)
## -> how many surfaces got a texture
static func apply_mats(node: Node, root: String, model_path: String) -> int:
	var idx_d = JSON.parse_string(FileAccess.get_file_as_string(root + "/index.json"))
	if not idx_d is Dictionary: return 0
	var guids: Dictionary = idx_d.get("guids", {})
	var mats := {}                                   # lower name -> parsed .mat
	var by_guid := {}
	var texs := []                                   # every image path (fallback by name)
	for g in guids:
		var rel: String = guids[g]
		var ext := rel.get_extension().to_lower()
		if ext == "mat":
			var m := _parse_mat(root + "/" + rel)
			if m.is_empty(): continue
			mats[String(m["name"]).to_lower()] = m; by_guid[g] = m
		elif ext in IMG_EXTS: texs.append(rel)
	var remap := _remap(model_path + ".meta")       # material name in the model -> .mat guid
	var cache := {}
	var done := 0
	for mi in ModelLib.meshes(node):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var cur: Material = (mi as MeshInstance3D).get_surface_override_material(s)
			if cur == null: cur = mesh.surface_get_material(s)
			var nm := String(cur.resource_name) if cur else ""
			var um: Dictionary = {}
			if remap.has(nm) and by_guid.has(remap[nm]): um = by_guid[remap[nm]]
			elif mats.has(nm.to_lower()): um = mats[nm.to_lower()]
			var sm: StandardMaterial3D = (cur as StandardMaterial3D).duplicate() if cur is StandardMaterial3D else StandardMaterial3D.new()
			if cur: sm.resource_name = nm
			var tex_rel := ""
			if not um.is_empty():
				sm.albedo_color = um.get("color", Color.WHITE)
				tex_rel = String(guids.get(um.get("tex", ""), ""))
				var nrm := String(guids.get(um.get("normal", ""), ""))
				if nrm != "" and nrm.get_extension().to_lower() in IMG_EXTS:
					var nt := _tex(root + "/" + nrm, cache)
					if nt: sm.normal_enabled = true; sm.normal_texture = nt
				match String(um.get("alpha", "")):
					"cut": sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; sm.alpha_scissor_threshold = float(um.get("cutoff", 0.5)); sm.cull_mode = BaseMaterial3D.CULL_DISABLED
					"blend": sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			elif sm.albedo_texture == null and nm != "":
				tex_rel = _by_name(nm, texs)
			if tex_rel != "" and tex_rel.get_extension().to_lower() in IMG_EXTS:
				var t := _tex(root + "/" + tex_rel, cache)
				if t: sm.albedo_texture = t; done += 1
			elif sm.albedo_texture != null: done += 1
			if um.is_empty() and tex_rel == "" and cur is StandardMaterial3D: continue    # leave the file's own material alone
			(mi as MeshInstance3D).set_surface_override_material(s, null)
			mesh.surface_set_material(s, sm)
	return done

static func _tex(p: String, cache: Dictionary) -> Texture2D:
	if cache.has(p): return cache[p]
	var img := Image.load_from_file(p)
	var t: Texture2D = null
	if img and not img.is_empty():
		if img.is_compressed(): img.decompress()
		var big := maxi(img.get_width(), img.get_height())
		if big > IMG_MAX:
			var k := float(IMG_MAX) / big
			img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_BILINEAR)
		img.generate_mipmaps()
		t = ImageTexture.create_from_image(img)
	cache[p] = t
	return t

## a texture whose file name holds the material's name (or the other way round), best = the shortest such name
static func _by_name(nm: String, texs: Array) -> String:
	var key := nm.to_lower().replace(" ", "").replace("_", "").replace("mat", "")
	if key.length() < 3: return ""
	var best := ""
	for t in texs:
		var b := String(t).get_file().get_basename().to_lower().replace(" ", "").replace("_", "")
		if b.contains("normal") or b.ends_with("nrm") or b.ends_with("n") and b.length() > key.length() + 1 and b.contains(key + "n"): continue
		if b.contains(key) or (key.contains(b) and b.length() >= 3):
			if best == "" or String(t).length() < best.length(): best = t
	return best

## Unity .mat (YAML text) -> {name, tex, normal, color, alpha, cutoff}
static func _parse_mat(p: String) -> Dictionary:
	var s := FileAccess.get_file_as_string(p)
	if s == "" or not s.contains("Material:"): return {}
	var out := {"name": p.get_file().get_basename()}
	var rn := RegEx.create_from_string("m_Name: ([^\\n]+)")
	var m := rn.search(s)
	if m and m.get_string(1).strip_edges() != "": out["name"] = m.get_string(1).strip_edges()
	for k in ["_BaseMap", "_MainTex", "_BaseColorMap", "_AlbedoMap", "_Albedo", "_Diffuse", "_MainTexture"]:
		var g := _tex_guid(s, k)
		if g != "": out["tex"] = g; break
	for k in ["_BumpMap", "_NormalMap"]:
		var g := _tex_guid(s, k)
		if g != "": out["normal"] = g; break
	for k in ["_BaseColor", "_Color"]:
		var rc := RegEx.create_from_string("- " + k + ": \\{r: ([-0-9.e]+), g: ([-0-9.e]+), b: ([-0-9.e]+), a: ([-0-9.e]+)\\}")
		var c := rc.search(s)
		if c: out["color"] = Color(float(c.get_string(1)), float(c.get_string(2)), float(c.get_string(3)), float(c.get_string(4))); break
	if s.contains("_ALPHATEST_ON") or RegEx.create_from_string("- _AlphaClip: 1\\b").search(s) or RegEx.create_from_string("- _Mode: 1\\b").search(s):
		out["alpha"] = "cut"
	elif s.contains("_ALPHABLEND_ON") or s.contains("_SURFACE_TYPE_TRANSPARENT") or RegEx.create_from_string("- _Mode: [23]\\b").search(s):
		out["alpha"] = "blend"
	var co := RegEx.create_from_string("- _Cutoff: ([0-9.]+)").search(s)
	if co: out["cutoff"] = float(co.get_string(1))
	return out

static func _tex_guid(s: String, k: String) -> String:
	var r := RegEx.create_from_string("- " + k + ":\\s*\\n\\s*m_Texture: \\{fileID: -?\\d+, guid: ([0-9a-f]{32})")
	var m := r.search(s)
	return m.get_string(1) if m else ""

## the model's .meta: externalObjects (material name -> .mat guid)
static func _remap(meta: String) -> Dictionary:
	var out := {}
	if not FileAccess.file_exists(meta): return out
	var s := FileAccess.get_file_as_string(meta)
	var r := RegEx.create_from_string("type: UnityEngine:Material\\s*\\n\\s*assembly: [^\\n]*\\n\\s*name: ([^\\n]+)\\n\\s*second: \\{fileID: -?\\d+, guid: ([0-9a-f]{32})")
	for m in r.search_all(s): out[m.get_string(1).strip_edges()] = m.get_string(2)
	return out
