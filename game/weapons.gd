class_name Weapons
## Weapon table (시안 v2 수치 그대로). Player and bots read from here.
##   dmg      : per bullet (shotgun: per pellet) [min, max]
##   rpm      : rounds per minute (semi-auto guns: max tap rate)
##   auto     : hold to keep firing
##   spread   : [min, max] cone in degrees (hip); bloom = added per shot
##   kick     : camera recoil per shot (deg, upward)
##   speed    : move speed multiplier while held
##   scope    : zoom factor (sniper) ; scoped spread = spread_scoped
##   burst    : rounds per trigger pull (fired at rpm), then `burst_gap` s before the next pull

const ORDER_PRIMARY := ["ak", "m4", "burst", "mp5", "smg", "shotgun", "dmr", "sniper", "rpk"]
const ORDER_SECONDARY := ["pistol", "mpistol", "revolver", "hpistol"]
const ORDER_MELEE := ["knife", "machete"]
const ORDER_ZOMBIE := ["dbarrel", "flamer", "xbow", "harpoon", "tesla", "minigun", "cryo", "glauncher", "nailgun", "medic", "axe", "chainsaw"]       # shop items "zw_<id>", wave survival only
const SLOT_NAMES := ["주무기", "보조", "근접"]

const W := {
	"ak": {"name": "SC-7", "cls": "돌격소총", "slot": 0, "dmg": [24, 32], "rpm": 600, "auto": true,
		"mag": 30, "reload": 2.0, "spread": [1.2, 8.0], "bloom": 0.8, "kick": 0.9, "speed": 0.95,
		"desc": "한 발이 묵직한 대신 반동이 큼. 중거리 화력형.", "bars": [8, 6, 5, 7, 5, 6]},
	"m4": {"name": "AR-9R", "cls": "돌격소총", "slot": 0, "dmg": [18, 26], "rpm": 670, "auto": true,
		"mag": 30, "reload": 1.8, "spread": [0.8, 6.0], "bloom": 0.55, "kick": 0.5, "speed": 0.97,
		"desc": "반동이 작고 정확. 무난한 기본 소총.", "bars": [6, 7, 7, 4, 4, 6]},
	"mp5": {"name": "SM-7", "cls": "기관단총", "slot": 0, "dmg": [14, 20], "rpm": 860, "auto": true,
		"mag": 30, "reload": 1.6, "spread": [1.5, 8.0], "bloom": 0.45, "kick": 0.3, "speed": 1.05,
		"desc": "빠른 연사·가벼움. 근거리 난전용, 멀면 약함.", "bars": [4, 9, 5, 2, 1, 6]},
	"shotgun": {"name": "펌프 샷건", "cls": "산탄총", "slot": 0, "dmg": [14, 14], "pellets": 8, "rpm": 75, "auto": false,
		"mag": 6, "reload": 3.0, "spread": [3.0, 5.0], "bloom": 0.6, "kick": 2.5, "speed": 0.95,
		"desc": "한 번에 8발 산탄. 가까우면 한 방, 멀면 흩어짐.", "bars": [10, 1, 2, 8, 5, 2]},
	"sniper": {"name": "SR-7L", "cls": "저격소총", "slot": 0, "dmg": [90, 110], "rpm": 50, "auto": false,
		"mag": 5, "reload": 2.6, "spread": [3.5, 9.0], "bloom": 2.0, "kick": 3.5, "speed": 0.88,
		"scope": 2.5, "spread_scoped": 0.1,
		"desc": "몸통 거의 한 방, 머리 한 방. 조준경 2.5배.", "bars": [10, 1, 10, 10, 8, 1]},
	"rpk": {"name": "LMG-76", "cls": "기관총", "slot": 0, "dmg": [20, 28], "rpm": 750, "auto": true,
		"mag": 100, "reload": 3.5, "spread": [2.0, 9.0], "bloom": 0.5, "kick": 0.6, "speed": 0.85,
		"desc": "탄창 100발로 오래 쏨. 무겁고 재장전 3.5초.", "bars": [6, 8, 3, 6, 10, 10]},
	"pistol": {"name": "권총", "cls": "권총", "slot": 1, "dmg": [20, 28], "rpm": 400, "auto": false,
		"mag": 12, "reload": 1.3, "spread": [1.0, 5.0], "bloom": 1.2, "kick": 0.6, "speed": 1.0,
		"desc": "반자동. 주무기 탄이 떨어졌을 때 빠르게 교체.", "bars": [5, 4, 7, 2, 0, 3]},
	"revolver": {"name": "리볼버", "cls": "권총", "slot": 1, "dmg": [45, 55], "rpm": 120, "auto": false,
		"mag": 6, "reload": 2.2, "spread": [0.8, 6.0], "bloom": 2.0, "kick": 1.8, "speed": 1.0,
		"desc": "6발뿐이지만 한 발이 강함. 머리 맞으면 치명.", "bars": [9, 2, 8, 7, 0, 1]},
	"burst": {"name": "BR-3", "cls": "점사 소총", "slot": 0, "dmg": [22, 28], "rpm": 900, "auto": false, "burst": 3, "burst_gap": 0.30,
		"mag": 30, "reload": 2.0, "spread": [0.7, 5.5], "bloom": 0.35, "kick": 0.45, "speed": 0.97,
		"desc": "한 번 당기면 3발 점사. 정확하고 반동이 작아 중거리에서 강함.", "bars": [7, 6, 8, 4, 4, 6]},
	"smg": {"name": "VX-45", "cls": "기관단총", "slot": 0, "dmg": [13, 18], "rpm": 1000, "auto": true,
		"mag": 25, "reload": 1.5, "spread": [1.8, 8.5], "bloom": 0.4, "kick": 0.28, "speed": 1.07,
		"desc": "아주 빠른 연사, 가장 가벼움. 붙어서 쏘면 순식간, 멀면 흩어짐.", "bars": [3, 10, 4, 2, 0, 5]},
	"dmr": {"name": "DMR-8", "cls": "지정사수 소총", "slot": 0, "dmg": [45, 55], "rpm": 240, "auto": false,
		"mag": 15, "reload": 2.4, "spread": [1.5, 7.0], "bloom": 1.2, "kick": 1.6, "speed": 0.92,
		"scope": 1.8, "spread_scoped": 0.25,
		"desc": "반자동 정밀 사격. 조준경 1.8배, 머리 한 방. 저격총보다 빠르게 연사.", "bars": [8, 3, 9, 7, 6, 3]},
	"mpistol": {"name": "MP-9", "cls": "기관권총", "slot": 1, "dmg": [12, 16], "rpm": 900, "auto": true,
		"mag": 20, "reload": 1.5, "spread": [1.8, 7.0], "bloom": 0.5, "kick": 0.35, "speed": 1.0,
		"desc": "누르고 있으면 연사되는 권총. 근거리 비상용.", "bars": [3, 9, 4, 3, 0, 4]},
	"hpistol": {"name": "HP-50", "cls": "대구경 권총", "slot": 1, "dmg": [55, 65], "rpm": 100, "auto": false,
		"mag": 7, "reload": 2.0, "spread": [1.0, 6.5], "bloom": 2.2, "kick": 2.4, "speed": 0.98,
		"desc": "7발. 몸통 두 방, 머리 한 방. 반동이 커서 연사가 느림.", "bars": [10, 2, 7, 9, 1, 1]},
	"knife": {"name": "대검", "cls": "근접", "slot": 2, "melee": true, "dmg": [50, 50], "back": 100,
		"interval": 0.6, "range": 1.8, "speed": 1.10, "mag": 0,
		"desc": "탄약 없음. 앞에서 찌르면 50, 뒤에서 찌르면 한 방.", "bars": [5, 6, 0, 0, 0, 0]},
	"machete": {"name": "마체테", "cls": "근접", "slot": 2, "melee": true, "dmg": [55, 55], "back": 55, "snd": "machete",
		"interval": 0.55, "range": 2.1, "arc": 45.0, "hits": 2, "hit_at": 0.16, "knock": 2.0, "speed": 1.06, "mag": 0,
		"desc": "한 손으로 빠르게 베어 앞의 2명까지. 두 번 베면 쓰러짐. 사거리 2.1m.", "bars": [7, 6, 0, 0, 0, 0]},
	# zombie-mode weapons (shop)
	"dbarrel": {"name": "더블 배럴", "cls": "산탄총", "slot": 0, "zombie": true, "dmg": [14, 14], "pellets": 10, "rpm": 260, "auto": false,
		"mag": 2, "reload": 2.2, "spread": [3.5, 5.5], "bloom": 1.0, "kick": 4.5, "speed": 0.95, "knock": 1.1, "big_flash": true,
		"desc": "2발. 근거리 산탄이 좀비를 뒤로 날려버림.", "bars": [10, 4, 2, 9, 5, 1]},
	"flamer": {"name": "화염방사기", "cls": "특수", "slot": 0, "zombie": true, "flame": true, "dmg": [5, 5], "rpm": 750, "auto": true,
		"mag": 100, "reload": 3.0, "spread": [0.0, 0.0], "bloom": 0.0, "kick": 0.0, "speed": 0.9, "range": 8.0, "cone": 14.0, "burn": [3.0, 12.0],
		"desc": "8m 불길이 여러 마리를 관통. 불붙은 좀비는 3초간 타며 느려짐.", "bars": [6, 10, 3, 0, 7, 8]},
	"nailgun": {"name": "네일건", "cls": "특수", "slot": 1, "zombie": true, "nail": true, "pierce": 2, "dmg": [16, 20], "rpm": 540, "auto": true,
		"mag": 40, "reload": 2.0, "spread": [1.2, 3.5], "bloom": 0.35, "kick": 0.5, "speed": 1.0,
		"desc": "빠른 연사. 못이 좀비 2마리까지 관통하고 몸에 박힘.", "bars": [4, 9, 6, 2, 1, 7]},
	# 메디 펄스: no bullets - "dmg" is the heal, "mag" the charges (one back every "recharge" s, no reload), "area" the
	# radius; it shoves zombies back ("push" m) without hurting them (MediPulse)
	"medic": {"name": "메디 펄스", "cls": "회복", "slot": 1, "zombie": true, "medic": true, "dmg": [35, 35], "rpm": 75, "auto": false,
		"mag": 3, "reload": 0.0, "recharge": 15.0, "area": 6.0, "push": 2.0, "spread": [0.0, 0.0], "bloom": 0.0, "kick": 0.0, "speed": 1.0,
		"desc": "누르면 초록 파동: 반경 6m 안의 나와 팀원 체력 +35, 가까운 좀비는 뒤로 밀려남. 충전 3칸 (15초마다 1칸).", "bars": [0, 2, 10, 0, 1, 3]},
	"xbow": {"name": "폭발 석궁", "cls": "특수", "slot": 0, "zombie": true, "bolt": true, "dmg": [140, 140], "rpm": 60, "auto": false,
		"mag": 3, "reload": 1.4, "spread": [0.4, 1.0], "bloom": 0.0, "kick": 1.5, "speed": 0.95, "radius": 3.0,
		"desc": "3발. 박힌 뒤 0.5초 후 폭발. 반경 3m 안 모두 140 피해 + 날려버림.", "bars": [10, 1, 9, 3, 5, 0]},
	"tesla": {"name": "테슬라 건", "cls": "특수", "slot": 0, "zombie": true, "tesla": true, "dmg": [55, 55], "rpm": 150, "auto": true,
		"mag": 20, "reload": 2.5, "spread": [0.0, 0.0], "bloom": 0.0, "kick": 1.0, "speed": 0.92, "range": 16.0, "chain": 5, "jump": 4.5, "falloff": 0.85, "stun": 0.7,
		"desc": "번개가 최대 5마리에게 연쇄. 맞은 좀비는 잠깐 감전돼 멈춤.", "bars": [8, 4, 8, 2, 6, 6]},
	"chainsaw": {"name": "전기톱", "cls": "근접", "slot": 2, "melee": true, "saw": true, "zombie": true, "dmg": [12, 12], "back": 12,
		"interval": 0.08, "range": 1.9, "arc": 40.0, "hits": 4, "speed": 0.9, "mag": 0,
		"desc": "누르고 있는 동안 앞의 좀비 4마리까지 계속 갈아버리고 붙잡아 둠. 탄약 없음.", "bars": [7, 10, 0, 0, 6, 0]},
	"minigun": {"name": "미니건", "cls": "특수", "slot": 0, "zombie": true, "spin": 0.6, "dmg": [14, 18], "rpm": 1500, "auto": true,
		"mag": 200, "reload": 4.0, "spread": [2.0, 6.0], "bloom": 0.15, "kick": 0.25, "speed": 0.7,
		"desc": "누르면 총열이 0.6초 돈 뒤 초고속 연사. 200발. 무거워서 들고 있으면 30% 느려짐.", "bars": [5, 10, 4, 3, 10, 10]},
	"cryo": {"name": "냉동총", "cls": "특수", "slot": 0, "zombie": true, "cryo": true, "dmg": [4, 4], "rpm": 750, "auto": true,
		"mag": 100, "reload": 3.0, "spread": [0.0, 0.0], "bloom": 0.0, "kick": 0.0, "speed": 0.92, "range": 8.0, "cone": 13.0, "freeze": [1.5, 2.0],
		"desc": "냉기로 좀비를 점점 느리게, 1.5초 맞으면 2초간 얼어붙음. 언 좀비는 모든 공격에 2배 피해.", "bars": [3, 10, 3, 0, 6, 8]},
	"glauncher": {"name": "유탄발사기", "cls": "특수", "slot": 0, "zombie": true, "lob": true, "dmg": [120, 120], "rpm": 90, "auto": false,
		"mag": 4, "reload": 3.0, "spread": [0.3, 1.0], "bloom": 0.0, "kick": 2.5, "speed": 0.92, "radius": 3.5, "vel": 22.0,
		"desc": "포물선으로 날아가 닿으면 폭발. 4발, 반경 3.5m 안 모두 120 피해.", "bars": [10, 2, 6, 6, 6, 1]},
	"harpoon": {"name": "작살총", "cls": "특수", "slot": 0, "zombie": true, "harpoon": true, "dmg": [110, 110], "rpm": 150, "auto": true,
		"mag": 6, "reload": 2.2, "spread": [0.4, 1.2], "bloom": 0.25, "kick": 1.4, "speed": 0.95, "pierce": 2, "pin": 1.5, "range": 30.0,
		"desc": "6연발 작살 탄창. 누르고 있으면 0.4초마다 발사, 작살이 좀비 2마리를 꿰뚫고 1.5초간 묶음.", "bars": [8, 5, 9, 5, 5, 0]},
	# a heavy two-handed swing, hits land at `hit_at` s into the swing
	"axe": {"name": "소방 도끼", "cls": "근접", "slot": 2, "melee": true, "zombie": true, "dmg": [90, 90], "back": 90,
		"interval": 0.8, "range": 2.6, "arc": 50.0, "hits": 2, "hit_at": 0.25, "knock": 4.5, "speed": 1.0, "mag": 0,
		"desc": "넓게 휘둘러 앞의 2마리까지. 사거리 2.6m.", "bars": [9, 3, 0, 0, 0, 0]},
}
const BAR_KEYS := ["데미지", "연사", "정확도", "반동", "무게", "탄창"]
const SWAP_TIME := 0.5

