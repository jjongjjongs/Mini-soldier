extends SceneTree
## the city models the built-in maps use (assets/city, Quaternius CC0) -> 제작 · 맵 catalogue entries in mapkit.json
## ("path" to the model, size / offset / lowest point measured here, how it collides)
const CITY := {
	"car-cop": ["경찰차", "차량", "box"], "car-normalcar1": ["승용차", "차량", "box"], "car-normalcar2": ["승용차 2", "차량", "box"],
	"car-sportscar": ["스포츠카", "차량", "box"], "car-suv": ["SUV", "차량", "box"], "car-taxi": ["택시", "차량", "box"],
	"streetlight-single": ["가로등 (도시)", "소품", "mesh"], "streetlight-double": ["쌍가로등", "소품", "mesh"], "trafficlight": ["신호등 (도시)", "소품", "mesh"],
	"sign-stop": ["정지 표지판", "소품", "mesh"], "prop-bollard": ["볼라드", "소품", "mesh"], "prop-planter-single": ["화분", "소품", "box"],
	"sidewalk-planter": ["인도 화단", "바닥·도로", "mesh"], "prop-acunit": ["실외기", "소품", "box"], "prop-manholecover": ["맨홀 뚜껑", "바닥·도로", "none"],
	"decal-crosswalk": ["횡단보도", "바닥·도로", "none"], "decal-doubleyellow-straight": ["중앙선", "바닥·도로", "none"],
	"street-asphalt-6x6": ["도로 6m", "바닥·도로", "mesh"], "sidewalk-straight-3m": ["인도 3m", "바닥·도로", "mesh"], "sidewalk-nocurb-3m": ["인도 3m (턱 없음)", "바닥·도로", "mesh"],
	"stairs-entrance-concrete": ["건물 입구 계단", "바닥·도로", "mesh"], "floor-4x4": ["바닥판 4m", "도시", "mesh"], "roof-4x4": ["지붕판 4m", "도시", "mesh"],
	"building-small-1": ["소형 건물", "도시", "mesh"], "building-medium-2-001": ["중형 건물", "도시", "mesh"],
	"door-1": ["문 (장식)", "도시", "none"], "doorframe-wooden": ["나무 문틀", "도시", "mesh"],
	"brick-plain-3": ["벽돌 벽면", "도시", "mesh"], "brick-window-trim": ["벽돌 창문 벽면", "도시", "mesh"], "brick-inset-window-curved": ["아치 창 벽면", "도시", "mesh"],
	"brick-cornercolumn-bottom": ["벽돌 모서리 기둥", "도시", "mesh"], "cornice-brick-center": ["벽돌 처마 장식", "도시", "none"], "cornice-trim-center": ["처마 장식", "도시", "none"],
	"metal-firstfloor-wall": ["상가 1층 벽", "도시", "mesh"], "metal-firstfloor-window": ["상가 쇼윈도", "도시", "mesh"], "metal-fullwindow": ["유리 벽면", "도시", "mesh"],
}
const SCALE := {"streetlight-single": 4.2, "streetlight-double": 4.2, "trafficlight": 4.5, "sign-stop": 4.0}   # (as the built-in maps place them)
func _initialize() -> void: _run()
func _run() -> void:
	await process_frame
	var path := "res://assets/mapkit/mapkit.json"
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for k in CITY:
		var n: Node3D = (load("res://assets/city/%s.glb" % k) as PackedScene).instantiate()
		n.scale = Vector3.ONE * float(SCALE.get(k, 1.0))
		root.add_child(n)
		var bb := AABB(); var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			bb = a if first else bb.merge(a); first = false
		n.queue_free()
		var id: String = "city_" + String(k).replace("-", "_")
		meta[id] = {"name": CITY[k][0], "cat": CITY[k][1], "path": "res://assets/city/%s.glb" % k, "colmode": CITY[k][2],
			"size": [snappedf(bb.size.x, 0.01), snappedf(bb.size.y, 0.01), snappedf(bb.size.z, 0.01)],
			"off": [snappedf(bb.get_center().x, 0.01), snappedf(bb.get_center().z, 0.01)], "ymin": snappedf(bb.position.y, 0.001), "main": ""}
		if CITY[k][2] == "none": meta[id]["solid"] = 0
		if SCALE.has(k): meta[id]["pscale"] = SCALE[k]
		print("CITY %s %s size %s" % [id, CITY[k][0], meta[id]["size"]])
	var f := FileAccess.open(path, FileAccess.WRITE); f.store_string(JSON.stringify(meta, " ")); f.close()
	print("WROTE ", meta.size())
	quit()
