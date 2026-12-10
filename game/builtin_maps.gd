class_name BuiltinMaps
## Built-in maps made of 제작 · 맵 pieces (the catalogue + 커스텀 블록): built by MapCustom like a map from the editor,
## listed on the sortie screen with the hand-made maps. Every piece they use is in the editor catalogue.

const LIST := {
	"arena": {"name": "철망 투기장", "en": "CHAIN ARENA · 칼전", "tag": "칼전 · 근접무기만 · 가운데 링 · 철망 고리 · 컨테이너 굴",
		"size": 40, "w": 40, "h": 34, "shape": "rect", "floor": "conc", "theme": "city", "rule": "melee"},
}
static var _cache := {}

static func has(id: String) -> bool: return LIST.has(id)

## the map data (as a 제작 · 맵 map: size / theme / rule / objs)
static func def(id: String) -> Dictionary:
	if not LIST.has(id): return {}
	if not _cache.has(id):
		var d: Dictionary = (LIST[id] as Dictionary).duplicate(true)
		d.erase("name"); d.erase("en"); d.erase("tag")
		d["objs"] = arena() if id == "arena" else []
		_cache[id] = d
	return _cache[id]

## sortie cards (team / deathmatch lists)
static func cards() -> Array:
	var out := []
	for id in LIST:
		var m: Dictionary = LIST[id]; var d := def(id)
		out.append({"id": id, "name": m["name"], "en": m["en"], "size": Lang.t("%d×%dm · 4–10명") % [int(m["w"]), int(m["h"])], "tag": m["tag"],
			"ready": true, "ground": Color("3a3b3d"), "rects": MapCustom.card_rects(d)})
	return out

# ---------------------------------------------------------------- 철망 투기장 (칼전)
static func _ramp(x: float, z: float, yaw: float) -> Array:
	var p := [-2, 0, 1.5, 2, 0, 1.5, 2, 0, -1.5, -2, 0, -1.5, -2, 0, 1.5, 2, 0, 1.5, 2, 1, -1.5, -2, 1, -1.5]
	return ["blk_wedge", x, 0.0, z, yaw, 1.0, "", 1, 0.0, 0.0, 0.0, 0.0, 0.0, false, 1.0, 1.0, 1.0, p, ["conc", "metal", "conc", "conc", "brick", "brick"]]

static func arena() -> Array:
	var o := []
	# 가운데 링: 1 m 단상 8x8 + 사방 경사로, 링 위 모서리에 낮은 상자 (숨기 / 돌아 나가기)
	for dx in [-2.0, 2.0]:
		for dz in [-2.0, 2.0]: o.append(["deck_10", dx, 0.0, dz, 0.0, 1.0, "", 1])
	o.append(_ramp(0, 5.5, 0)); o.append(_ramp(0, -5.5, 180)); o.append(_ramp(5.5, 0, 90)); o.append(_ramp(-5.5, 0, 270))
	o.append(["crate", -3.2, 1.0, -3.2, 20.0, 1.0, "", 1]); o.append(["crate", 3.2, 1.0, 3.2, -15.0, 1.0, "", 1])
	# 철망 고리: 링 둘레 8 m 바깥, 네 귀퉁이만 (통로 4곳이 열림)
	for c in [[-8.5, -8.5], [8.5, -8.5], [-8.5, 8.5], [8.5, 8.5]]:
		o.append(["chain_fence", c[0] + (2.0 if c[0] < 0 else -2.0), 0.0, c[1], 0.0, 1.0, "", 2])
		o.append(["chain_fence", c[0], 0.0, c[1] + (2.0 if c[1] < 0 else -2.0), 90.0, 1.0, "", 2])
	# 바깥 바퀴: 남북에 앞뒤 뚫린 컨테이너 (지나가는 굴), 네 귀퉁이 컨테이너 ㄱ자 (돌아 숨는 곳)
	o.append(["container_through", 0.0, 0.0, -13.0, 0.0, 1.0, "", 1]); o.append(["container_through", 0.0, 0.0, 13.0, 0.0, 1.0, "", 1])
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			o.append(["container", sx * 13.5, 0.0, sz * 11.0, 0.0, 1.0, "", 1])
			o.append(["crate", sx * 10.5, 0.0, sz * 13.6, 0.0, 1.0, "", 1])
			o.append(["pallets", sx * 15.5, 0.0, sz * 6.5, 90.0, 1.0, "", 1])
			o.append(["floodlight", sx * 18.5, 0.0, sz * 14.0, 45.0 * sx * sz, 1.0, "", 0])
	# 스폰 앞 가림막 (들어오자마자 맞지 않게): 방호벽 두 개씩
	for sx in [-1.0, 1.0]:
		o.append(["wall_jersey", sx * 12.5, 0.0, -2.2, 90.0, 1.0, "", 1]); o.append(["wall_jersey", sx * 12.5, 0.0, 2.2, 90.0, 1.0, "", 1])
		o.append(["drums", sx * 9.8, 0.0, 0.0, 90.0, 1.0, "", 1])
	o.append(["barrel_fire", -16.5, 0.0, -11.5, 0.0, 1.0, "", 0]); o.append(["barrel_fire", 16.5, 0.0, 11.5, 0.0, 1.0, "", 0])
	# 스폰: 레드 서쪽, 블루 동쪽, 개인전은 고루
	for z in [-4.0, 0.0, 4.0]:
		o.append(["sp_red", -17.0, 0.0, z, 0.0, 1.0, "", 0]); o.append(["sp_blue", 17.0, 0.0, z, 0.0, 1.0, "", 0])
	for p in [[-17, -6], [17, 6], [-6, -16], [6, 16], [0, 0], [-10, 6], [10, -6], [6, -16]]:
		o.append(["sp_ffa", float(p[0]), 0.0, float(p[1]), 0.0, 1.0, "", 0])
	return o