static func get_w(id: String) -> Dictionary:
	if GunKit.is_custom(id): return GunKit.stats(id)          # 제작 gun: its base weapon's numbers
	var w: Dictionary = W.get(id, W["m4"])
	if not w.get("zombie", false): return w
	var lv := Profile.wlevel(id)
	return w if lv <= 0 else leveled(id, lv)

# ---- 좀비 무기 강화 (상점, 코인, 영구): every level +10% damage; levels 2..5 also change the numbers below
const UPG_MAX := 5
const UPG_COST := [0.3, 0.45, 0.65, 0.9, 1.2]        # x the weapon's price, for levels 1..5
const UPG := {
	"harpoon":   {2: {"reload": 1.8}, 3: {"pierce": 3}, 4: {"mag": 8}, 5: {"pierce": 4, "pin": 2.5}},
	"axe":       {2: {"interval": 0.72}, 3: {"hits": 3}, 4: {"interval": 0.65}, 5: {"range": 3.0}},
	"medic":     {1: {"dmg": [40, 40]}, 2: {"area": 7.0, "recharge": 13.0}, 3: {"dmg": [50, 50], "guard": 0.2},
		4: {"mag": 4, "area": 8.0, "recharge": 11.0}, 5: {"dmg": [60, 60], "area": 9.0, "recharge": 10.0, "revive": 1}},
	"nailgun":   {2: {"reload": 1.7}, 3: {"pierce": 3}, 4: {"mag": 50}, 5: {"mag": 60}},
	"dbarrel":   {2: {"reload": 1.9}, 3: {"pellets": 12}, 4: {"reload": 1.6}, 5: {"knock": 1.65}},
	"chainsaw":  {2: {"speed": 0.95}, 3: {"hits": 5}, 4: {"speed": 1.0}, 5: {"slow": 2.0}},
	"xbow":      {2: {"reload": 1.2}, 3: {"radius": 3.5}, 4: {"mag": 4}, 5: {"mag": 5}},
	"flamer":    {2: {"mag": 130}, 3: {"range": 10.0}, 4: {"burn": [4.0, 12.0]}, 5: {"burn": [4.0, 20.0]}},
	"cryo":      {2: {"mag": 130}, 3: {"freeze": [1.1, 2.0]}, 4: {"range": 10.0}, 5: {"frozen_mult": 3.0}},
	"glauncher": {2: {"reload": 2.6}, 3: {"radius": 4.0}, 4: {"reload": 2.2}, 5: {"mag": 6}},
	"minigun":   {2: {"speed": 0.8}, 3: {"spin": 0.4}, 4: {"reload": 3.2}, 5: {"mag": 300}},
	"tesla":     {2: {"reload": 2.1}, 3: {"chain": 6}, 4: {"stun": 0.9}, 5: {"chain": 7, "stun": 1.0}},
}
static var _lv_cache := {}
static func leveled(id: String, lv: int) -> Dictionary:
	var key := "%s:%d" % [id, lv]
	if _lv_cache.has(key): return _lv_cache[key]
	var b: Dictionary = W[id]
	var d: Dictionary = b.duplicate(true)
	var k := 1.0 + 0.1 * lv
	d["dmg"] = [_rk(b["dmg"][0], k), _rk(b["dmg"][1], k)]
	if b.has("back"): d["back"] = _rk(b["back"], k)
	var u: Dictionary = UPG.get(id, {})
	for L in range(1, lv + 1):                        # (only the 메디 펄스 has a level-1 entry)
		for key2 in u.get(L, {}): d[key2] = u[L][key2]
	d["lv"] = lv
	_lv_cache[key] = d
	return d

