class_name Weapons
## Weapon table (시안 v2 수치 그대로). Player and bots read from here.
##   dmg      : per bullet (shotgun: per pellet) [min, max]
##   rpm      : rounds per minute (semi-auto guns: max tap rate)
##   auto     : hold to keep firing
##   spread   : [min, max] cone in degrees (hip); bloom = added per shot
##   kick     : camera recoil per shot (deg, upward)
##   speed    : move speed multiplier while held
##   scope    : zoom factor (sniper) ; scoped spread = spread_scoped

const ORDER_PRIMARY := ["ak", "m4", "mp5", "shotgun", "sniper", "rpk"]
const ORDER_SECONDARY := ["pistol", "revolver"]
const ORDER_MELEE := ["knife"]
const ORDER_ZOMBIE := ["dbarrel", "flamer", "xbow", "tesla", "nailgun", "axe"]       # shop items "zw_<id>", wave survival only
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
	"shotgun": {"name": "펌프 샷건", "cls": "산탄총", "slot": 0, "dmg": [12, 12], "pellets": 8, "rpm": 75, "auto": false,
		"mag": 6, "reload": 3.0, "spread": [4.5, 7.0], "bloom": 0.6, "kick": 2.5, "speed": 0.95,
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
	"knife": {"name": "대검", "cls": "근접", "slot": 2, "melee": true, "dmg": [50, 50], "back": 100,
		"interval": 0.6, "range": 1.8, "speed": 1.10, "mag": 0,
		"desc": "탄약 없음. 앞에서 찌르면 50, 뒤에서 찌르면 한 방.", "bars": [5, 6, 0, 0, 0, 0]},
	# zombie-mode weapons (shop)
	"dbarrel": {"name": "더블 배럴", "cls": "산탄총", "slot": 0, "zombie": true, "dmg": [14, 14], "pellets": 10, "rpm": 260, "auto": false,
		"mag": 2, "reload": 2.2, "spread": [5.0, 7.5], "bloom": 1.0, "kick": 4.5, "speed": 0.95, "knock": 1.1, "big_flash": true,
		"desc": "2발. 근거리 산탄이 좀비를 뒤로 날려버림.", "bars": [10, 4, 2, 9, 5, 1]},
	"flamer": {"name": "화염방사기", "cls": "특수", "slot": 0, "zombie": true, "flame": true, "dmg": [5, 5], "rpm": 750, "auto": true,
		"mag": 100, "reload": 3.0, "spread": [0.0, 0.0], "bloom": 0.0, "kick": 0.0, "speed": 0.9, "range": 8.0, "cone": 14.0, "burn": [3.0, 12.0],
		"desc": "8m 불길이 여러 마리를 관통. 불붙은 좀비는 3초간 타며 느려짐.", "bars": [6, 10, 3, 0, 7, 8]},
	"nailgun": {"name": "네일건", "cls": "특수", "slot": 1, "zombie": true, "nail": true, "pierce": 2, "dmg": [16, 20], "rpm": 540, "auto": true,
		"mag": 40, "reload": 2.0, "spread": [1.2, 3.5], "bloom": 0.35, "kick": 0.5, "speed": 1.0,
		"desc": "빠른 연사. 못이 좀비 2마리까지 관통하고 몸에 박힘.", "bars": [4, 9, 6, 2, 1, 7]},
	"xbow": {"name": "폭발 석궁", "cls": "특수", "slot": 0, "zombie": true, "bolt": true, "dmg": [140, 140], "rpm": 60, "auto": false,
		"mag": 3, "reload": 1.4, "spread": [0.4, 1.0], "bloom": 0.0, "kick": 1.5, "speed": 0.95, "radius": 3.0,
		"desc": "3발. 박힌 뒤 0.5초 후 폭발. 반경 3m 안 모두 140 피해 + 날려버림.", "bars": [10, 1, 9, 3, 5, 0]},
	"tesla": {"name": "테슬라 건", "cls": "특수", "slot": 0, "zombie": true, "tesla": true, "dmg": [55, 55], "rpm": 150, "auto": true,
		"mag": 20, "reload": 2.5, "spread": [0.0, 0.0], "bloom": 0.0, "kick": 1.0, "speed": 0.92, "range": 16.0, "chain": 5, "jump": 4.5, "falloff": 0.85, "stun": 0.7,
		"desc": "번개가 최대 5마리에게 연쇄. 맞은 좀비는 잠깐 감전돼 멈춤.", "bars": [8, 4, 8, 2, 6, 6]},
	"chainsaw": {"name": "전기톱", "cls": "근접", "slot": 2, "melee": true, "saw": true, "zombie": true, "dmg": [12, 12], "back": 12,
		"interval": 0.08, "range": 1.9, "arc": 40.0, "hits": 4, "speed": 0.9, "mag": 0,
		"desc": "누르고 있는 동안 앞의 좀비 여러 마리를 계속 갈아버림.", "bars": [7, 10, 0, 0, 6, 0]},
	"minigun": {"name": "미니건", "cls": "특수", "slot": 0, "zombie": true, "spin": 0.6, "dmg": [14, 18], "rpm": 1500, "auto": true,
		"mag": 200, "reload": 4.0, "spread": [2.0, 6.0], "bloom": 0.15, "kick": 0.25, "speed": 0.7,
		"desc": "총열이 0.6초 돈 뒤 초고속 연사. 200발, 쏘는 동안 느려짐.", "bars": [5, 10, 4, 3, 10, 10]},
	"cryo": {"name": "냉동총", "cls": "특수", "slot": 0, "zombie": true, "cryo": true, "dmg": [4, 4], "rpm": 750, "auto": true,
		"mag": 100, "reload": 3.0, "spread": [0.0, 0.0], "bloom": 0.0, "kick": 0.0, "speed": 0.92, "range": 8.0, "cone": 13.0, "freeze": [1.5, 2.0],
		"desc": "냉기로 좀비를 점점 느리게, 끝까지 맞으면 얼어붙음. 언 좀비는 2배 피해.", "bars": [3, 10, 3, 0, 6, 8]},
	"glauncher": {"name": "유탄발사기", "cls": "특수", "slot": 0, "zombie": true, "lob": true, "dmg": [120, 120], "rpm": 90, "auto": false,
		"mag": 4, "reload": 3.0, "spread": [0.3, 1.0], "bloom": 0.0, "kick": 2.5, "speed": 0.92, "radius": 3.5, "vel": 22.0,
		"desc": "포물선으로 날아가 닿으면 폭발. 4발, 반경 3.5m 안 모두 120 피해.", "bars": [10, 2, 6, 6, 6, 1]},
	# a heavy two-handed swing, hits land at `hit_at` s into the swing
	"axe": {"name": "소방 도끼", "cls": "근접", "slot": 2, "melee": true, "zombie": true, "dmg": [90, 90], "back": 90,
		"interval": 0.8, "range": 2.6, "arc": 50.0, "hits": 2, "hit_at": 0.25, "knock": 4.5, "speed": 1.0, "mag": 0,
		"desc": "넓게 휘둘러 앞의 2마리까지. 사거리 2.6m.", "bars": [9, 3, 0, 0, 0, 0]},
}
const BAR_KEYS := ["데미지", "연사", "정확도", "반동", "무게", "탄창"]
const SWAP_TIME := 0.5

static func get_w(id: String) -> Dictionary:
	if GunKit.is_custom(id): return GunKit.stats(id)          # 제작 gun: its base weapon's numbers
	return W.get(id, W["m4"])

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
