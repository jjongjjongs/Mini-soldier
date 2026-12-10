class_name Backup
extends RefCounted
## 설정 › 데이터 내보내기 / 불러오기: everything the player owns (settings + records, coins + purchases, missions,
## 제작 items, imported models, bot map memory) as ONE zip in Download/MiniSoldier, so it can move to another install
## of the game (the app id changed from com.reborn.specialsoldier to com.jjongjjongs.minisoldier: the new app cannot
## read the old app's private files) or to another phone.

const FILE := "minisoldier_backup.zip"
const FILES := ["reborn_save.json", "profile.json", "missions.json", "workshop.json", "board.json"]
const DIRS := ["models", "memory"]
const OLD_ID := "com.reborn.specialsoldier"

static func path() -> String: return ModelLib.folder() + "/" + FILE

## this install is the old app (before the app id changed): it only exists to hand its data over
static func is_old_app() -> bool:
	return OS.get_environment("MS_OLD_APP") == "1" or OLD_ID in OS.get_user_data_dir()

static func exists() -> bool: return FileAccess.file_exists(path())

## {"time": "2026-12-10 03:12", "code": 326} of the backup file in the folder ({} = none / unreadable)
static func info() -> Dictionary:
	if not exists(): return {}
	var z := ZIPReader.new()
	if z.open(path()) != OK: return {}
	var out := {}
	if z.file_exists("backup.json"):
		var j = JSON.parse_string(z.read_file("backup.json").get_string_from_utf8())
		if typeof(j) == TYPE_DICTIONARY: out = j
	z.close()
	return out

static func _walk(dir: String, rel: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files(): out.append(rel + f)
	for s in d.get_directories(): _walk(dir + "/" + s, rel + s + "/", out)

## write the zip; {"ok", "n" files, "bytes", "err"}
static func export_all() -> Dictionary:
	Controls.save_settings(); Profile.save()
	var names: Array = []
	for f in FILES: if FileAccess.file_exists("user://" + f): names.append(f)
	for d in DIRS: _walk("user://" + d, d + "/", names)
	if names.is_empty(): return {"ok": false, "err": "empty"}
	DirAccess.make_dir_recursive_absolute(ModelLib.folder())
	var z := ZIPPacker.new()
	if z.open(path()) != OK: return {"ok": false, "err": "write"}
	var total := 0
	var meta := {"app": "minisoldier", "v": 1, "code": int(ProjectSettings.get_setting("application/config/build_code", 0)),
		"time": Time.get_datetime_string_from_system(false, true).substr(0, 16), "files": names.size()}
	z.start_file("backup.json"); z.write_file(JSON.stringify(meta).to_utf8_buffer()); z.close_file()
	for n in names:
		var b := FileAccess.get_file_as_bytes("user://" + n)
		z.start_file(n); z.write_file(b); z.close_file(); total += b.size()
	z.close()
	if not exists(): return {"ok": false, "err": "write"}
	return {"ok": true, "n": names.size(), "bytes": total}

static func _allowed(n: String) -> bool:
	if ".." in n or n.begins_with("/") or "\\" in n: return false
	if n in FILES: return true
	for d in DIRS: if n.begins_with(d + "/") and not n.ends_with("/"): return true
	return false

## replace this install's data with the zip's; {"ok", "n", "err"}. The caller reloads the menu afterwards.
static func import_all() -> Dictionary:
	if not exists(): return {"ok": false, "err": "nofile"}
	var z := ZIPReader.new()
	if z.open(path()) != OK: return {"ok": false, "err": "read"}
	if not z.file_exists("backup.json"): z.close(); return {"ok": false, "err": "notbackup"}
	var j = JSON.parse_string(z.read_file("backup.json").get_string_from_utf8())
	if typeof(j) != TYPE_DICTIONARY or String(j.get("app", "")) != "minisoldier": z.close(); return {"ok": false, "err": "notbackup"}
	var n := 0
	for name in z.get_files():
		if not _allowed(name): continue
		DirAccess.make_dir_recursive_absolute(("user://" + name).get_base_dir())
		var f := FileAccess.open("user://" + name, FileAccess.WRITE)
		if f == null: continue
		f.store_buffer(z.read_file(name)); f.close(); n += 1
	z.close()
	if n == 0: return {"ok": false, "err": "notbackup"}
	# drop what is cached in memory so everything is read again from the new files
	Profile._loaded = false; Missions._loaded = false; Workshop._loaded = false; Board._loaded = false
	ModelLib.reload()
	Controls._load_best()
	Lang.use(Controls.lang)
	return {"ok": true, "n": n}