## a base number x the level factor: whole numbers stay whole (18 -> 20), small per-tick ones keep a decimal
static func _rk(v, k: float):
	return int(round(float(v) * k)) if float(v) >= 10.0 else snappedf(float(v) * k, 0.1)

## what the next level changes, as lines "피해량 90 → 99" (for the shop)
const UPG_LABEL := {"interval": ["휘두르기", "%.2f초"], "hits": ["한 번에", "%d마리"], "range": ["사거리", "%.1fm"], "reload": ["재장전", "%.1f초"],
	"pierce": ["관통", "%d마리"], "mag": ["탄창", "%d"], "pellets": ["펠릿", "%d개"], "knock": ["넉백", "%.2f"], "speed": ["이동 속도", "%d%%"],
	"slow": ["갈린 좀비 감속", "%.0f초"], "radius": ["폭발 반경", "%.1fm"], "freeze": ["얼리는 시간", "%.1f초"], "frozen_mult": ["언 좀비 피해", "x%.0f"],
	"spin": ["총열 회전", "%.1f초"], "pin": ["묶어두기", "%.1f초"], "chain": ["연쇄", "%d마리"], "stun": ["감전", "%.1f초"], "burn": ["화상", "%s"],
	"area": ["회복 범위", "%.0fm"], "recharge": ["1칸 충전", "%.0f초"], "guard": ["회복 후 3초 받는 피해", "%s"], "revive": ["쓰러진 팀원 일으키기", "%s"]}
static func _fmt(key: String, v) -> String:
	if key == "burn": return Lang.t("%.0f초 · 초당 %.0f") % [float(v[0]), float(v[1])]
	if key == "speed": return Lang.t(UPG_LABEL[key][1]) % int(round(float(v) * 100.0))
	if key == "slow" and float(v) <= 0.0: return Lang.t("없음")
	if key == "guard": return "-%d%%" % int(round(float(v) * 100.0)) if float(v) > 0.0 else Lang.t("없음")
	if key == "revive": return Lang.t("웨이브당 1번" if int(v) > 0 else "없음")
	return Lang.t(UPG_LABEL[key][1]) % v
static func _dmg_txt(w: Dictionary) -> String:
	var a := float(w["dmg"][0]); var b := float(w["dmg"][1])
	var f := func(x: float) -> String: return ("%.0f" % x) if absf(x - round(x)) < 0.05 else ("%.1f" % x)
	return f.call(a) if absf(a - b) < 0.01 else "%s~%s" % [f.call(a), f.call(b)]
static func upg_lines(id: String, lv: int) -> Array:
	if lv >= UPG_MAX: return []
	var cur: Dictionary = W[id] if lv <= 0 else leveled(id, lv)
	var nxt := leveled(id, lv + 1)
	var out := ["%s  %s → %s" % [Lang.t("회복량" if id == "medic" else "피해량"), _dmg_txt(cur), _dmg_txt(nxt)]]
	if id == "medic" and _dmg_txt(cur) == _dmg_txt(nxt): out.clear()
	for key in UPG.get(id, {}).get(lv + 1, {}):
		if key == "dmg": continue
		if key == "mag" and id == "medic":
			out.append(Lang.t("충전 칸  %d → %d") % [int(cur["mag"]), int(nxt["mag"])]); continue
		if key in ["guard", "revive"] and not cur.has(key):
			out.append(Lang.t("%s  없음 → %s") % [Lang.t(UPG_LABEL[key][0]), _fmt(key, nxt[key])]); continue
		var a = cur.get(key, 0.0 if key == "slow" else (1.0 if key == "frozen_mult" else null))
		if key == "frozen_mult" and a == null: a = 2.0
		out.append("%s  %s → %s" % [Lang.t(UPG_LABEL[key][0]), _fmt(key, a) if a != null else "-", _fmt(key, nxt[key])])
	return out

## the concept weapon behind an id (a 제작 gun -> its base) for sounds / bolt-action / pump
static func base(id: String) -> String:
	return String(GunKit.stats(id)["base"]) if GunKit.is_custom(id) else id

static func interval(id: String) -> float:
	var w := get_w(id)
	if w.get("melee", false):
		return float(w["interval"])
	return 60.0 / float(w["rpm"])

static func is_melee(id: String) -> bool:
	return bool(get_w(id).get("melee", false))

static func ids_for_slot(slot: int, zombie := false) -> Array:
	var out: Array = [ORDER_PRIMARY, ORDER_SECONDARY, ORDER_MELEE][slot].duplicate()
	if slot == 0:                     # guns made in 제작 · 조립
		for it in Workshop.items("gun"): out.append(it["id"])
	if zombie:                        # wave survival: the zombie weapons bought in the shop
		for id in ORDER_ZOMBIE:
			if int(W[id]["slot"]) == slot and Profile.owns("zw_" + id): out.append(id)
	return out

static func is_zombie(id: String) -> bool:
	return bool(get_w(id).get("zombie", false))

# knife hit: 'back' damage when the attacker stands behind the victim
static func knife_damage(attacker: Node3D, victim: Node3D) -> int:
	var w := get_w("knife")
	var vf := -victim.global_transform.basis.z
	var to_att := attacker.global_position - victim.global_position
	to_att.y = 0.0
	if to_att.length() > 0.01 and vf.dot(to_att.normalized()) < -0.35:
		return int(w["back"])
	return int(w["dmg"][0])
