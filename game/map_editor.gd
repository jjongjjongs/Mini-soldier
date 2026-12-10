class_name MapEditor
extends Control
## 제작 · 맵 (시안 7): build a map in 3D on the phone.
##  view   : one finger / pen drag = turn the view, two fingers = move + zoom (mouse: wheel zoom, right drag move)
##  objects: tap a catalogue card -> it lands in the middle of the view; tap an object = select it, drag it = move it
##           (snaps to the 1 m grid), 회전 tool: drag sideways = turn it (15° steps); the right panel sets x / y / z,
##           turn, size, colour and whether it is solid (collides) or decoration only
##  checks : 점검 bakes the navmesh like the game does and walks a path between every spawn / site (bots use the same)
##  play   : 바로 플레이 = a deathmatch / team match on this map with bots, 걸어보기 = alone, then back here

const ACCENT := WorkshopScreen.ACCENT
const FG := WorkshopScreen.FG
const MUTED := WorkshopScreen.MUTED
const DIM := WorkshopScreen.DIM
const LINE := WorkshopScreen.LINE
const CARD := WorkshopScreen.CARD
const OK := WorkshopScreen.OK
const BAD := WorkshopScreen.BAD
const COLS := ["", "#5f6b3c", "#e0dccf", "#2f3440", "#b8402e", "#d9a82a", "#3c6fd8", "#8a7a5a", "#55585c", "#a8c8e8"]

static var test_id := ""          # play-testing this map: the menu reopens the editor afterwards
static var test_bots := -1        # deathmatch: bots in a play test (-1 = the sortie setting)

var ws_id := ""
var markers_only := false          # 맵으로 쓰기: the map stays as it is - only spawns / bomb sites are placed
var _arm := ""                     # a marker picked on the left: the next tap on the map puts it there
var _cap := INF                    # 층 고르기: markers go on the surfaces at or below this height (roofs above are skipped)
var _floors: Array = []            # the floor levels found in the map ([height, count]), lowest first
var _d := {}
var _sel := -1
var _tool := "move"
var _snap := true                 # 회전 도구: turn in 15° steps (off: whole degrees)
var _paint := "add"               # 직접 그리기: add / erase / off
var _brush := 3                   # brush width in cells (2 m each)
var _cells := PackedByteArray()   # the cells while painting
var _paint_t := 0.0
var _grid := true                  # (= _step > 0)
var _step := 1.0                   # 격자: one step when moving (m); 0 = off. Height moves half of it
const STEPS := [1.0, 0.5, 0.1, 0.05, 0.01, 0.0]
var _grid_pop: PanelContainer
var _cat := "전체"
var _undo: Array = []
var _redo: Array = []
# view
var _vp: SubViewport
var _cam: Camera3D
var _world: Node3D
var _objs_root: NavigationRegion3D
var _nodes: Array = []
var _selbox: MeshInstance3D
var _sel_lbl: Label3D
var _ground: Node3D
var _edge: Node3D
var _target := Vector3.ZERO
var _yaw := 0.6
var _pitch := -0.75
var _dist := 30.0
var _touch := {}
var _press_pos := Vector2.ZERO
var _press_obj := -1
var _moved := false
var _drag_start_obj := Vector3.ZERO
var _drag_start_yaw := 0.0
var _drag_hit0 := Vector3.ZERO
var _pinch0 := 0.0
# panels
var _name: LineEdit
var _cards: TouchStrip             # 아래 서랍: the pieces of the chosen category (thumb-drag, tap to pick)
var _cat_box: TouchStrip           # 아래 서랍: the categories (thumb-drag, tap to choose)
var _drawer: Panel
var _drawer_tab: Button
var _drawer_open := true
var _search: LineEdit
var _right_panel: Control
var _rt_btn: Button
var _right_open := true
var _card_ids: Array = []          # what each card in _cards is ("" = 불러오기)
var _cat_ids: Array = []
var _right: VBoxContainer
var _tool_btns := {}
var _check_lbl: Label
var _view_box: HBoxContainer
var _hint: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var it := Workshop.get_item(ws_id)
	_d = {"size": 60, "w": 60, "h": 60, "shape": "rect", "floor": "conc", "theme": "city", "objs": []}
	if not it.is_empty(): _d.merge((it["data"] as Dictionary).duplicate(true), true)
	ModelLib.map_meta = _d.get("models", {})
	tree_exiting.connect(func() -> void: ModelLib.map_meta = {})
	_build_world()
	_build_ui(String(it.get("name", Workshop.next_name("map"))))
	_rebuild()
	_view("3d")

# ---------------------------------------------------------------- 3D world
func _build_world() -> void:
	var svc := SubViewportContainer.new(); svc.stretch = true
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); svc.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(svc)
	svc.gui_input.connect(_input_view)
	_gz = Control.new(); _gz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _gz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_gz); _gz.draw.connect(_gz_draw)
	_vp = SubViewport.new(); _vp.own_world_3d = true; _vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(_vp)
	_world = Node3D.new(); _vp.add_child(_world)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, -35, 0); sun.shadow_enabled = true; _sun = sun
	sun.directional_shadow_max_distance = 80.0; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; _world.add_child(sun)
	var we := WorldEnvironment.new(); var e := Environment.new()
	var sky := ProceduralSkyMaterial.new(); sky.sky_top_color = Color(0.42, 0.52, 0.64); sky.sky_horizon_color = Color(0.72, 0.78, 0.84)
	var s := Sky.new(); s.sky_material = sky; s.radiance_size = Sky.RADIANCE_SIZE_32
	e.background_mode = Environment.BG_SKY; e.sky = s
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.78, 0.8, 0.84)
	we.environment = e; _world.add_child(we); _envr = e
	_cam = Camera3D.new(); _cam.fov = 50.0; _cam.far = 400.0; _world.add_child(_cam)
	_objs_root = NavigationRegion3D.new(); _world.add_child(_objs_root)
	_selbox = MeshInstance3D.new()
	var bm := BoxMesh.new(); _selbox.mesh = bm
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color(1.0, 0.48, 0.1, 0.22); sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.no_depth_test = true; _selbox.material_override = sm
	_world.add_child(_selbox); _selbox.visible = false
	_sel_lbl = Label3D.new(); _sel_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; _sel_lbl.no_depth_test = true; _sel_lbl.fixed_size = true
	_sel_lbl.pixel_size = 0.0015; _sel_lbl.font_size = 30; _sel_lbl.outline_size = 8; _sel_lbl.modulate = ACCENT; _world.add_child(_sel_lbl)

var _sun: DirectionalLight3D
var _envr: Environment
## '밤': the editor shows it dark, with the lamps / fires / signs lit (as in the match)
func _apply_time() -> void:
	var night := String(_d.get("theme", "city")) == "night"
	MapKit.reset(night)
	_sun.light_energy = 0.3 if night else 1.0; _sun.light_color = Color(0.62, 0.72, 1.0) if night else Color(1, 1, 1)
	_envr.ambient_light_color = Color(0.3, 0.34, 0.48) if night else Color(0.78, 0.8, 0.84)
	var sky := _envr.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = Color(0.04, 0.05, 0.1) if night else Color(0.42, 0.52, 0.64)
	sky.sky_horizon_color = Color(0.1, 0.12, 0.2) if night else Color(0.72, 0.78, 0.84)

func _make_ground() -> void:
	if is_instance_valid(_ground): _ground.get_parent().remove_child(_ground); _ground.queue_free()   # out of the tree now (점검 may bake this frame)
	if is_instance_valid(_edge): _edge.queue_free()
	_ground = MapGround.build(_d, true, _grid)       # size / shape / floor from the map settings
	_objs_root.add_child(_ground)

## everything from _d (after undo / size change); single edits use _refresh_obj
func _rebuild() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			if n.get_parent(): n.get_parent().remove_child(n)
			n.queue_free()
	_nodes = []
	_apply_time()
	_make_ground()
	for o in _d["objs"]:
		_nodes.append(_mk(o))
	_floors = []
	if _cap != INF:
		for n in _nodes:
			for g in (n as Node).find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).transparency = 0.55
	if _sel >= _nodes.size(): _sel = -1
	_grp = _grp.filter(func(i): return i < _nodes.size())
	_hid_ui()
	_update_sel()

func _refresh_obj(i: int, remake := false) -> void:
	var o: Array = _d["objs"][i]
	if remake:
		_objs_root.remove_child(_nodes[i]); _nodes[i].queue_free()
		_nodes[i] = _mk(o)
	else:
		var n: Node3D = _nodes[i]
		n.position = Vector3(float(o[1]), float(o[2]), float(o[3])); n.rotation_degrees = Vector3(float(o[10]) if o.size() > 10 else 0.0, float(o[4]), float(o[11]) if o.size() > 11 else 0.0); n.scale = Vector3.ONE * float(o[5])
	_update_sel()

func _obb(i: int) -> Array:              # [centre, basis (rotation), half size]
	return _obb_of(_d["objs"][i])

func _obb_of(o: Array) -> Array:
	var inf := MapKit.box(o)
	var s: Array = inf.get("size", [1, 1, 1]); var off: Array = inf.get("off", [0, 0])
	if String(o[0]) == "ladder": s = [0.7, MapKit.ladder_len(o) + 0.9, 0.6]
	var k := float(o[5])
	var b := MapKit.basis_of(o)
	var S := MapKit.stretch_of(o) if MapKit.can_stretch(String(o[0])) else Vector3.ONE
	var h := Vector3(float(s[0]), maxf(float(s[1]), 0.3), float(s[2])) * 0.5 * k * S
	var c := Vector3(float(o[1]), float(o[2]), float(o[3])) + b * (Vector3(float(off[0]) * k * S.x, float(inf.get("ymin", 0.0)) * k * S.y + h.y, float(off[1]) * k * S.z))
	return [c, b, h]

var _wires: Node3D
func _update_wires() -> void:
	if is_instance_valid(_wires): _wires.queue_free()
	_wires = MapKit.wires(_d["objs"], _nodes); _world.add_child(_wires)

func _update_sel() -> void:
	if _multi:                                        # (keep the set and the selection in step)
		if _sel < 0: _grp = []
		elif not (_sel in _grp): _grp = [_sel]
	_update_wires()
	_selbox.visible = _sel >= 0 and not _bk_on
	_sel_lbl.visible = _sel >= 0 and not _bk_on
	if _sel >= 0:
		var ob := _obb(_sel)
		_selbox.global_transform = Transform3D((ob[1] as Basis) * Basis.from_scale(ob[2] * 2.0 + Vector3.ONE * 0.1), ob[0])   # (scaled along the piece's own axes)
		var o: Array = _d["objs"][_sel]
		_sel_lbl.text = "%s · %d°%s" % [Lang.t(String(MapKit.info(String(o[0])).get("name", "?"))), int(float(o[4])), Lang.t("  · 고정됨") if _locked(_sel) else ""]
		if _group(): _sel_lbl.text = Lang.t("%d개 선택") % _grp.size()
		_sel_lbl.global_position = (ob[0] as Vector3) + Vector3(0, (ob[2] as Vector3).y + 0.8, 0)
	if is_inside_tree() and _right: _panel_right()
	if _sel != _st_sel: _st_mode = false; _st_sel = _sel
	if _bk_on and (_sel != _bk_i or _sel >= _d["objs"].size() or not Block.is_block(String(_d["objs"][_sel][0]))): _bk_exit()
	if _group(): _st_mode = false
	_grp_draw()
	if _gz_mode == "" and _press_obj < 0: _ovl_scan()
	if _menu: _menu_cols.visible = false; _menu_place()

# ---------------------------------------------------------------- camera
func _place_cam() -> void:
	_pitch = clampf(_pitch, -1.55, -0.12)
	var D := MapGround.dims(_d)
	_dist = clampf(_dist, 4.0, float(maxi(D.x, D.y)) * 1.6)
	_target.x = clampf(_target.x, -D.x * 0.5, D.x * 0.5); _target.z = clampf(_target.z, -D.y * 0.5, D.y * 0.5)
	var dir := Vector3(cos(_pitch) * sin(_yaw), -sin(_pitch), cos(_pitch) * cos(_yaw))
	_cam.global_position = _target + dir * _dist
	_cam.look_at(_target, Vector3.UP if _pitch > -1.5 else Vector3(-sin(_yaw), 0, -cos(_yaw)))

func _view(v: String) -> void:
	match v:
		"top": _yaw = 0.0; _pitch = -1.55; _dist = float(maxi(MapGround.dims(_d).x, MapGround.dims(_d).y)) * 1.05; _target = Vector3.ZERO
		"3d": _pitch = -0.75; _dist = float(maxi(MapGround.dims(_d).x, MapGround.dims(_d).y)) * 0.55
	_place_cam()
	if _view_box:
		for b in _view_box.get_children(): _style_on(b, (b as Button).get_meta("v") == v)

func _ray(p: Vector2) -> Array:
	var sp := p * Vector2(_vp.size) / size
	return [_cam.project_ray_origin(sp), _cam.project_ray_normal(sp)]

func _ground_hit(p: Vector2, y := 0.0) -> Variant:
	var r := _ray(p)
	var o: Vector3 = r[0]; var d: Vector3 = r[1]
	if absf(d.y) < 0.0001: return null
	var t := (y - o.y) / d.y
	return o + d * t if t > 0 else null

## what the finger points at: the first surface along the camera ray (roof, 2nd floor, hill), else the ground plane
func _surface_hit(p: Vector2) -> Variant:
	var r := _ray(p)
	var q := PhysicsRayQueryParameters3D.create(r[0], (r[0] as Vector3) + (r[1] as Vector3) * 900.0); q.exclude = _edge_rids()
	var sp := _world.get_world_3d().direct_space_state
	var h := sp.intersect_ray(q)
	for i in 12:                                          # 층 고르기: look through roofs / floors above the chosen level
		if not h or (h["position"] as Vector3).y <= _cap + 0.3: break
		q.from = (h["position"] as Vector3) + (r[1] as Vector3) * 0.03
		h = sp.intersect_ray(q)
	if not h: return _ground_hit(p, 0.0)
	if (h["normal"] as Vector3).y >= 0.5: return h["position"]
	# a wall's side: the floor just in front of it (a marker stands on something, never on a vertical face)
	var front: Vector3 = (h["position"] as Vector3) - (r[1] as Vector3) * 0.4
	var q2 := PhysicsRayQueryParameters3D.create(front + Vector3(0, 0.05, 0), front - Vector3(0, 200, 0)); q2.exclude = _edge_rids()
	var h2 := sp.intersect_ray(q2)
	return h2["position"] if h2 else _ground_hit(p, 0.0)

## the top surface at (x, z) (a ray down from high up)
func _top_at(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, minf(400.0, _cap + 0.3), z), Vector3(x, -10, z)); q.exclude = _edge_rids()
	var h := _world.get_world_3d().direct_space_state.intersect_ray(q)
	return snappedf((h["position"] as Vector3).y, 0.01) if h else 0.0

## the floor levels of the map: on a 2 m grid, every upward surface under each point (a ray down, then on below it);
## heights that cover a fair share of the points are floors (1층, 2층, ... 맨 위)
func _find_floors() -> Array:
	var sp := _world.get_world_3d().direct_space_state
	var D := MapGround.dims(_d)
	var bins := {}; var n := 0
	var x := -D.x * 0.5 + 1.0
	while x < D.x * 0.5:
		var z := -D.y * 0.5 + 1.0
		while z < D.y * 0.5:
			var top := 400.0
			for k in 8:
				var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, -10, z)); q.exclude = _edge_rids()
				var h := sp.intersect_ray(q)
				if not h: break
				var y: float = (h["position"] as Vector3).y
				if (h["normal"] as Vector3).y > 0.7:
					var b := snappedf(y, 0.25); bins[b] = int(bins.get(b, 0)) + 1
				top = y - 0.05
			n += 1
			z += 2.0
		x += 2.0
	var hs := bins.keys(); hs.sort()
	var out := []
	for b in hs:
		if int(bins[b]) < maxi(3, int(n * 0.015)): continue
		if not out.is_empty() and float(b) - float(out[-1][0]) < 1.5:      # one floor: keep the busier height
			if int(bins[b]) > int(out[-1][1]): out[-1] = [b, bins[b]]
			continue
		out.append([b, bins[b]])
	return out

## 층 고르기: markers land on that floor (anything higher is looked through), the models turn see-through
func _set_cap(c: float) -> void:
	_cap = c
	for n in _nodes:
		if is_instance_valid(n):
			for g in (n as Node).find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).transparency = 0.0 if c == INF else 0.55
	_draw_nav()
	_panel_right(); _hint_text()

func _floor_row() -> void:
	if _floors.is_empty(): _floors = _find_floors()
	if _floors.size() < 2: return
	_right.add_child(WorkshopScreen.label("층 고르기 (위층·지붕은 투명해져요)", 13, MUTED))
	var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 4); g.add_theme_constant_override("v_separation", 4); _right.add_child(g)
	var all := WorkshopScreen.button("모든 층", _cap == INF, 13); all.custom_minimum_size = Vector2(78, 34); g.add_child(all)
	all.pressed.connect(func() -> void: Sfx.play("ui"); _set_cap(INF))
	for i in _floors.size():
		var y := float(_floors[i][0])
		var nm := (Lang.t("옥상") if i == _floors.size() - 1 and i >= 2 else Lang.t("%d층") % (i + 1)) + " %.1fm" % y
		var b := WorkshopScreen.button(nm, is_equal_approx(_cap, y + 1.2), 13); b.custom_minimum_size = Vector2(78, 34); g.add_child(b)
		b.pressed.connect(func() -> void: Sfx.play("ui"); _set_cap(y + 1.2))

## the invisible 30 m edge walls: taps and drops go through them (a camera outside the map looks over them)
func _edge_rids() -> Array[RID]:
	var out: Array[RID] = []
	if is_instance_valid(_ground):
		for w in _ground.find_children("EdgeWalls", "StaticBody3D", true, false): out.append((w as StaticBody3D).get_rid())
	return out

## where someone can stand at (x, z): every upward surface down the column with room to stand above it
## (a bridge over a road, a ledge over a cave, the floors of a building), lowest first
const STAND_ROOM := 1.4
func _stack_at(x: float, z: float) -> Array:
	var sp := _world.get_world_3d().direct_space_state
	var out := []
	var top := 400.0; var above := INF
	for k in 10:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, -10, z)); q.exclude = _edge_rids()
		var h := sp.intersect_ray(q)
		if not h: break
		var y: float = (h["position"] as Vector3).y
		if (h["normal"] as Vector3).y > 0.7 and above - y >= STAND_ROOM: out.push_front(snappedf(y, 0.01))
		above = y; top = y - 0.05
	return out

## a tap that has more than one standing height under it: ask which (위 / 아래, or the floors of a building)
func _put_marker_asking(id: String, at: Vector3) -> void:
	var ys := _stack_at(at.x, at.z) if _cap == INF else []
	if ys.size() < 2: _put_marker(id, at); return
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.55); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(dim)
	var n := ys.size()
	var pn := WorkshopScreen.panel(Vector2.ZERO, Vector2(360, 96 + n * 54)); dim.add_child(pn)
	pn.set_anchors_and_offsets_preset(Control.PRESET_CENTER); pn.position = (size - pn.size) * 0.5
	var t := WorkshopScreen.label(Lang.t("'%s' 어느 높이에 놓을까요?") % Lang.t(String(MapKit.info(id).get("name", ""))), 19, FG); t.position = Vector2(18, 14); pn.add_child(t)
	for i in n:
		var k := n - 1 - i                                  # highest first, as seen from above
		var y := float(ys[k])
		var nm: String = (Lang.t("위") if k == 1 else Lang.t("아래")) if n == 2 else (Lang.t("옥상") if k == n - 1 else Lang.t("%d층") % (k + 1))
		var b := WorkshopScreen.button("%s   %.1f m" % [nm, y], false, 18); b.position = Vector2(18, 52 + i * 54); b.size = Vector2(324, 46); pn.add_child(b)
		b.pressed.connect(func() -> void: Sfx.play("ui"); dim.queue_free(); _put_marker(id, Vector3(at.x, y, at.z)))
	var c := WorkshopScreen.button("취소", false, 15); c.position = Vector2(18, 52 + n * 54); c.size = Vector2(324, 34); pn.add_child(c)
	c.pressed.connect(func() -> void: dim.queue_free())

func _put_marker(id: String, at: Vector3) -> void:
	add_obj(id)
	var o: Array = _d["objs"][_sel]
	o[1] = snappedf(at.x, 0.1); o[2] = snappedf(at.y, 0.01); o[3] = snappedf(at.z, 0.1)
	if not _fit_marker(_sel):                           # nowhere to stand there: it is not placed
		_d["objs"].remove_at(_sel); _objs_root.remove_child(_nodes[_sel]); _nodes[_sel].queue_free(); _nodes.remove_at(_sel)
		_sel = -1; _update_sel(); return
	_refresh_obj(_sel)

## a spawn goes where a soldier can really stand on that floor: under it a floor, over it head room, no wall in
## the body - else the nearest such spot on the same floor (the same test the match uses). A site only needs its floor.
func _fit_marker(i: int) -> bool:
	var o: Array = _d["objs"][i]
	if not String(o[0]).begins_with("sp_"): return true
	var f = SpawnUtil.stand_spot(_world.get_world_3d().direct_space_state, Vector3(float(o[1]), float(o[2]), float(o[3])), _edge_rids())
	if f == null:
		WorkshopScreen.toast(self, "여기는 캐릭터가 설 수 없어요 (벽·낮은 천장) · 다른 곳에 놓아 주세요")
		return false
	var moved := Vector2(float(o[1]) - (f as Vector3).x, float(o[3]) - (f as Vector3).z).length() > 0.2
	o[1] = snappedf((f as Vector3).x, 0.1); o[2] = snappedf((f as Vector3).y, 0.01); o[3] = snappedf((f as Vector3).z, 0.1)
	if moved: WorkshopScreen.toast(self, "벽에 붙어 있어서 바로 옆 설 수 있는 자리로 옮겼어요")
	return true

func _pick(p: Vector2) -> int:
	var hs := _picks(p)
	return int(hs[0][1]) if hs.size() else -1

## everything under the finger, nearest first ([t, index]); hidden pieces are skipped
func _picks(p: Vector2) -> Array:
	var r := _ray(p)
	var out := []
	for i in _d["objs"].size():
		if i < _nodes.size() and is_instance_valid(_nodes[i]) and (_nodes[i] as Node).has_meta("hid"): continue
		var ob := _obb(i)
		var b: Basis = ob[1]; var inv := b.inverse()
		var o: Vector3 = inv * ((r[0] as Vector3) - (ob[0] as Vector3)); var d: Vector3 = inv * (r[1] as Vector3)
		var h: Vector3 = ob[2]
		var t0 := -1e9; var t1 := 1e9; var ok := true
		for a in 3:
			if absf(d[a]) < 1e-6:
				if absf(o[a]) > h[a]: ok = false
				continue
			var ta := (-h[a] - o[a]) / d[a]; var tb := (h[a] - o[a]) / d[a]
			t0 = maxf(t0, minf(ta, tb)); t1 = minf(t1, maxf(ta, tb))
		if ok and t1 >= t0 and t1 > 0:
			if MapKit.is_marker(String(_d["objs"][i][0])) or float(MapKit.info(String(_d["objs"][i][0])).get("size", [1, 1, 1])[1]) < 0.5: t0 -= 2.0   # flat things win over what is behind
			out.append([t0, i])
	out.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	return out

# ---------------------------------------------------------------- input (finger, pen, mouse)
func _input_view(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed: _touch[t.index] = t.position
		else: _touch.erase(t.index)
		if t.index == 0: _press(t.position, t.pressed)
		if _touch.size() == 2: _pinch0 = (_touch.values()[0] as Vector2).distance_to(_touch.values()[1])
	elif ev is InputEventScreenDrag:
		var dr := ev as InputEventScreenDrag
		if _touch.size() >= 2:
			var old: Vector2 = _touch[dr.index]
			_touch[dr.index] = dr.position
			var a: Vector2 = _touch.values()[0]; var b: Vector2 = _touch.values()[1]
			var dd := a.distance_to(b)
			if _pinch0 > 1.0: _dist *= _pinch0 / maxf(dd, 1.0)
			_pinch0 = dd
			_pan((dr.position - old) * 0.5)
			_moved = true; _place_cam()
		else:
			_touch[dr.index] = dr.position
			if dr.index == 0: _drag(dr.position, dr.relative)
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed: _dist *= 0.9; _place_cam()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed: _dist *= 1.1; _place_cam()
		elif mb.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available(): _press(mb.position, mb.pressed)
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_RIGHT: _pan(mm.relative); _place_cam()
		elif mm.button_mask & MOUSE_BUTTON_MASK_LEFT and not DisplayServer.is_touchscreen_available(): _drag(mm.position, mm.relative)

func _painting() -> bool:
	return String(_d.get("shape", "rect")) == "draw" and _paint != "off" and _touch.size() <= 1

func _press(p: Vector2, down: bool) -> void:
	if _painting():                                  # 직접 그리기: one finger / the pen paints the ground
		if down:
			_push_undo(); _cells = MapGround.cells_of(_d).duplicate(); _paint_at(p)
		else:
			_paint_flush(); _moved = true
		return
	if not down and _gz_mode != "":                  # a handle was being dragged: done (no tap-select on release)
		var was := _gz_mode
		_gz_mode = ""; _gz_tip = ""; _press_obj = -1; _bk_p0 = []
		if was.begins_with("b"): _bk_fill()
		if was.length() == 2 and _sel >= 0: _refresh_obj(_sel, true)      # (the colliders, at the new size)
		_menu_place(); _gz.queue_redraw()
		if was != "free" or _moved: return
	if down:
		_press_pos = p; _moved = false
		var gh := _gz_hit(p)
		if gh != "":
			_gz_mode = gh; _gz_p0 = p
			if not (gh.begins_with("bs") or gh.begins_with("bf")): _push_undo()
			_gz_o0 = (_d["objs"][_sel] as Array).duplicate()
			if gh.length() == 2:                             # 늘리기: make room for o[14..16], scale the model live inside "Stretch"
				var o2: Array = _d["objs"][_sel]
				while o2.size() < 17: o2.append(false if o2.size() == 13 else (1.0 if o2.size() >= 14 else (MapKit.ladder_len(o2) if o2.size() == 12 else 0.0)))
				_gz_o0 = o2.duplicate()
				var nd: Node3D = _nodes[_sel]
				if nd.get_node_or_null("Stretch") == null: MapKit._stretch(nd, MapKit.stretch_of(o2))
			_grp_snap()
			var gg := _gz_geo(); _gz_piv = Vector3((gg["base"] as Vector3).x, float(_gz_o0[2]), (gg["base"] as Vector3).z)
			if gh == "ring":
				var g0 = _ground_hit(p, float(_gz_o0[2]))
				_gz_a0 = atan2((g0 as Vector3).z - _gz_piv.z, (g0 as Vector3).x - _gz_piv.x) if g0 != null else 0.0
			if gh == "free":                             # (the old drag-to-move, from the centre dot)
				_press_obj = _sel; _drag_start_obj = Vector3(float(_gz_o0[1]), float(_gz_o0[2]), float(_gz_o0[3]))
				var hf = _ground_hit(p, _drag_start_obj.y); _drag_hit0 = hf if hf != null else _drag_start_obj
			_menu.visible = false
			return
		_press_obj = _pick(p) if _sel >= 0 and not _locked(_sel) and not _bk_on else -1
		if _press_obj != _sel and not (_group() and _press_obj in _grp): _press_obj = -1    # only the selection follows a drag
		_grp_snap()
		if _press_obj >= 0:
			var o: Array = _d["objs"][_press_obj]
			_drag_start_obj = Vector3(float(o[1]), float(o[2]), float(o[3])); _drag_start_yaw = float(o[4])
			var h = _ground_hit(p, float(o[2]))
			_drag_hit0 = h if h != null else _drag_start_obj
			_push_undo()
	else:
		var on_mark := -1                                  # a tap on a spawn / site already there selects it (to move / delete)
		if not _moved and _touch.size() <= 1 and _arm != "" and not _arm.begins_with("@"):
			var pk := _pick(p)
			if pk >= 0 and MapKit.is_marker(String(_d["objs"][pk][0])): on_mark = pk
		if on_mark >= 0:
			_arm = ""; _sel = on_mark; _catalog(); _hint_text(); _update_sel()
		elif not _moved and _touch.size() <= 1 and _arm != "":   # a marker is picked: put it where the finger is
			var h = _surface_hit(p)
			if h != null and _arm.begins_with("@"): _place_set(h)        # 붙여넣기 / 템플릿: the whole set, centred there
			elif h != null:
				if _taps(_arm): _put_obj(_arm, h)
				else: _put_marker_asking(_arm, h)
		elif not _moved and _touch.size() <= 1:              # a tap: select (or deselect)
			if _bk_on: _bk_tap(p)
			else: _tap_select(p)
		if _moved and _press_obj >= 0 and _press_obj < _d["objs"].size() and String(_d["objs"][_press_obj][0]).begins_with("sp_"):
			if not _fit_marker(_press_obj):                         # a dragged spawn settles where a soldier fits, else back
				var o: Array = _d["objs"][_press_obj]; o[1] = _drag_start_obj.x; o[2] = _drag_start_obj.y; o[3] = _drag_start_obj.z
			_refresh_obj(_press_obj)
		_press_obj = -1

func _drag(p: Vector2, rel: Vector2) -> void:
	if _painting() and not _cells.is_empty():
		_paint_at(p); return
	if p.distance_to(_press_pos) > 8.0: _moved = true
	if not _moved: return
	if _gz_mode != "" and _gz_mode != "free":
		_gz_drag(p); return
	if _press_obj >= 0:
		var o: Array = _d["objs"][_press_obj]
		if _tool == "rotate":
			var a := _drag_start_yaw - (p.x - _press_pos.x) * 0.6
			o[4] = fposmod(round(a / 15.0) * 15.0 if _snap else round(a), 360.0)   # (15° 맞춤 off: any whole degree)
		elif MapKit.is_marker(String(o[0])):              # spawns / sites follow the finger over every surface
			var hs = _surface_hit(p)
			if hs != null:
				var D := MapGround.dims(_d)
				o[1] = clampf(snappedf((hs as Vector3).x, 0.1), -D.x * 0.5, D.x * 0.5); o[3] = clampf(snappedf((hs as Vector3).z, 0.1), -D.y * 0.5, D.y * 0.5)
				var ys := _stack_at(float(o[1]), float(o[3]))      # stay on the same level (under a bridge stays under it)
				var ny: float = (hs as Vector3).y
				if not ys.is_empty() and _cap == INF:
					ny = float(ys[0])
					for y in ys: if absf(float(y) - _drag_start_obj.y) < absf(ny - _drag_start_obj.y): ny = float(y)
				o[2] = snappedf(ny, 0.01)
		else:
			var h = _ground_hit(p, _drag_start_obj.y)
			if h != null:
				var np: Vector3 = _drag_start_obj + ((h as Vector3) - _drag_hit0)
				if _grid: np.x = snappedf(np.x, _step); np.z = snappedf(np.z, _step)
				var D := MapGround.dims(_d)
				o[1] = clampf(np.x, -D.x * 0.5, D.x * 0.5); o[3] = clampf(np.z, -D.y * 0.5, D.y * 0.5)
				if _group(): _grp_shift(Vector3(float(o[1]) - _drag_start_obj.x, 0, float(o[3]) - _drag_start_obj.z), _press_obj); return
		_refresh_obj(_press_obj)
	else:
		_yaw -= rel.x * 0.006; _pitch -= rel.y * 0.005
		_place_cam()

# ---------------------------------------------------------------- 격자 단위 (grid step)
func _xstep() -> float: return _step if _step > 0.0 else 0.01
func _hstep() -> float: return maxf(_step * 0.5, 0.01) if _step > 0.0 else 0.01
func _step_name(x: float) -> String:
	if x <= 0.0: return Lang.t("끔")
	return ("%dm" % int(x)) if x >= 1.0 else ("%dcm" % roundi(x * 100.0))

## the 격자 button opens a row of steps under it; picking one closes it
func _grid_pick() -> void:
	if is_instance_valid(_grid_pop): _grid_pop.queue_free(); _grid_pop = null; return
	_grid_pop = PanelContainer.new()
	var st := WorkshopScreen.sb(Color(0.06, 0.07, 0.09, 1.0), ACCENT, 2, 14)
	st.content_margin_left = 12; st.content_margin_right = 12; st.content_margin_top = 10; st.content_margin_bottom = 10
	_grid_pop.add_theme_stylebox_override("panel", st); add_child(_grid_pop)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 6); _grid_pop.add_child(v)
	v.add_child(WorkshopScreen.label("옮길 때 한 칸 크기", 15, MUTED))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); v.add_child(h)
	for x in STEPS:
		var b := WorkshopScreen.button(_step_name(x), is_equal_approx(x, _step), 17); b.custom_minimum_size = Vector2(72, 50); h.add_child(b)
		var xv: float = x
		b.pressed.connect(func() -> void: Sfx.play("ui"); _set_step(xv))
	v.add_child(WorkshopScreen.label("높이는 그 절반씩 (10cm → 5cm)", 13, MUTED))
	var gb: Button = _tool_btns["grid"]
	_grid_pop.position = Vector2(maxf(8.0, gb.position.x - 40.0), gb.position.y + gb.size.y + 10.0)

func _set_step(x: float) -> void:
	_step = x; _grid = x > 0.0
	(_tool_btns["grid"] as Button).text = Lang.t("격자 ") + _step_name(x)
	if is_instance_valid(_grid_pop): _grid_pop.queue_free(); _grid_pop = null
	_make_ground(); _tools()
	if _sel >= 0: _panel_right()

# ---------------------------------------------------------------- handles on the selected object (+ its little menu)
## 빨강 / 파랑 = along x / z only, 초록 = height, 노란 고리 = turn, 흰 사각 = size, 흰 점 = free (on the ground)
var _gz: Control
var _gz_mode := ""
var _gz_p0 := Vector2.ZERO
var _gz_o0: Array = []
var _gz_a0 := 0.0
var _gz_tip := ""
var _menu: PanelContainer
var _menu_cols: HBoxContainer
const GZ_R := 34.0                  # finger radius of a handle end (design px)

func _placing() -> bool:                         # a card is armed: taps put pieces down, no handles in the way
	return String(_arm) != ""

func _locked(i: int) -> bool:
	var o: Array = _d["objs"][i]
	return o.size() > 13 and bool(o[13])

func _G(w: Vector3) -> Vector2:
	return _cam.unproject_position(w) * size / Vector2(_vp.size)

## the handles of the selection, in world space: {centre, x, z, y, scale, ring[], r}
func _gz_geo() -> Dictionary:
	var ob := _obb(_sel); var c: Vector3 = ob[0]; var h: Vector3 = ob[2]
	var o: Array = _d["objs"][_sel]
	var base := Vector3(float(o[1]), float(o[2]) + 0.05, float(o[3]))
	if _group():                                      # 여러 개 선택: one set of handles round the whole set
		var bb := _grp_aabb(); c = bb.get_center(); h = bb.size * 0.5
		base = Vector3(c.x, bb.position.y + 0.05, c.z)
	var L := clampf(maxf(h.x, h.z) + 1.6, 2.2, 14.0)
	var r := maxf(h.x, h.z) + 0.9
	var ring := []
	for k in 40: var a := TAU * k / 40.0; ring.append(base + Vector3(cos(a) * r, 0, sin(a) * r))
	return {"c": c, "x": c + Vector3(L, 0, 0), "z": c + Vector3(0, 0, L), "y": c + Vector3(0, h.y + 1.6, 0),
		"s": base + Vector3(r * 0.7071, h.y * 2.0, -r * 0.7071), "ring": ring, "L": L, "top": c + Vector3(0, h.y + 0.4, 0), "base": base}

var _st_mode := false               # 늘리기: the handles are the squares on the faces
var _st_sel := -1

func _stretching() -> bool:
	return _st_mode and _sel >= 0 and MapKit.can_stretch(String(_d["objs"][_sel][0]))

## the face squares: [name, local axis, side]; thin sides get their squares pushed out so they can be told apart
const FACES := [["+x", 0, 1.0], ["-x", 0, -1.0], ["+y", 1, 1.0], ["+z", 2, 1.0], ["-z", 2, -1.0]]
func _face_pts() -> Dictionary:
	var ob := _obb(_sel); var c: Vector3 = ob[0]; var b: Basis = ob[1]; var h: Vector3 = ob[2]
	var out := {}
	for f in FACES:
		var ax: int = f[1]; var sd: float = f[2]
		if f[0] == "-z" and h.z < 0.5: continue              # (a thin wall: one 두께 square is enough)
		var v := Vector3.ZERO; v[ax] = sd * (maxf(h[ax], 0.5) if ax != 1 else h[ax])
		if ax == 2: v.y = -h.y * 0.45                        # (두께: lower on the face, clear of the 높이 square)
		out[f[0]] = c + b * v
	return out

func _gz_kinds() -> Array:
	var id := String(_d["objs"][_sel][0])
	if _stretching(): return _face_pts().keys()
	if _group(): return ["free", "x", "z", "y", "ring"]
	if MapKit.is_marker(id): return ["free"]
	if id == "ladder" or JumpPiece.is_code(id): return ["free", "x", "z", "y", "ring"]
	return ["free", "x", "z", "y", "ring", "s"]

func _gz_hit(p: Vector2) -> String:
	if _sel < 0 or _locked(_sel) or _cam == null or _placing(): return ""
	if _bk_on: return _bk_hit(p)
	if _stretching():
		var fp := _face_pts(); var best := ""; var bd := GZ_R * 1.3
		for k in fp:
			var dd := p.distance_to(_G(fp[k]))
			if dd < bd: bd = dd; best = k
		return best
	var g := _gz_geo(); var kinds := _gz_kinds()
	for k in ["s", "y", "x", "z", "free"]:
		if kinds.has(k) and p.distance_to(_G(g[k] if k != "free" else g["c"])) < GZ_R * (1.3 if k != "free" else 1.0): return k
	if kinds.has("ring"):
		var pts: Array = (g["ring"] as Array).map(func(w): return _G(w))
		for i in pts.size():
			var a: Vector2 = pts[i]; var b: Vector2 = pts[(i + 1) % pts.size()]
			if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 26.0: return "ring"
	return ""

func _gz_drag(p: Vector2) -> void:
	if _gz_mode.begins_with("b"): _bk_drag(p); return
	var o: Array = _d["objs"][_sel]
	var g := _gz_geo(); var c2 := _G(g["c"])
	if _gz_mode.length() == 2:
		_st_drag(p); return
	match _gz_mode:
		"x", "z", "y":
			var axis := {"x": Vector3.RIGHT, "z": Vector3.BACK, "y": Vector3.UP}[_gz_mode] as Vector3
			var a2 := _G(g[_gz_mode]) - c2
			if a2.length() < 4.0: return
			var d := (p - _gz_p0).dot(a2.normalized()) * float(g["L"] if _gz_mode != "y" else (g["y"] as Vector3).distance_to(g["c"])) / a2.length()
			var stp := _hstep() if _gz_mode == "y" else _xstep()
			d = snappedf(d, stp)
			var k := {"x": 1, "y": 2, "z": 3}[_gz_mode] as int
			var v := float(_gz_o0[k]) + d
			if _gz_mode == "y": v = maxf(v, -30.0)
			else:
				var D := MapGround.dims(_d); var lim: float = (D.x if _gz_mode == "x" else D.y) * 0.5
				v = clampf(v, -lim, lim)
			o[k] = snappedf(v, 0.01)
			_gz_tip = (Lang.t("높이 %.2fm") if _gz_mode == "y" else ("X %+.2fm" if _gz_mode == "x" else "Z %+.2fm")) % (v if _gz_mode == "y" else d)
			if _group():
				var dv := Vector3.ZERO; dv[k - 1] = float(o[k]) - float(_gz_o0[k])
				_grp_shift(dv, _sel); _gz.queue_redraw(); return
		"ring":
			var gp = _ground_hit(p, float(_gz_o0[2]))
			if gp == null: return
			var a1 := atan2((gp as Vector3).z - _gz_piv.z, (gp as Vector3).x - _gz_piv.x)
			if _group():
				var dd := -rad_to_deg(wrapf(a1 - _gz_a0, -PI, PI))
				dd = round(dd / 15.0) * 15.0 if _snap else round(dd)
				_grp_turn(dd); _gz_tip = Lang.t("회전 %+d°") % int(dd); _gz.queue_redraw(); return
			var deg := float(_gz_o0[4]) - rad_to_deg(wrapf(a1 - _gz_a0, -PI, PI))
			deg = round(deg / 15.0) * 15.0 if _snap else round(deg)
			o[4] = fposmod(deg, 360.0)
			_gz_tip = Lang.t("회전 %d°") % int(o[4])
		"s":
			var r0 := maxf(_gz_p0.distance_to(c2), 10.0)
			var k := clampf(float(_gz_o0[5]) * p.distance_to(c2) / r0, 0.5, 2.0)
			o[5] = snappedf(k, 0.05 if _step >= 0.5 else 0.01)
			_gz_tip = Lang.t("크기 %d%%") % roundi(float(o[5]) * 100.0)
	_refresh_obj(_sel)
	_gz.queue_redraw()

func _st_drag(p: Vector2) -> void:
	var o: Array = _d["objs"][_sel]
	var ax: int = {"x": 0, "y": 1, "z": 2}[_gz_mode.substr(1)]; var sd := 1.0 if _gz_mode[0] == "+" else -1.0
	var ob0 := _obb_of(_gz_o0); var b: Basis = ob0[1]; var c0: Vector3 = ob0[0]
	var u := b[ax] * sd                       # outward
	var a2 := _G(c0 + u) - _G(c0)
	if a2.length() < 2.0: return
	var d := (p - _gz_p0).dot(a2.normalized()) / a2.length()
	var inf := MapKit.info(String(o[0])); var sz: Array = inf.get("size", [1, 1, 1]); var off: Array = inf.get("off", [0, 0])
	var k := float(o[5]); var base := maxf(float(sz[ax]), 0.05) * k
	var S0 := MapKit.stretch_of(_gz_o0)[ax]
	var L0 := base * S0
	var L1 := clampf(snappedf(L0 + d, _hstep() if ax == 1 else _xstep()), base * 0.25, base * 10.0)
	var S1 := L1 / base
	o[14 + ax] = snappedf(S1, 0.001)
	var lo := [float(off[0]), float(inf.get("ymin", 0.0)), float(off[1])][ax] as float
	var anchor := lo - sd * float(sz[ax]) * 0.5 if ax != 1 else lo   # the side that stays (y: the bottom)
	var shift := b[ax] * anchor * k * (S0 - float(o[14 + ax]))
	o[1] = snappedf(float(_gz_o0[1]) + shift.x, 0.001); o[2] = snappedf(float(_gz_o0[2]) + shift.y, 0.001); o[3] = snappedf(float(_gz_o0[3]) + shift.z, 0.001)
	_refresh_obj(_sel)
	var st: Node3D = (_nodes[_sel] as Node3D).get_node_or_null("Stretch")
	if st: st.scale = MapKit.stretch_of(o)
	_update_sel()
	_gz_tip = "%s %.2fm → %.2fm" % [Lang.t(["가로", "높이", "두께"][ax]), L0, L1]
	_gz.queue_redraw()

func _gz_draw() -> void:
	if _sel < 0 or _cam == null or _sel >= _d["objs"].size(): return
	if _bk_on: _bk_draw(); return
	var g := _gz_geo(); var kinds := _gz_kinds(); var lock := _locked(_sel)
	if lock or _placing(): return
	if _stretching():
		if _gz_mode != "":                                # the size it had (dashed)
			var ob0 := _obb_of(_gz_o0); var c0: Vector3 = ob0[0]; var b0: Basis = ob0[1]; var h0: Vector3 = ob0[2]
			var cs := []
			for sx in [-1, 1]: for sy in [-1, 1]: for sz in [-1, 1]: cs.append(_G(c0 + b0 * Vector3(sx * h0.x, sy * h0.y, sz * h0.z)))
			for e in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]:
				_gz.draw_dashed_line(cs[e[0]], cs[e[1]], Color(1, 1, 1, 0.85), 2.0, 10.0)
		var fp := _face_pts()
		var cols := {"x": Color(0.92, 0.27, 0.23), "y": Color(0.27, 0.82, 0.35), "z": Color(0.27, 0.51, 1.0)}
		var f := ThemeDB.fallback_font
		for kf in fp:
			var sp := _G(fp[kf]); var col: Color = cols[String(kf).substr(1)]
			if _gz_mode != "" and _gz_mode != kf: col.a = 0.3
			var r := 22.0 if _gz_mode == kf else 18.0
			_gz.draw_rect(Rect2(sp - Vector2(r, r), Vector2(r, r) * 2.0), col); _gz.draw_rect(Rect2(sp - Vector2(r, r), Vector2(r, r) * 2.0), Color(1, 1, 1, col.a), false, 3.0)
			if _gz_mode == "" and kf in ["+x", "+y", "+z"]:
				var t: String = Lang.t({"+x": "가로", "+y": "높이", "+z": "두께"}[kf])
				var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
				_gz.draw_rect(Rect2(sp + Vector2(-tw * 0.5 - 6, -56), Vector2(tw + 12, 28)), Color(0, 0, 0, 0.65))
				_gz.draw_string(f, sp + Vector2(-tw * 0.5, -36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col.lightened(0.4))
		if _gz_tip != "":
			var fs := 26; var tw2 := f.get_string_size(_gz_tip, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var at := get_local_mouse_position() + Vector2(30, -60)
			_gz.draw_rect(Rect2(at, Vector2(tw2 + 28, 44)), Color(1, 1, 1, 0.92))
			_gz.draw_string(f, at + Vector2(14, 32), _gz_tip, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.1, 0.1))
		return
	var c := _G(g["c"])
	var on := func(k: String) -> float: return 1.0 if _gz_mode == "" or _gz_mode == k else 0.3
	if kinds.has("ring"):
		var pts := PackedVector2Array()
		for w in g["ring"]: pts.append(_G(w))
		pts.append(pts[0])
		_gz.draw_polyline(pts, Color(1, 0.8, 0.15, 0.85 * on.call("ring")), 9.0 if _gz_mode == "ring" else 6.0, true)
		for k in [0, 10, 20, 30]: _gz.draw_circle(pts[k], 13.0, Color(1, 0.8, 0.15, on.call("ring")))
	for k in ["x", "z", "y"]:
		if not kinds.has(k): continue
		var col := {"x": Color(0.92, 0.27, 0.23), "z": Color(0.27, 0.51, 1.0), "y": Color(0.27, 0.82, 0.35)}[k] as Color
		col.a = on.call(k)
		var e := _G(g[k]); var dv := (e - c).normalized()
		_gz.draw_line(c, e, col, 10.0, true)
		var nrm := Vector2(-dv.y, dv.x)
		_gz.draw_colored_polygon(PackedVector2Array([e + dv * 30.0, e - dv * 8.0 + nrm * 20.0, e - dv * 8.0 - nrm * 20.0]), col)
	if kinds.has("s"):
		var sp := _G(g["s"])
		_gz.draw_rect(Rect2(sp - Vector2(16, 16), Vector2(32, 32)), Color(1, 1, 1, on.call("s")))
		_gz.draw_rect(Rect2(sp - Vector2(16, 16), Vector2(32, 32)), Color(0.15, 0.15, 0.15, on.call("s")), false, 3.0)
		var ink := Color(0.15, 0.15, 0.15, on.call("s"))          # ⤢ : a corner-to-corner arrow
		_gz.draw_line(sp + Vector2(-9, 9), sp + Vector2(9, -9), ink, 3.0)
		for e2 in [[Vector2(9, -9), Vector2(-1, 0), Vector2(0, 1)], [Vector2(-9, 9), Vector2(1, 0), Vector2(0, -1)]]:
			_gz.draw_colored_polygon(PackedVector2Array([sp + e2[0], sp + e2[0] + e2[1] * 8.0, sp + e2[0] + e2[2] * 8.0]), ink)
	_gz.draw_circle(c, 20.0, Color(1, 1, 1, 0.95 * on.call("free"))); _gz.draw_arc(c, 20.0, 0, TAU, 24, Color(0.15, 0.15, 0.15), 3.0)
	if _gz_tip != "":
		var f := ThemeDB.fallback_font; var fs := 26
		var tw := f.get_string_size(_gz_tip, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := get_local_mouse_position() + Vector2(30, -60)
		_gz.draw_rect(Rect2(at, Vector2(tw + 28, 44)), Color(1, 1, 1, 0.92))
		_gz.draw_string(f, at + Vector2(14, 32), _gz_tip, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.1, 0.1))

## the little menu over the selected object
func _menu_build() -> void:
	_menu = PanelContainer.new(); _menu.add_theme_stylebox_override("panel", WorkshopScreen.sb(Color(0.06, 0.07, 0.09, 0.94), ACCENT, 2, 14))
	_menu.visible = false; add_child(_menu)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 6); _menu.add_child(v)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 6); v.add_child(row)
	_menu_cols = HBoxContainer.new(); _menu_cols.add_theme_constant_override("separation", 6); _menu_cols.visible = false; v.add_child(_menu_cols)
	for t in [["cnt", "해제"], ["dup", "복제"], ["copy", "복사"], ["del", "삭제"], ["r90", "90°"], ["sm", "작게"], ["bg", "크게"], ["st", "늘리기"], ["shape", "모양"], ["floor", "바닥에"], ["col", "색"], ["hide", "숨기기"], ["tpl", "템플릿으로"], ["lock", "고정"], ["more", "자세히"]]:
		var b := WorkshopScreen.button(t[1], false, 16); b.custom_minimum_size = Vector2(58, 44); b.set_meta("k", t[0]); row.add_child(b)
		var key: String = t[0]
		b.pressed.connect(func() -> void: Sfx.play("ui"); _menu_do(key))
	for h2 in COLS:
		var cb := Button.new(); cb.focus_mode = Control.FOCUS_NONE; cb.custom_minimum_size = Vector2(44, 36)
		var cc := Color.from_string(h2, Color(0.2, 0.2, 0.2)) if h2 != "" else Color(0.2, 0.22, 0.25)
		for st in ["normal", "hover", "pressed"]: cb.add_theme_stylebox_override(st, WorkshopScreen.sb(cc, Color(0, 0, 0, 0.4), 1, 6))
		if h2 == "": cb.text = "원래"; cb.add_theme_font_size_override("font_size", 12)
		var hv: String = h2
		cb.pressed.connect(func() -> void: Sfx.play("ui"); _setv(6, hv, true)); _menu_cols.add_child(cb)

func _menu_do(key: String) -> void:
	if _sel < 0: return
	var o: Array = _d["objs"][_sel]
	if key in ["copy", "hide", "tpl", "cnt"] or (_group() and key in ["dup", "del", "r90", "floor"]):
		_set_do(key); _menu_place(); return
	match key:
		"dup": _dup()
		"del": _del()
		"r90": _setv(4, fposmod(float(o[4]) + 90.0, 360.0))
		"sm": _setv(5, maxf(0.5, snappedf(float(o[5]) - 0.1, 0.05)))
		"bg": _setv(5, minf(2.0, snappedf(float(o[5]) + 0.1, 0.05)))
		"floor": _setv(2, snappedf(-MapKit.lowest(o), 0.01) if MapKit.can_tilt(String(o[0])) else 0.0)
		"col": _menu_cols.visible = not _menu_cols.visible
		"lock": _setv(13, not _locked(_sel)); _update_sel()
		"st": _st_mode = not _st_mode; _gz.queue_redraw()
		"more": _right_open = true; _layout()
		"shape": _bk_enter(); return
	_menu_place()

## show / hide / move the menu: over the selection, kept on screen; a locked piece offers only 풀기 · 자세히
func _menu_place() -> void:
	if _menu == null: return
	var show: bool = _sel >= 0 and _gz_mode == "" and not _placing() and _cam != null and _sel < (_d["objs"] as Array).size() and not _bk_on
	_menu.visible = show
	if not show: _menu_cols.visible = false; _gz.queue_redraw(); return
	var o: Array = _d["objs"][_sel]
	var lock := _locked(_sel); var marker := MapKit.is_marker(String(o[0]))
	var grp := _group()
	for b in (_menu.get_child(0).get_child(0) as HBoxContainer).get_children():
		var k: String = b.get_meta("k")
		b.visible = (k in ["lock", "more"]) if lock else not (marker and k in ["r90", "sm", "bg", "floor", "col", "lock", "tpl"])
		if k == "cnt": b.visible = grp; (b as Button).text = Lang.t("%d개 · 해제") % _grp.size()
		if grp and k in ["sm", "bg", "st", "col", "lock", "more"]: b.visible = false
		if k == "st" and not grp:
			b.visible = b.visible and MapKit.can_stretch(String(o[0]))
			if not b.has_meta("on") or b.get_meta("on") != _st_mode: _style_on(b as Button, _st_mode); b.set_meta("on", _st_mode)
		if k == "lock": (b as Button).text = "고정 풀기" if lock else "고정"
		if k == "shape": b.visible = not lock and not grp and Block.is_block(String(o[0]))
	if lock: _menu_cols.visible = false
	_menu.reset_size()
	var top := _G(_gz_geo()["top"])
	var ms := _menu.get_combined_minimum_size()
	var pos := top - Vector2(ms.x * 0.5, ms.y + 70.0)
	pos.x = clampf(pos.x, 8.0, size.x - ms.x - 8.0); pos.y = clampf(pos.y, 70.0, size.y - ms.y - 8.0)
	_menu.position = pos
	_gz.queue_redraw()

func _process(_dt: float) -> void:
	if _sel >= 0 and _menu: _menu_place()                 # (the camera moves: keep it over the piece)

func _pan(rel: Vector2) -> void:
	var k := _dist * 0.0022
	var right := Vector3(cos(_yaw), 0, -sin(_yaw)); var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	_target -= right * rel.x * k
	_target += fwd * rel.y * k * (1.0 if _pitch > -1.5 else 1.0)

# ---------------------------------------------------------------- edits
func _push_undo() -> void:
	hide_nav()                                       # (the map changed: the route colours are out of date)
	_undo.append(JSON.stringify(_d)); _redo.clear()
	if _undo.size() > 60: _undo.pop_front()

func _undo_do(redo: bool) -> void:
	var src: Array = _redo if redo else _undo
	if src.is_empty(): return
	(_undo if redo else _redo).append(JSON.stringify(_d))
	_d = JSON.parse_string(src.pop_back())
	_grp = []
	_rebuild()

func add_obj(id: String) -> void:
	if _d["objs"].size() >= MapKit.MAX_OBJS:
		WorkshopScreen.toast(self, Lang.t("오브젝트는 %d개까지예요 (폰 성능)") % MapKit.MAX_OBJS); return
	_push_undo()
	var p := _target
	if _grid: p.x = round(p.x); p.z = round(p.z)
	var o := [id, snappedf(p.x, 0.5), 0.0, snappedf(p.z, 0.5), 0.0, 1.0, "", MapKit.default_mode(id)]
	if id == "ladder": o += [0.0, 0.0, 0.0, 0.0, 3.0]               # (length 3 m)
	o += JumpPiece.extra(id)                                         # (moving / turning pieces: their settings, o[8..12])
	o += Block.extra(id)                                             # (블록: its corners and face materials, o[8..18])
	if MapKit.is_marker(id): o[2] = _top_at(float(o[1]), float(o[3]))   # on the roof / deck / hill below
	_d["objs"].append(o)
	_nodes.append(_mk(o))
	_sel = _d["objs"].size() - 1
	_note_recent(id)
	_update_sel()

## jump-map pieces are put down by tapping, again and again (a course is many pieces); the card stays picked
func _taps(id: String) -> bool:
	return String(MapKit.info(id).get("cat", "")) == "점프맵"

## a piece where the finger tapped: on the floor / the top of what is there (a platform on a pillar...)
func _put_obj(id: String, at: Vector3) -> void:
	if _d["objs"].size() >= MapKit.MAX_OBJS:
		WorkshopScreen.toast(self, Lang.t("오브젝트는 %d개까지예요 (폰 성능)") % MapKit.MAX_OBJS); return
	_push_undo()
	var x := snappedf(at.x, 0.5); var z := snappedf(at.z, 0.5)
	if _grid: x = round(at.x); z = round(at.z)
	var o := [id, x, snappedf(maxf(at.y, 0.0), 0.05), z, 0.0, 1.0, "", MapKit.default_mode(id)]
	o += JumpPiece.extra(id)
	o += Block.extra(id)
	_note_recent(id)
	_d["objs"].append(o)
	_nodes.append(_mk(o))
	_sel = _d["objs"].size() - 1
	_update_sel()

func _dup() -> void:
	if _sel < 0: return
	_push_undo()
	var o: Array = (_d["objs"][_sel] as Array).duplicate()
	o[1] = float(o[1]) + 2.0; o[3] = float(o[3]) + 2.0
	_d["objs"].append(o)
	_nodes.append(_mk(o))
	_sel = _d["objs"].size() - 1; _update_sel()

func _del() -> void:
	if _sel < 0: return
	_push_undo()
	_d["objs"].remove_at(_sel); _objs_root.remove_child(_nodes[_sel]); _nodes[_sel].queue_free(); _nodes.remove_at(_sel)
	_sel = -1; _update_sel()

func _setv(k: int, v, remake := false) -> void:
	if _sel < 0: return
	_push_undo()
	var o: Array = _d["objs"][_sel]
	while o.size() <= k:                             # (door opening / tilt / lock: added on first use, with each slot's own default)
		var n := o.size()
		o.append(o[8] if n == 9 else (MapKit.ladder_len(o) if String(o[0]) == "ladder" else JumpPiece.move_dist(o)) if n == 12 else (false if n == 13 else (1.0 if n >= 14 else 0.0)))
	o[k] = v
	_refresh_obj(_sel, remake)

# ---------------------------------------------------------------- UI
func _build_ui(nm: String) -> void:
	var top := PanelContainer.new(); top.add_theme_stylebox_override("panel", WorkshopScreen.sb(Color(0.05, 0.06, 0.08, 0.85), Color(0, 0, 0, 0), 0, 0))
	add_child(top); top.mouse_filter = Control.MOUSE_FILTER_STOP
	WorkshopScreen.fit(top, Vector2(0, 0), Vector2(1280, 64), "stretch")
	var back := WorkshopScreen.button("‹ 제작", false, 20); back.position = Vector2(16, 10); back.size = Vector2(96, 44); add_child(back)
	back.pressed.connect(func() -> void: Sfx.play("ui"); queue_free())
	_name = LineEdit.new(); _name.text = nm; _name.max_length = 24; _name.position = Vector2(122, 10); _name.size = Vector2(220, 44)
	_name.add_theme_font_size_override("font_size", 20); _name.add_theme_stylebox_override("normal", WorkshopScreen.sb(Color(0, 0, 0, 0.3), LINE, 1, 8))
	add_child(_name)
	var x := 356.0
	for t in [["undo", "되돌리기"], ["redo", "다시"], ["grid", Lang.t("격자 ") + _step_name(_step)]]:      # (옮기기 · 돌리기 · 크기: the handles on the object)
		var b := WorkshopScreen.button(t[1], false, 16); b.position = Vector2(x, 10); b.size = Vector2({"grid": 92, "undo": 92}.get(t[0], 70), 44)
		x += b.size.x + 6
		add_child(b); _tool_btns[t[0]] = b
		var key: String = t[0]
		b.pressed.connect(func() -> void:
			Sfx.play("ui")
			match key:
				"move", "rotate": _tool = key
				"dup": _dup()
				"del": _del()
				"undo": _undo_do(false)
				"redo": _undo_do(true)
				"grid": _grid_pick()
			_tools())
	_tools()

	# 아래 서랍 (bottom drawer): a row of categories and a row of big cards, both moved with the thumb; folds away
	_drawer = Panel.new(); _drawer.add_theme_stylebox_override("panel", WorkshopScreen.sb(Color(0.07, 0.08, 0.1, 0.94), ACCENT, 0, 0))
	add_child(_drawer)
	var line := ColorRect.new(); line.color = ACCENT; line.set_anchors_preset(Control.PRESET_TOP_WIDE); line.offset_bottom = 2; _drawer.add_child(line)
	_cat_box = TouchStrip.new(); _cat_box.position = Vector2(12, 10); _drawer.add_child(_cat_box)
	_cat_box.row.add_theme_constant_override("separation", 8)
	_cat_box.picked.connect(func(i: int) -> void:
		Sfx.play("ui")
		var c: String = _cat_ids[i]
		if c == "@full": markers_only = false; _arm = ""; _catalog(); _panel_right(); _hint_text(); return
		_cat = c; _search.text = ""; _catalog())
	_search = LineEdit.new(); _search.placeholder_text = "이름으로 찾기"; _search.clear_button_enabled = true
	_search.add_theme_font_size_override("font_size", 18); _search.add_theme_stylebox_override("normal", WorkshopScreen.sb(CARD, LINE, 1, 10))
	_search.add_theme_stylebox_override("focus", WorkshopScreen.sb(CARD, ACCENT, 2, 10)); _drawer.add_child(_search)
	_search.text_changed.connect(func(_t: String) -> void: _catalog())
	_cards = TouchStrip.new(); _cards.position = Vector2(12, 62); _drawer.add_child(_cards)
	_cards.row.add_theme_constant_override("separation", 10)
	_cards.picked.connect(func(i: int) -> void: _card_pick(i))
	_drawer_tab = WorkshopScreen.button("오브젝트 ▼", true, 15); _drawer_tab.size = Vector2(130, 34); add_child(_drawer_tab)
	_drawer_tab.pressed.connect(func() -> void: Sfx.play("ui"); _drawer_open = not _drawer_open; _layout())
	_catalog()

	_view_box = HBoxContainer.new(); _view_box.position = Vector2(12, 72); _view_box.add_theme_constant_override("separation", 6); add_child(_view_box)
	for v in [["top", "위에서"], ["3d", "3D"], ["walk", "걸어보기"]]:
		var b := WorkshopScreen.button(v[1], false, 15); b.custom_minimum_size = Vector2(80, 38); b.set_meta("v", v[0])
		var key: String = v[0]
		b.pressed.connect(func() -> void: Sfx.play("ui"); _play(0) if key == "walk" else _view(key))
		_view_box.add_child(b)
	_hint = WorkshopScreen.label("한 손가락: 화면 회전 · 두 손가락: 이동 / 확대·축소\n탭 = 선택 · 화살표·고리·흰 사각을 끌어 옮기기·돌리기·크기", 13, FG)
	_hint.position = Vector2(282, 74); add_child(_hint)
	_hint_text()
	var rt := WorkshopScreen.button("설정 ▶", false, 15); rt.size = Vector2(96, 44); add_child(rt); _rt_btn = rt
	WorkshopScreen.fit(rt, Vector2(1172, 10), Vector2(96, 44), "right")
	rt.pressed.connect(func() -> void: Sfx.play("ui"); _right_open = not _right_open; rt.text = "설정 ▶" if _right_open else "설정 ◀"; _layout())

	var right := WorkshopScreen.panel(Vector2(1000, 74), Vector2(268, 634)); add_child(right)
	WorkshopScreen.fit(right, Vector2(1000, 74), Vector2(268, 634), "right"); _right_panel = right
	right.self_modulate = Color(1, 1, 1, 0.94)
	var rsc := ScrollContainer.new(); rsc.position = Vector2(12, 8); rsc.size = Vector2(250, 500)   # (scrolls when the settings are long)
	rsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; right.add_child(rsc)
	_right = VBoxContainer.new(); _right.custom_minimum_size = Vector2(244, 0)
	_right.add_theme_constant_override("separation", 6); rsc.add_child(_right)
	var pl := WorkshopScreen.button("▶ 바로 플레이 (봇과 시험)", false, 16); pl.position = Vector2(12, 520); pl.size = Vector2(244, 46); right.add_child(pl)
	pl.pressed.connect(func() -> void: Sfx.play("ui"); _play(-1))
	var sv := WorkshopScreen.button("저장", true, 20); sv.position = Vector2(12, 574); sv.size = Vector2(244, 50); right.add_child(sv)
	sv.pressed.connect(func() -> void: Sfx.play("ui"); _save(); WorkshopScreen.toast(self, "저장했어요"))
	_panel_right()
	_build_ext_ui()
	_menu_build()
	_layout()

## where the drawer / its tab / the settings panel sit (open or folded)
const DRAWER_H := 200.0
func _layout() -> void:
	if _right_panel: _right_panel.visible = _right_open
	if _rt_btn: _rt_btn.text = "설정 ▶" if _right_open else "설정 ◀"
	var rgap := 292.0 if _right_open else 12.0
	_drawer.visible = _drawer_open and not _bk_on
	WorkshopScreen.fit(_drawer, Vector2(0, 720 - DRAWER_H), Vector2(1280 - rgap, DRAWER_H), "stretch")
	await get_tree().process_frame
	var w := _drawer.size.x
	_search.position = Vector2(w - 232, 8); _search.size = Vector2(220, 44)
	_cat_box.size = Vector2(w - 260, 44)
	_cards.size = Vector2(w - 24, 130)
	_drawer_tab.text = "오브젝트 ▼" if _drawer_open else "오브젝트 ▲"
	_drawer_tab.position = Vector2(12, (720 - DRAWER_H - 40) if _drawer_open else 676)
	if _hid_btn: _hid_btn.position = Vector2(152, _drawer_tab.position.y)

## the pieces recently put on a map (newest first) - the 최근 category
static func recent() -> Array:
	return (Profile._d.get("mk_recent", []) as Array).filter(func(i): return MapKit.meta().has(i) or ModelLib.is_model(i))
static func _note_recent(id: String) -> void:
	if MapKit.is_marker(id): return
	var r: Array = Profile._d.get("mk_recent", [])
	r.erase(id); r.push_front(id); Profile._d["mk_recent"] = r.slice(0, 16)

func _card_pick(i: int) -> void:
	Sfx.play("ui")
	var id: String = _card_ids[i]
	if id == "@none": return
	if id.begins_with("@tpl"): _tpl_pick(id); return
	if id == "":                                       # + 불러오기: the import screen, then back here
		var scr := ModelImportScreen.new(); add_child(scr)
		scr.tree_exited.connect(func() -> void: if is_inside_tree(): _catalog())
		return
	if MapKit.is_marker(id) or _taps(id):              # spawns / sites / jump pieces: pick, then tap the map (as many as you like)
		_arm = "" if _arm == id else id                 # (the same card again: stop placing - nothing is added)
		_catalog(); _hint_text()
	else:
		_arm = ""; add_obj(id); _catalog()

func _tools() -> void:
	for k in _tool_btns:
		_style_on(_tool_btns[k], (k == _tool) or (k == "grid" and _grid))

func _style_on(b: Button, on: bool) -> void:
	var bg := ACCENT if on else Color(0.05, 0.06, 0.08, 0.7)
	for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, WorkshopScreen.sb(bg, ACCENT, 2, 10))
	b.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04) if on else ACCENT)
	b.add_theme_color_override("font_hover_color", Color(0.08, 0.06, 0.04) if on else ACCENT)

func _catalog() -> void:
	if _cat_box == null: return
	_cat_box.clear(); _cat_ids.clear()
	var chip := func(t: String, on: bool, key: String) -> void:
		var c := Panel.new(); c.add_theme_stylebox_override("panel", WorkshopScreen.sb(ACCENT if on else CARD, ACCENT if on else LINE, 2, 22))
		var l := WorkshopScreen.label(t, 18, Color(0.08, 0.06, 0.04) if on else FG); l.position = Vector2(18, 9); c.add_child(l)
		c.custom_minimum_size = Vector2(l.get_minimum_size().x + 36, 44)
		_cat_box.add_item(c); _cat_ids.append(key)
	var q := _search.text.strip_edges() if _search else ""
	if markers_only:                                  # 스폰·폭탄 구역만: no other objects here
		_cat = "게임"
		chip.call("전체 편집으로", false, "@full")
		chip.call("스폰·폭탄 구역", true, "게임")
	else:
		chip.call("최근", _cat == "최근" and q == "", "최근")
		chip.call("템플릿", _cat == "템플릿" and q == "", "템플릿")
		for c in MapKit.CATS: chip.call(c, c == _cat and q == "", c)
		var at := _cat_ids.find(_cat)
		if at >= 0: _cat_box.show_item(at)
	_cards.clear(); _card_ids.clear()
	_paste_ui()
	if _cat == "템플릿" and q == "" and not markers_only:
		_tpl_cards(); return
	var ids: Array
	if q != "": ids = MapKit.ids("전체").filter(func(i): return String(MapKit.info(i).get("name", "")).to_lower().contains(q.to_lower()) or Lang.t(String(MapKit.info(i).get("name", ""))).to_lower().contains(q.to_lower()))
	elif _cat == "최근": ids = recent()
	else: ids = MapKit.ids(_cat)
	if _cat == "내 모델" and q == "":
		var ib := Panel.new(); ib.add_theme_stylebox_override("panel", WorkshopScreen.sb(CARD, ACCENT, 2, 10)); ib.custom_minimum_size = Vector2(140, 126)
		var pl := WorkshopScreen.label("+", 48, ACCENT); pl.position = Vector2(56, 8); ib.add_child(pl)
		var il := WorkshopScreen.label("불러오기", 16, ACCENT); il.position = Vector2(6, 96); il.size = Vector2(128, 22); il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ib.add_child(il)
		_cards.add_item(ib); _card_ids.append("")
	if ids.is_empty():
		var e := WorkshopScreen.label("최근에 놓은 것이 없어요 · 카테고리에서 골라 보세요" if _cat == "최근" and q == "" else "찾는 이름이 없어요", 16, MUTED)
		e.custom_minimum_size = Vector2(400, 126); e.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; _cards.add_item(e); _card_ids.append("@none")
	for id in ids:
		var armed: bool = _arm == id
		var b := Panel.new(); b.custom_minimum_size = Vector2(140, 126)
		b.add_theme_stylebox_override("panel", WorkshopScreen.sb(Color(0.3, 0.17, 0.06) if armed else CARD, ACCENT if armed else LINE, 3 if armed else 1, 10))
		var path := "res://assets/mapkit/thumbs/%s.png" % id
		var utex := ModelLib.card(id) if ModelLib.is_model(id) else null
		if utex or ResourceLoader.exists(path):
			var tr := TextureRect.new(); tr.texture = utex if utex else load(path); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; tr.position = Vector2(6, 4); tr.size = Vector2(128, 88); b.add_child(tr)
		else:
			var cr := ColorRect.new(); cr.color = MapKit.MARKERS.get(id, {}).get("col", Color.GRAY); cr.position = Vector2(40, 16); cr.size = Vector2(60, 60); b.add_child(cr)
		var l := WorkshopScreen.label(String(MapKit.info(id)["name"]), 15, FG); l.position = Vector2(4, 98); l.size = Vector2(132, 22)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.clip_text = true; b.add_child(l)
		_cards.add_item(b); _card_ids.append(id)

func _row(label: String) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 4)
	var l := WorkshopScreen.label(label, 14, MUTED); l.custom_minimum_size = Vector2(52, 0); h.add_child(l)
	_right.add_child(h)
	return h

func _small(h: Container, t: String, cb: Callable, w := 44) -> Button:
	var b := WorkshopScreen.button(t, false, 15); b.custom_minimum_size = Vector2(w, 36)
	b.pressed.connect(func() -> void: Sfx.play("ui"); cb.call())
	h.add_child(b); return b

func _panel_right() -> void:
	for c in _right.get_children(): c.queue_free()
	if _sel >= 0:
		var o: Array = _d["objs"][_sel]
		var inf := MapKit.info(String(o[0]))
		_right.add_child(WorkshopScreen.label(Lang.t("선택: ") + Lang.t(String(inf.get("name", "?"))), 18, FG))
		for a in [["X", 1], ["높이", 2], ["Z", 3]]:
			var h := _row(String(a[0]))
			var k: int = a[1]
			var step := _hstep() if k == 2 else _xstep()      # one grid step / a tenth of it (격자 단위)
			var fine := maxf(snappedf(step * 0.1, 0.01), 0.01)
			if step <= 0.011: step = 0.1                      # (1 cm / 끔: the big buttons still move 10 cm)
			var nb := func(x: float) -> String: return ("%d" % int(x)) if x >= 1.0 else String.num(x, 2).trim_prefix("0")
			_small(h, "-" + nb.call(step), func() -> void: _setv(k, snappedf(maxf(-50.0, float(o[k]) - step), 0.01)), 30)
			_small(h, "-" + nb.call(fine), func() -> void: _setv(k, snappedf(maxf(-50.0, float(o[k]) - fine), 0.01)), 36)
			var v := WorkshopScreen.label("%.2f" % float(o[k]), 14, FG); v.custom_minimum_size = Vector2(40, 0); v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.add_child(v)
			_small(h, "+" + nb.call(fine), func() -> void: _setv(k, snappedf(minf(50.0, float(o[k]) + fine), 0.01)), 36)
			_small(h, "+" + nb.call(step), func() -> void: _setv(k, snappedf(minf(50.0, float(o[k]) + step), 0.01)), 30)
		var tilts := [["회전", 4, 0.0, 360.0]]
		if MapKit.can_tilt(String(o[0])): tilts += [["앞뒤↕", 10, -90.0, 90.0], ["좌우↔", 11, -90.0, 90.0]]   # (기울기)
		for tr in tilts:                                   # -15 / -1 / value / +1 / +15
			var hr := _row(String(tr[0]))
			var k: int = tr[1]; var lo: float = tr[2]; var hi: float = tr[3]
			var cur := float(o[k]) if o.size() > k else 0.0
			var setr := func(v: float) -> void: _setv(k, fposmod(v, 360.0) if k == 4 else clampf(v, lo, hi))
			_small(hr, "-15", func() -> void: setr.call(cur - 15.0), 36); _small(hr, "-1", func() -> void: setr.call(cur - 1.0), 30)
			var rv := WorkshopScreen.label("%d°" % int(round(cur)), 15, FG); rv.custom_minimum_size = Vector2(38, 0); rv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hr.add_child(rv)
			_small(hr, "+1", func() -> void: setr.call(cur + 1.0), 30); _small(hr, "+15", func() -> void: setr.call(cur + 15.0), 36)
		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 6); _right.add_child(hb)
		var sn := WorkshopScreen.button(Lang.t("끌 때 15° 맞춤 ") + Lang.t("켬" if _snap else "끔"), _snap, 13); sn.custom_minimum_size = Vector2(130, 34); hb.add_child(sn)
		sn.pressed.connect(func() -> void: Sfx.play("ui"); _snap = not _snap; _panel_right())
		if MapKit.can_tilt(String(o[0])):
			var gb := WorkshopScreen.button("바닥에 붙이기", false, 13); gb.custom_minimum_size = Vector2(106, 34); hb.add_child(gb)
			gb.pressed.connect(func() -> void: Sfx.play("ui"); _setv(2, snappedf(-MapKit.lowest(o), 0.01)))   # lowest corner onto the ground
		var is_site := String(o[0]).begins_with("site_")
		if MapKit.is_marker(String(o[0])): _floor_row()
		if String(o[0]) == "ladder":                    # 사다리: length 1 - 10 m instead of a size %
			var hl := _row("길이")
			var L := MapKit.ladder_len(o)
			var setl := func(v: float) -> void: _setv(MapKit.LADDER_LEN, clampf(snappedf(v, 0.01), Ladder.MIN_LEN, Ladder.MAX_LEN), true)
			_small(hl, "-.5", func() -> void: setl.call(L - 0.5), 36); _small(hl, "-.1", func() -> void: setl.call(L - 0.1), 36)
			var lv := WorkshopScreen.label("%.1fm" % L, 15, FG); lv.custom_minimum_size = Vector2(46, 0); lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hl.add_child(lv)
			_small(hl, "+.1", func() -> void: setl.call(L + 0.1), 36); _small(hl, "+.5", func() -> void: setl.call(L + 0.5), 36)
			var ln := WorkshopScreen.label("오를 곳 높이에 맞춰 주세요. 위쪽 손잡이가 꺾인 쪽을\n벽·단상에 붙이면 위로 넘어갈 수 있어요", 13, MUTED)
			ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ln.custom_minimum_size = Vector2(240, 0); _right.add_child(ln)
		if String(o[0]) == "jp_move":                   # 움직이는 발판: which way, how far, how fast
			var ha := _row("방향")
			for t in [[0, "좌우"], [2, "앞뒤"], [1, "위아래"]]:
				var b := WorkshopScreen.button(t[1], JumpPiece.move_axis(o) == t[0], 13); b.custom_minimum_size = Vector2(60, 32)
				var v: int = t[0]
				b.pressed.connect(func() -> void: Sfx.play("ui"); _setv(JumpPiece.AXIS, v, true)); ha.add_child(b)
			for rw in [["거리", JumpPiece.DIST, JumpPiece.move_dist(o), 1.0, 12.0, 0.5, "%.1fm"], ["왕복", JumpPiece.PERIOD, JumpPiece.move_period(o), 1.5, 12.0, 0.5, "%.1f초"]]:
				var hr := _row(String(rw[0]))
				var k: int = rw[1]; var cur: float = rw[2]; var lo: float = rw[3]; var hi: float = rw[4]; var stp: float = rw[5]
				_small(hr, "-", func() -> void: _setv(k, clampf(cur - stp, lo, hi), true), 36)
				var lv := WorkshopScreen.label(Lang.t(String(rw[6])) % cur, 15, FG); lv.custom_minimum_size = Vector2(70, 0); lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hr.add_child(lv)
				_small(hr, "+", func() -> void: _setv(k, clampf(cur + stp, lo, hi), true), 36)
			_right.add_child(WorkshopScreen.label("빨간 선과 흐린 발판 = 가는 곳", 13, MUTED))
		var jpp: Dictionary = JumpPiece.PARAMS.get(String(o[0]), {})
		if jpp.has("choice"):                          # 톱니 · 회전 막대 · 깜빡이 · 컨베이어: a choice and a time / speed / length
			var hc := _row(String(jpp["choice"][0]).split(" ")[0])
			for t in jpp["choice"][1]:
				var b := WorkshopScreen.button(t[1], int(JumpPiece.pv(o, 8, 0)) == int(t[0]), 13); b.custom_minimum_size = Vector2(76, 32)
				var v: int = t[0]
				b.pressed.connect(func() -> void: Sfx.play("ui"); _setv(8, v, true)); hc.add_child(b)
		for key in [["time", 9], ["len", 12]]:
			if not jpp.has(key[0]): continue
			var rw: Array = jpp[key[0]]; var k: int = key[1]
			var cur := JumpPiece.pv(o, k, JumpPiece._dflt(String(o[0]), k)); var lo: float = rw[1]; var hi: float = rw[2]; var stp: float = rw[3]
			var hr := _row(String(rw[0]).split(" ")[0])
			_small(hr, "-", func() -> void: _setv(k, clampf(snappedf(cur - stp, 0.01), lo, hi), true), 36)
			var lv := WorkshopScreen.label((Lang.t(String(rw[4])) % cur) if not String(rw[4]).contains("%d") else (Lang.t(String(rw[4])) % int(cur)), 15, FG); lv.custom_minimum_size = Vector2(76, 0); lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hr.add_child(lv)
			_small(hr, "+", func() -> void: _setv(k, clampf(snappedf(cur + stp, 0.01), lo, hi), true), 36)
		if String(o[0]) == "sp_zombie":                # 좀비 출현: what comes out, how wide, from which wave
			for rw in [["나오는 것", 8, [[0, "일반" if Lang.code != "en" else "Normal"], [1, "보스도"], [2, "보스만"]], int(JumpPiece.pv(o, 8, 0))],
					["넓이", 5, [[0.5, "작게 2m"], [1.0, "보통 4m"], [2.0, "넓게 8m"]], float(o[5])],
					["시작 웨이브", 12, [[1, "1"], [2, "2"], [3, "3"], [4, "4"], [5, "5"], [7, "7"], [10, "10"]], int(JumpPiece.pv(o, 12, 1))]]:
				_right.add_child(WorkshopScreen.label(String(rw[0]), 14, MUTED))
				var hz := HBoxContainer.new(); hz.add_theme_constant_override("separation", 4); _right.add_child(hz)
				for t in rw[2]:
					var on: bool = is_equal_approx(float(t[0]), float(rw[3]))
					var b := WorkshopScreen.button(t[1], on, 13); b.custom_minimum_size = Vector2(78 if rw[2].size() <= 3 else 32, 36)
					var k: int = rw[1]; var v = t[0]
					b.pressed.connect(func() -> void: Sfx.play("ui"); _setv(k, v, true)); hz.add_child(b)
			var zn := WorkshopScreen.label("시작 웨이브를 다르게 두면 처음엔 한쪽에서, 나중엔 사방에서 몰려와요", 12, MUTED)
			zn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; zn.custom_minimum_size = Vector2(240, 0); _right.add_child(zn)
		if String(o[0]) == "zone_gate":                # 구역 바리케이드: the wave it drops at, the area's name
			_right.add_child(WorkshopScreen.label("열리는 웨이브", 14, MUTED))
			var hw := HBoxContainer.new(); hw.add_theme_constant_override("separation", 4); _right.add_child(hw)
			for w in [2, 3, 4, 5, 7, 10]:
				var b := WorkshopScreen.button(str(w), MapKit.gate_wave(o) == w, 14); b.custom_minimum_size = Vector2(36, 36)
				var v: int = w
				b.pressed.connect(func() -> void: Sfx.play("ui"); _setv(8, v, true)); hw.add_child(b)
			_right.add_child(WorkshopScreen.label("구역 이름 (열릴 때 안내)", 14, MUTED))
			var le := LineEdit.new(); le.text = MapKit.gate_name(o); le.placeholder_text = "예: 창고"; le.max_length = 12
			le.custom_minimum_size = Vector2(240, 40); le.add_theme_font_size_override("font_size", 16); _right.add_child(le)
			var gi: int = _sel
			le.text_submitted.connect(func(t: String) -> void: _sel = gi; _setv(9, t.strip_edges(), true))
			le.focus_exited.connect(func() -> void: if _sel == gi and le.text.strip_edges() != MapKit.gate_name(_d["objs"][gi]): _setv(9, le.text.strip_edges(), true))
			var gn := WorkshopScreen.label("늘리기(흰 네모)로 입구 폭에 맞추세요 · 그 구역 안 좀비 출현은 '시작 웨이브'를 같은 숫자로", 12, MUTED)
			gn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; gn.custom_minimum_size = Vector2(240, 0); _right.add_child(gn)
		if String(o[0]) == "jp_goal":                  # 골 보상: how hard the maker says it is, as far as the course backs it up
			var dif := JumpPiece.difficulty(_d["objs"])
			var want := int(JumpPiece.pv(o, 8, 0))
			_right.add_child(WorkshopScreen.label("완주 보상 등급", 15, FG))
			var hg := HBoxContainer.new(); hg.add_theme_constant_override("separation", 4); _right.add_child(hg)
			for t in JumpPiece.TIERS.size():
				var tt: Array = JumpPiece.TIERS[t]
				var b := WorkshopScreen.button("%s\n×%s" % [Lang.t(String(tt[0])), str(tt[1])], want == t, 12); b.custom_minimum_size = Vector2(58, 44)
				b.disabled = t > int(dif["max"])
				var v: int = t
				b.pressed.connect(func() -> void: Sfx.play("ui"); _setv(8, v, true)); hg.add_child(b)
			var need := ""
			if int(dif["max"]) < JumpPiece.TIERS.size() - 1: need = Lang.t(" · 다음 등급까지 %d점") % ceili(float(JumpPiece.TIERS[int(dif["max"]) + 1][2]) - float(dif["score"]))
			var dl := WorkshopScreen.label(Lang.t("코스 난이도 %d점%s\n(장애물 %d · 길이 %dm · 높이 %dm)\n장애물이 많고 길고 높을수록 높은 등급을 고를 수 있어요") % [int(dif["score"]), need, int(dif["hazard"]), int(dif["len"]), int(dif["climb"])], 12, MUTED)
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dl.custom_minimum_size = Vector2(240, 0); _right.add_child(dl)
		var hs := _row("설치 구역" if is_site else "크기")
		if String(o[0]) == "ladder" or String(o[0]).begins_with("sp_"): hs.visible = false     # (a spawn has no size)
		var hi := 2.5 if is_site else 2.0
		_small(hs, "-", func() -> void: _setv(5, maxf(0.5, snappedf(float(o[5]) - (0.125 if is_site else 0.1), 0.005))))
		var sv := WorkshopScreen.label(("%.0f×%.0fm" % [MapCustom.SITE * float(o[5]), MapCustom.SITE * float(o[5])]) if is_site else "%d%%" % int(round(float(o[5]) * 100.0)), 16, FG); sv.custom_minimum_size = Vector2(84, 0); sv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hs.add_child(sv)
		_small(hs, "+", func() -> void: _setv(5, minf(hi, snappedf(float(o[5]) + (0.125 if is_site else 0.1), 0.005))))
		if MapKit.can_stretch(String(o[0])) and MapKit.stretch_of(o) != Vector3.ONE:      # 늘리기: how much, and back to 1:1
			var S := MapKit.stretch_of(o)
			var hst := _row("늘림")
			var sl := WorkshopScreen.label(Lang.t("가로 %d%%\n높이 %d%% · 두께 %d%%") % [roundi(S.x * 100), roundi(S.y * 100), roundi(S.z * 100)], 12, FG)
			sl.custom_minimum_size = Vector2(128, 0); hst.add_child(sl)
			_small(hst, "1:1로", func() -> void: _push_undo(); o[14] = 1.0; o[15] = 1.0; o[16] = 1.0; _refresh_obj(_sel, true), 56)
		var dspec: Dictionary = MapKit.info(String(o[0])).get("door", {})
		if not dspec.is_empty():                       # 문: how far open it starts (the game opens / shuts it from there)
			var swing: bool = dspec.get("kind", "") == "swing"
			var step := 1.0 / 6.0 if swing else 0.1    # 15° / 10 %
			var rows := [["열림", 8]]
			if (dspec.get("leaves", []) as Array).size() == 2 and swing: rows = [["왼쪽 문", 8], ["오른쪽 문", 9]]
			for rw in rows:
				var k: int = rw[1]
				var cur := float(o[k]) if o.size() > k else (float(o[8]) if o.size() > 8 else 0.0)
				var hd := _row(String(rw[0]))
				_small(hd, "-", func() -> void: _setv(k, maxf(0.0, snappedf(cur - step, 0.001)), true))
				var tv := ("%d°" % int(round(cur * 90.0))) if swing else ("%d%%" % int(round(cur * 100.0)))
				var lv := WorkshopScreen.label(tv, 16, FG); lv.custom_minimum_size = Vector2(84, 0); lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hd.add_child(lv)
				_small(hd, "+", func() -> void: _setv(k, minf(1.0, snappedf(cur + step, 0.001)), true))
			var nt := {"door_wood": "총·수류탄으로 부서져요", "door_gate": "닫혀도 총알·시야는 통과", "door_auto": "다가가면 저절로 열려요", "door_shutter": "반쯤 열면 앉아서 통과"}
			if nt.has(String(o[0])): _right.add_child(WorkshopScreen.label(nt[String(o[0])], 13, MUTED))
		if not MapKit.is_marker(String(o[0])):
			_right.add_child(WorkshopScreen.label("색  (첫 칸 = 원래 색)", 14, MUTED))
			var g := GridContainer.new(); g.columns = 5; g.add_theme_constant_override("h_separation", 6); g.add_theme_constant_override("v_separation", 6)
			_right.add_child(g)
			for h2 in COLS:
				var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(42, 32)
				var on: bool = String(o[6]) == h2
				var c := Color.from_string(h2, Color(0.2, 0.2, 0.2)) if h2 != "" else Color(0.2, 0.22, 0.25)
				for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, WorkshopScreen.sb(c, FG if on else Color(0, 0, 0, 0.4), 3 if on else 1, 6))
				if h2 == "": b.text = "원래"; b.add_theme_font_size_override("font_size", 12)
				var hv: String = h2
				b.pressed.connect(func() -> void: Sfx.play("ui"); _setv(6, hv, true))
				g.add_child(b)
			var pl := WorkshopScreen.label("성질 · 철망: 사람만 막고 총알은 통과", 14, MUTED); _right.add_child(pl)
			var hp := HBoxContainer.new(); hp.add_theme_constant_override("separation", 6); _right.add_child(hp)
			if String(o[0]) == "ladder": pl.visible = false; hp.visible = false
			for t in [[1, "단단함"], [2, "철망"], [0, "장식만"]]:
				var on: bool = int(o[7]) == t[0]
				var b := WorkshopScreen.button(t[1], on, 13); b.custom_minimum_size = Vector2(76, 36)
				var val: int = t[0]
				b.pressed.connect(func() -> void: Sfx.play("ui"); _setv(7, val, true))
				hp.add_child(b)
		else:
			var note := WorkshopScreen.label("폭탄은 이 사각형 안에서 설치돼요.\n4~20m · 회전한 방향 그대로" if is_site else "게임용 표시 · 경기에서는 안 보여요", 13, MUTED)
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; note.custom_minimum_size = Vector2(240, 0); _right.add_child(note)
			var dl := WorkshopScreen.button("이 표시 삭제", false, 15); dl.custom_minimum_size = Vector2(244, 42); _right.add_child(dl)
			dl.add_theme_color_override("font_color", BAD)
			dl.pressed.connect(func() -> void: Sfx.play("ui"); _del(); _hint_text())
			var dn := WorkshopScreen.button("선택 해제", false, 14); dn.custom_minimum_size = Vector2(244, 36); _right.add_child(dn)
			dn.pressed.connect(func() -> void: Sfx.play("ui"); _sel = -1; _update_sel())
		return
	# nothing selected: the map itself
	if markers_only:                                  # 스폰·폭탄 구역만 정하는 화면: modes + check
		_right.add_child(WorkshopScreen.label("스폰·폭탄 구역 정하기", 18, FG))
		var n := WorkshopScreen.label("맵은 불러온 그대로예요.\n왼쪽 카드를 고르고 맵을 탭해서 놓아요.", 13, MUTED); _right.add_child(n)
		_floor_row()
		_modes_block()
		_marker_list()
		var ck2 := WorkshopScreen.button("점검 · 봇 길찾기", false, 15); ck2.custom_minimum_size = Vector2(244, 40); _right.add_child(ck2)
		ck2.pressed.connect(func() -> void: Sfx.play("ui"); _full_check())
		_check_lbl = WorkshopScreen.label("", 13, MUTED); _check_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_check_lbl.custom_minimum_size = Vector2(244, 0); _right.add_child(_check_lbl)
		return
	_right.add_child(WorkshopScreen.label("맵 설정", 18, FG))
	var D := MapGround.dims(_d)
	for a in [["가로", "w", D.x], ["세로", "h", D.y]]:            # 30 - 120 m in 10 m steps
		var hz := _row(String(a[0]))
		var key: String = a[1]; var cur: int = a[2]
		_small(hz, "-", func() -> void: _ground_set(key, maxi(MapGround.MIN, cur - 10)))
		var v := WorkshopScreen.label("%d m" % cur, 16, FG); v.custom_minimum_size = Vector2(84, 0); v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hz.add_child(v)
		_small(hz, "+", func() -> void: _ground_set(key, mini(MapGround.MAX, cur + 10)))
	_right.add_child(WorkshopScreen.label("모양", 14, MUTED))
	var gs := GridContainer.new(); gs.columns = 3; gs.add_theme_constant_override("h_separation", 5); gs.add_theme_constant_override("v_separation", 5); _right.add_child(gs)
	for sh in MapGround.SHAPES:
		var b := WorkshopScreen.button(sh[1], String(_d.get("shape", "rect")) == sh[0], 14); b.custom_minimum_size = Vector2(76, 34)
		var sv: String = sh[0]
		b.pressed.connect(func() -> void:
			Sfx.play("ui")
			if sv == "draw" and String(_d.get("shape", "rect")) != "draw":
				_d["cells"] = MapGround.encode(MapGround.cells_from(_d.duplicate(), _d))     # start from the ground as it is
				_view("top")
			_ground_set("shape", sv))
		gs.add_child(b)
	var rb := WorkshopScreen.button("↻ %d°" % int(_d.get("rot", 0)), false, 14); rb.custom_minimum_size = Vector2(76, 34)   # 모양 회전
	rb.disabled = String(_d.get("shape", "rect")) in ["rect", "round", "draw"]          # (those look the same turned)
	rb.pressed.connect(func() -> void: Sfx.play("ui"); _ground_set("rot", (int(_d.get("rot", 0)) + 90) % 360))
	gs.add_child(rb)
	if String(_d.get("shape", "rect")) == "draw":
		var dt := WorkshopScreen.label("손가락·S펜으로 칠하기 (두 손가락: 화면 이동)", 13, ACCENT); _right.add_child(dt)
		var gd := GridContainer.new(); gd.columns = 3; gd.add_theme_constant_override("h_separation", 5); gd.add_theme_constant_override("v_separation", 5); _right.add_child(gd)
		for t in [["add", "칠하기"], ["erase", "지우기"], ["off", "그리기 끔"]]:
			var b := WorkshopScreen.button(t[1], _paint == t[0], 14); b.custom_minimum_size = Vector2(76, 34)
			var tv: String = t[0]
			b.pressed.connect(func() -> void: Sfx.play("ui"); _paint = tv; _panel_right())
			gd.add_child(b)
		for bsz in [[1, "붓 2m"], [3, "붓 6m"], [5, "붓 10m"]]:
			var b := WorkshopScreen.button(bsz[1], _brush == bsz[0], 14); b.custom_minimum_size = Vector2(76, 34)
			var bv: int = bsz[0]
			b.pressed.connect(func() -> void: Sfx.play("ui"); _brush = bv; _panel_right())
			gd.add_child(b)
		var fa := WorkshopScreen.button("모두 채우기", false, 13); fa.custom_minimum_size = Vector2(76, 34); gd.add_child(fa)
		fa.pressed.connect(func() -> void: Sfx.play("ui"); _fill_cells(1))
		var fe := WorkshopScreen.button("모두 지우기", false, 13); fe.custom_minimum_size = Vector2(76, 34); gd.add_child(fe)
		fe.pressed.connect(func() -> void: Sfx.play("ui"); _fill_cells(0))
	_right.add_child(WorkshopScreen.label("바닥", 14, MUTED))
	var gf := GridContainer.new(); gf.columns = 3; gf.add_theme_constant_override("h_separation", 5); gf.add_theme_constant_override("v_separation", 5); _right.add_child(gf)
	for k in MapGround.FLOORS:
		var on: bool = String(_d.get("floor", "conc")) == k
		var c: Color = MapGround.FLOORS[k][1]
		var b := Button.new(); b.text = MapGround.FLOORS[k][0]; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(76, 34)
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(0.05, 0.05, 0.06) if c.get_luminance() > 0.45 else FG)
		for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, WorkshopScreen.sb(c, ACCENT if on else Color(0, 0, 0, 0.4), 3 if on else 1, 8))
		var fk: String = k
		b.pressed.connect(func() -> void: Sfx.play("ui"); _ground_set("floor", fk))
		gf.add_child(b)
	_right.add_child(WorkshopScreen.label("시간  (밤: 가로등·불·간판이 켜져요)", 14, MUTED))
	var ht := HBoxContainer.new(); ht.add_theme_constant_override("separation", 4); _right.add_child(ht)
	for t in MapCustom.THEMES:
		var b := WorkshopScreen.button(t[1], String(_d["theme"]) == t[0], 13 if Lang.code != "en" else 11); b.custom_minimum_size = Vector2(46, 34)
		var tv: String = t[0]
		b.pressed.connect(func() -> void:
			Sfx.play("ui"); var was_night := String(_d["theme"]) == "night"; _d["theme"] = tv
			if was_night != (tv == "night"): _rebuild()                 # lights on / off
			_panel_right())
		ht.add_child(b)
	_right.add_child(WorkshopScreen.label(Lang.t("오브젝트 %d / %d") % [_d["objs"].size(), MapKit.MAX_OBJS], 14, MUTED))
	var off := 0
	for o in _d["objs"]: if not MapGround.inside(_d, float(o[1]), float(o[3])): off += 1
	if off > 0:                                      # left on the part of the ground a new shape cut away
		var wl := WorkshopScreen.label(Lang.t("! 땅 밖에 있는 오브젝트 %d개 · 안으로 옮겨 주세요") % off, 13, BAD)
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; wl.custom_minimum_size = Vector2(240, 0); _right.add_child(wl)
	_modes_block()
	var ck := WorkshopScreen.button("점검 · 봇 길찾기", false, 15); ck.custom_minimum_size = Vector2(244, 40); _right.add_child(ck)
	ck.pressed.connect(func() -> void: Sfx.play("ui"); _full_check())
	_check_lbl = WorkshopScreen.label("", 13, MUTED); _check_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_check_lbl.custom_minimum_size = Vector2(244, 0); _right.add_child(_check_lbl)

## every spawn / site with its height: tap = select it (camera goes there), ✕ = delete (stray ones are easy to find)
func _marker_list() -> void:
	var rows := []
	for i in _d["objs"].size():
		if MapKit.is_marker(String(_d["objs"][i][0])): rows.append(i)
	if rows.is_empty(): return
	_right.add_child(WorkshopScreen.label(Lang.t("놓은 표시 %d개 (높이)") % rows.size(), 15, FG))
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(244, mini(rows.size(), 5) * 34); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; _right.add_child(sc)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 2); sc.add_child(vb)
	for i in rows:
		var o: Array = _d["objs"][i]
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 4); vb.add_child(h)
		var col: Color = MapKit.MARKERS[String(o[0])]["col"]
		var b := WorkshopScreen.button("%s · %.1fm" % [Lang.t(String(MapKit.info(String(o[0]))["name"])), float(o[2])], false, 13); b.custom_minimum_size = Vector2(196, 30)
		b.add_theme_color_override("font_color", col); h.add_child(b)
		var idx: int = i
		b.pressed.connect(func() -> void:
			Sfx.play("ui"); _sel = idx; _target = Vector3(float(_d["objs"][idx][1]), float(_d["objs"][idx][2]), float(_d["objs"][idx][3])); _place_cam(); _update_sel())
		var x := WorkshopScreen.button("✕", false, 14); x.custom_minimum_size = Vector2(40, 30); x.add_theme_color_override("font_color", BAD); h.add_child(x)
		x.pressed.connect(func() -> void: Sfx.play("ui"); _sel = idx; _del())

func _modes_block() -> void:
	_right.add_child(WorkshopScreen.label("쓸 수 있는 모드", 16, FG))
	for m in _mode_lines():
		_right.add_child(WorkshopScreen.label(("✓ " if m[1] else "✕ ") + Lang.t(String(m[0])), 15, OK if m[1] else BAD))
		var sub := WorkshopScreen.label("   " + String(m[2]), 13, MUTED); _right.add_child(sub)
	# weapon rule: what everyone may carry in 데스매치 / 팀전 / 폭파 on this map (saved in the map and its share code)
	_right.add_child(WorkshopScreen.label("무기 규칙  (데스매치·팀전·폭파)", 16, FG))
	var hr := HBoxContainer.new(); hr.add_theme_constant_override("separation", 4); _right.add_child(hr)
	var cur := String(_d.get("rule", ""))
	for r in Controls.RULES:
		var b := WorkshopScreen.button(r[1], cur == r[0], 14); b.custom_minimum_size = Vector2(78, 36)
		var rv: String = r[0]
		b.pressed.connect(func() -> void:
			Sfx.play("ui")
			if rv == "": _d.erase("rule")
			else: _d["rule"] = rv
			_panel_right())
		hr.add_child(b)
	var rt := {"": "모든 무기 · 수류탄 사용", "sniper": "저격총 + 근접무기(대검·마체테)만 · 수류탄 없음", "melee": "근접무기(대검·마체테)만 · 수류탄 없음"}
	var rl := WorkshopScreen.label("   " + Lang.t(String(rt.get(cur, ""))), 13, ACCENT if cur != "" else MUTED)
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; rl.custom_minimum_size = Vector2(240, 0); _right.add_child(rl)

func _hint_text() -> void:
	if not is_instance_valid(_hint): return
	if _arm.begins_with("@"):
		_hint.text = Lang.t("%s 놓을 곳을 맵에서 탭하세요 · 가운데가 그 자리에 와요\n같은 버튼·카드를 한 번 더 누르면 취소") % (Lang.t("붙여넣기 %d개") % clip.size() if _arm == "@paste" else Lang.t("템플릿 '%s'") % String(tpls()[int(_arm.substr(5))]["n"]) if int(_arm.substr(5)) < tpls().size() else Lang.t("템플릿"))
		_hint.add_theme_color_override("font_color", ACCENT)
	elif _arm != "":
		_hint.text = Lang.t("'%s' 놓을 곳을 맵에서 탭하세요 · 탭할 때마다 하나씩 (다른 발판 위에도)\n같은 카드를 한 번 더 누르면 그만 놓기 · 높이는 선택해서 올리기" if _taps(_arm) else "'%s' 놓을 곳을 맵에서 탭하세요 (지붕·2층·언덕 위도 돼요)\n같은 카드를 한 번 더 누르면 그만 놓기 · 놓은 것은 끌어서 옮기기") % Lang.t(String(MapKit.info(_arm).get("name", "")))
		_hint.add_theme_color_override("font_color", ACCENT)
	else:
		_hint.text = (Lang.t("왼쪽에서 스폰·폭탄 구역을 고르고 맵을 탭해서 놓아요\n") if markers_only else "") + Lang.t("한 손가락: 화면 회전 · 두 손가락: 이동 / 확대·축소\n탭 = 선택 · 화살표·고리·흰 사각을 끌어 옮기기·돌리기·크기")
		_hint.add_theme_color_override("font_color", FG)

## each mode: ok, or what is missing
func _mode_lines() -> Array:
	var c := MapCustom.counts(_d)
	var sp: int = c["sp_red"] + c["sp_blue"] + c["sp_ffa"]
	var team := []
	if c["sp_red"] == 0: team.append(Lang.t("레드 스폰 없음"))
	if c["sp_blue"] == 0: team.append(Lang.t("블루 스폰 없음"))
	var bomb := team.duplicate()
	if c["site_a"] == 0: bomb.append(Lang.t("A 사이트 없음"))
	if c["site_b"] == 0: bomb.append(Lang.t("B 사이트 없음"))
	var jump := []
	if c["jp_start"] == 0: jump.append(Lang.t("시작 없음"))
	if c["jp_goal"] == 0: jump.append(Lang.t("골 없음"))
	var zom := []
	if c["sp_zombie"] == 0: zom.append(Lang.t("좀비 출현 없음"))
	if c["sp_survivor"] == 0: zom.append(Lang.t("생존자 시작 없음"))
	var boss := 0
	for o in _d["objs"]: if String(o[0]) == "sp_zombie" and int(JumpPiece.pv(o, 8, 0)) >= 1: boss += 1
	return [["데스매치", sp >= 2, Lang.t("스폰 %d곳") % sp if sp >= 2 else Lang.t("스폰 2곳 이상 필요 (지금 %d)") % sp],
		["좀비 서바이벌", zom.is_empty(), (Lang.t("좀비 출현 %d곳%s · 생존자 시작 %d곳") % [c["sp_zombie"], (Lang.t(" (보스 %d)") % boss) if boss > 0 else "", c["sp_survivor"]]) if zom.is_empty() else " · ".join(zom)],
		["점프맵", jump.is_empty(), (Lang.t("체크포인트 %d개") % c["jp_check"]) if jump.is_empty() else " · ".join(jump)],
		["팀 데스매치", team.is_empty(), Lang.t("레드 %d · 블루 %d") % [c["sp_red"], c["sp_blue"]] if team.is_empty() else " · ".join(team)],
		["폭파미션", bomb.is_empty(), Lang.t("A·B 사이트 있음") if bomb.is_empty() else " · ".join(bomb)]]

func _full_check() -> void:
	check()
	if is_instance_valid(_check_lbl): _check_lbl.text += Lang.t("\n● 스폰 세워보기 중…")
	var bad := await stand_check()
	if not is_instance_valid(_check_lbl): return
	_check_lbl.text = _check_lbl.text.replace(Lang.t("\n● 스폰 세워보기 중…"), "")
	if bad.is_empty():
		_check_lbl.text += Lang.t("\n● 모든 스폰에 캐릭터가 제대로 서요")
	else:
		_check_lbl.text += Lang.t("\n● 스폰 문제 %d곳:\n  ") % bad.size() + "\n  ".join(bad.map(func(x): return x[1]).slice(0, 5))
		_check_lbl.add_theme_color_override("font_color", BAD)

## 스폰 세워보기: a soldier-sized body is dropped at every spawn exactly as a match does (1 m above the marker) and
## left to physics for a second; one that does not end up standing on the marker's floor (pushed up out of a wall
## or slab, fallen through, landed on something else) is listed with where it ended
func stand_check() -> Array:
	var bad := []
	var bodies := []
	for i in _d["objs"].size():
		var o: Array = _d["objs"][i]
		if not String(o[0]).begins_with("sp_"): continue
		var b := CharacterBody3D.new(); b.collision_layer = 0; b.collision_mask = 3
		var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.4 * Soldier.WORLD; cap.height = 2.15 * Soldier.WORLD
		cs.shape = cap; cs.position = Vector3(0, 1.075 * Soldier.WORLD, 0); b.add_child(cs)
		_world.add_child(b); b.global_position = Vector3(float(o[1]), float(o[2]) + 1.0, float(o[3]))
		bodies.append([b, i])
	for f in 75:
		await get_tree().physics_frame
		for e in bodies:
			var b: CharacterBody3D = e[0]
			if not b.is_on_floor(): b.velocity.y -= 22.0 / 60.0
			else: b.velocity.y = 0.0
			b.move_and_slide()
	for e in bodies:
		var b: CharacterBody3D = e[0]; var o: Array = _d["objs"][e[1]]
		var y := b.global_position.y; var want := float(o[2])
		if absf(y - want) > 0.6 or not b.is_on_floor():
			var why := Lang.t("위로 밀려남 (벽·바닥 안에 놓였어요)" if y > want + 0.6 else ("아래로 떨어짐 (바닥이 없어요)" if y < want - 0.6 else "바닥에 못 섬"))
			bad.append([e[1], "%s %.1fm → %.1fm %s" % [Lang.t(String(MapKit.info(String(o[0]))["name"])), want, y, why]])
		b.queue_free()
	return bad

## bake the navmesh exactly like the game (from solid colliders) and walk between every spawn / site
func check() -> Dictionary:
	var pts := []
	for o in _d["objs"]:                             # (좀비 출현 / 생존자 시작: their own check below, wave by wave)
		if MapKit.is_marker(String(o[0])) and not String(o[0]) in ["sp_zombie", "sp_survivor"]: pts.append([Lang.t(String(MapKit.info(String(o[0]))["name"])), Vector3(float(o[1]), float(o[2]), float(o[3]))])
	var zmap: bool = MapCustom.counts(_d)["sp_zombie"] > 0
	if pts.size() < 2 and not zmap:
		if is_instance_valid(_check_lbl): _check_lbl.text = "스폰을 2곳 이상 놓으면 점검할 수 있어요"
		return {"ok": false, "bad": []}
	var nm := NavigationMesh.new()
	# (the same numbers as the match bakes with: MapDowntown._bake_colliders - a step it lets bots up, this lets too)
	nm.cell_size = 0.25; nm.cell_height = 0.25; nm.agent_radius = 0.5; nm.agent_height = 1.8; nm.agent_max_climb = 0.25; nm.agent_max_slope = 40.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	_objs_root.navigation_mesh = nm
	_objs_root.bake_navigation_mesh(false)
	var map := _objs_root.get_navigation_map()
	NavigationServer3D.map_force_update(map)
	if pts.size() > 0:
		show_nav(map, pts.map(func(x): return x[1]))
		# a roof over the spawns hides the colours: look at the spawns' floor (the roof turns see-through)
		if _cap == INF and markers_only:
			if _floors.is_empty(): _floors = _find_floors()
			var hi := -INF
			for x in pts: hi = maxf(hi, (x[1] as Vector3).y)
			var fl := INF
			for f in _floors: if float(f[0]) <= hi + 0.5: fl = float(f[0])
			if fl != INF and _floors.size() >= 2 and fl < float(_floors[-1][0]): _set_cap(fl + 1.2)
	var bad := []
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			var a: Vector3 = NavigationServer3D.map_get_closest_point(map, pts[i][1])
			var b: Vector3 = pts[j][1]
			var path := NavigationServer3D.map_get_path(map, a, b, true)
			if path.is_empty() or Vector2(path[path.size() - 1].x - b.x, path[path.size() - 1].z - b.z).length() > 1.5 or a.distance_to(pts[i][1]) > 1.5:
				bad.append("%s ↔ %s" % [pts[i][0], pts[j][0]])
	var zbad := zombie_paths(map)
	if not zbad.is_empty():
		if is_instance_valid(_check_lbl):
			_check_lbl.text = Lang.t("● 좀비가 못 오는 출현 %d곳: %s\n  계단·경사로·사다리로 잇거나, 막은 바리케이드가 더 늦게 열리면 출현의 '시작 웨이브'를 맞춰 주세요") % [zbad.size(), ", ".join(zbad.slice(0, 3))]
			_check_lbl.add_theme_color_override("font_color", BAD)
		return {"ok": false, "bad": bad + zbad}
	if is_instance_valid(_check_lbl):
		if bad.is_empty():
			_check_lbl.text = (Lang.t("● 모든 스폰·사이트가 서로 이어져요 (봇이 다닐 수 있어요)") if pts.size() >= 2 else "") + (Lang.t("\n● 좀비 출현 모두 생존자 시작까지 걸어올 수 있어요") if MapCustom.counts(_d)["sp_zombie"] > 0 else "")
			_check_lbl.add_theme_color_override("font_color", OK)
		else:
			_check_lbl.text = Lang.t("● 길이 막힘: ") + ", ".join(bad.slice(0, 4)) + ("…" if bad.size() > 4 else "") + Lang.t("\n  벽 사이를 1m 이상 띄우거나 경사로를 놓아 주세요")
			_check_lbl.add_theme_color_override("font_color", BAD)
		if nav_area > 0.0:
			_check_lbl.text += Lang.t("\n● 맵 위 색 (봇이 보는 길): 초록 = 스폰에서 걸어갈 수 있는 바닥 (%d m²), 주황 = 끊겨서 못 가는 곳 (%d m² · 상자 위, 다른 높이 마당 등), 색 없음 = 못 디디는 곳 (좁은 틈·높은 턱). 층 고르기로 위층도 볼 수 있어요. 맵을 고치면 색이 지워져요") % [roundi(nav_joined), roundi(nav_area - nav_joined)]
	return {"ok": bad.is_empty(), "bad": bad}

## 길 보기: the navmesh the bots walk on, laid over the map - green where it joins a spawn, orange where it is
## a cut-off piece (a shelf top, a floor the stairs do not reach); no colour = bots never go there
var _nav_view: MeshInstance3D
var _nav_polys := []                                 # [centre height, joined, corner points] - redrawn per 층 고르기
var nav_joined := 0.0                                # (floor area joined to a spawn / all of it under the chosen floor: label + tests)
var nav_area := 0.0
func show_nav(map: RID, spawns: Array) -> void:
	hide_nav()
	var nm := _objs_root.navigation_mesh
	if nm == null or nm.get_polygon_count() == 0: return
	var xf := _objs_root.global_transform
	var vs := nm.get_vertices()
	var starts := []
	for p in spawns: starts.append(NavigationServer3D.map_get_closest_point(map, p))
	for i in nm.get_polygon_count():
		var poly := nm.get_polygon(i)
		var cs := PackedVector3Array()
		var cen := Vector3.ZERO
		for k in poly: cs.append(xf * vs[k]); cen += xf * vs[k]
		cen /= float(poly.size())
		var c := NavigationServer3D.map_get_closest_point(map, cen)
		var ok := false
		for a in starts:
			var path := NavigationServer3D.map_get_path(map, a, c, true)
			if path.size() > 0 and path[path.size() - 1].distance_to(c) < 0.6: ok = true; break
		_nav_polys.append([cen.y, ok, cs])
	_draw_nav()

## the colours for what is at or under the chosen floor (모든 층: a roof's colour would hide the floor under it,
## so then only what stands no higher than the highest spawn + a storey)
func _draw_nav() -> void:
	if is_instance_valid(_nav_view): _nav_view.queue_free()
	_nav_view = null
	if _nav_polys.is_empty(): return
	var top := _cap
	if top == INF:
		top = -INF
		for o in _d["objs"]: if MapKit.is_marker(String(o[0])): top = maxf(top, float(o[2]) + 2.5)
		if top == -INF: top = INF
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	nav_joined = 0.0; nav_area = 0.0
	var n := 0
	for e in _nav_polys:
		if float(e[0]) > top: continue
		var cs: PackedVector3Array = e[2]
		var area := 0.0
		for k in range(1, cs.size() - 1): area += (cs[k] - cs[0]).cross(cs[k + 1] - cs[0]).length() * 0.5
		nav_area += area
		if e[1]: nav_joined += area
		st.set_color(Color(0.2, 0.95, 0.35, 0.45) if e[1] else Color(1.0, 0.5, 0.1, 0.65))
		for k in range(1, cs.size() - 1):
			for q in [cs[0], cs[k + 1], cs[k]]: st.add_vertex(q + Vector3(0, 0.06, 0))
		n += 1
	if n == 0: return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 1; mat.no_depth_test = true     # (seen through roofs / walls - an imported model's ceiling sheet too: only the chosen floor and below are drawn)
	_nav_view = MeshInstance3D.new(); _nav_view.mesh = st.commit(); _nav_view.material_override = mat
	_nav_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(_nav_view)

func hide_nav() -> void:
	if is_instance_valid(_nav_view): _nav_view.queue_free()
	_nav_view = null; _nav_polys.clear()

## 좀비 길 확인: every 좀비 출현 must reach a 생존자 시작 on foot (stairs, ramps, ladders count) by the wave it starts -
## the 구역 바리케이드 opening by then are taken away for that test, the later ones stay shut
func zombie_paths(map: RID) -> Array:
	var zs := []; var ss := []; var gates := []
	for i in (_d["objs"] as Array).size():
		var o: Array = _d["objs"][i]
		if String(o[0]) == "sp_zombie": zs.append([i, Vector3(float(o[1]), float(o[2]), float(o[3])), int(JumpPiece.pv(o, 12, 1))])
		elif String(o[0]) == "sp_survivor": ss.append(Vector3(float(o[1]), float(o[2]), float(o[3])))
		elif String(o[0]) == "zone_gate": gates.append([i, MapKit.gate_wave(o)])
	var out := []
	if ss.is_empty(): return out
	var by_wave := {}
	for z in zs: by_wave[int(z[2])] = by_wave.get(int(z[2]), []) + [z]
	for w in by_wave:
		var took := []
		for g in gates:                                # open by wave w: off the map for this bake
			if int(g[1]) <= int(w) and _nodes[g[0]].get_parent() == _objs_root: _objs_root.remove_child(_nodes[g[0]]); took.append(_nodes[g[0]])
		if not took.is_empty() or by_wave.size() > 1 or not gates.is_empty():
			_objs_root.bake_navigation_mesh(false); NavigationServer3D.map_force_update(map)
		for z in by_wave[w]:
			var ok := false
			var a := NavigationServer3D.map_get_closest_point(map, z[1])
			for b in ss:
				var path := NavigationServer3D.map_get_path(map, a, b, true)
				if not path.is_empty() and Vector2(path[path.size() - 1].x - b.x, path[path.size() - 1].z - b.z).length() < 1.5 and absf(path[path.size() - 1].y - b.y) < 1.0 and a.distance_to(z[1]) < 1.5: ok = true; break
			if not ok: out.append(Lang.t("좀비 출현 #%d (%.0f, %.0f · 웨이브 %d부터)") % [zs.find(z) + 1, (z[1] as Vector3).x, (z[1] as Vector3).z, int(w)])
		for n in took: _objs_root.add_child(n)
	if not gates.is_empty(): _objs_root.bake_navigation_mesh(false); NavigationServer3D.map_force_update(map)
	return out

func _save() -> String:
	var mm := {}                                      # the 내 모델 it uses travel with it (size, name): grey boxes elsewhere
	for mid in ModelLib.used_by(_d): mm[mid] = MapKit.info(mid)
	if mm.is_empty(): _d.erase("models")
	else: _d["models"] = mm
	ws_id = Workshop.save_item("map", _name.text, _d.duplicate(true), ws_id)
	return ws_id

## play test; the menu brings the editor back. 걸어보기 (bots 0): any map, alone (at a spawn / 생존자 시작 / 점프맵 시작,
## else open ground). 바로 플레이: the mode the map's markers make - deathmatch with bots, else its 좀비 서바이벌 / 점프맵
func _play(bots: int) -> void:
	var md := MapCustom.modes(_d)
	var scene := "res://Deathmatch.tscn"
	if bots != 0 and not md["dm"]:
		if md.get("zombie", false): scene = "res://Main.tscn"
		elif md["jump"]: scene = "res://JumpMap.tscn"
		else:
			WorkshopScreen.toast(self, "봇과 시험하려면 스폰 2곳 (레드·블루·개인전) 또는 좀비 출현+생존자 시작이 필요해요 · 혼자 둘러보기는 '걸어보기'"); return
	_save()
	test_id = ws_id; test_bots = bots
	Controls.reset()
	Controls.sel_map = ws_id
	if scene == "res://Main.tscn": Controls.wave_mode = 5
	get_tree().change_scene_to_file(scene)

## map settings that change the ground: size / shape / floor (objects that end up off the ground stay where they are)
func _ground_set(key: String, v) -> void:
	_push_undo()
	var before := _d.duplicate()
	_d[key] = v
	if key in ["w", "h"] and String(_d.get("shape", "rect")) == "draw":     # keep the painting, on the new grid
		_d["w"] = MapGround.dims(_d).x; _d["h"] = MapGround.dims(_d).y
		_d["cells"] = MapGround.encode(MapGround.cells_from(before, _d))
	if key in ["w", "h"]:
		var D := MapGround.dims(_d)
		_d["w"] = D.x; _d["h"] = D.y; _d["size"] = maxi(D.x, D.y)
	_make_ground(); _update_sel(); _place_cam(); _panel_right()

# ---------------------------------------------------------------- 직접 그리기
func _paint_at(p: Vector2) -> void:
	var h = _ground_hit(p, 0.0)
	if h == null: return
	var g := MapGround.grid(_d); var D := MapGround.dims(_d)
	var ci := int(floor(((h as Vector3).x + D.x * 0.5) / MapGround.CELL)); var cj := int(floor(((h as Vector3).z + D.y * 0.5) / MapGround.CELL))
	var r := _brush / 2
	var v := 1 if _paint == "add" else 0
	var changed := false
	for j in range(cj - r, cj + r + 1):
		for i in range(ci - r, ci + r + 1):
			if i < 0 or j < 0 or i >= g.x or j >= g.y: continue
			if _cells[j * g.x + i] != v: _cells[j * g.x + i] = v; changed = true
	if changed:
		_d["cells"] = MapGround.encode(_cells)
		if Time.get_ticks_msec() - _paint_t > 90.0: _paint_t = Time.get_ticks_msec(); _make_ground()   # (redraw ~10x a second while the finger moves)

func _paint_flush() -> void:
	if not _cells.is_empty(): _d["cells"] = MapGround.encode(_cells)
	_cells = PackedByteArray()
	_make_ground(); _panel_right()

func _fill_cells(v: int) -> void:
	_push_undo()
	var g := MapGround.grid(_d); var c := PackedByteArray(); c.resize(g.x * g.y); c.fill(v)
	_d["cells"] = MapGround.encode(c)
	_make_ground(); _panel_right()

# ---------------------------------------------------------------- 여러 개 선택 · 복사 / 붙여넣기 · 템플릿 · 겹침 · 숨기기 · 보기 방식
var _multi := false                 # 여러 개 선택: each tap adds / removes a piece
var _grp: Array = []                # the selected pieces (indices) while _multi; _sel is the last one tapped
var _grp0: Array = []               # [index, copy of the piece] at the start of a drag
var _grp_boxes: Array = []
var _gz_piv := Vector3.ZERO         # where the ring turns round (one piece: itself, a set: its middle)
static var clip: Array = []         # 복사: the pieces, placed round their middle (kept while the game runs: other maps too)
var _vmode := "normal"              # 보기: normal / xray (투시) / line (선만)
var _ovl: Array = []                # overlapping pairs [i, j]
var _ovl_sig := 0
var _ovl_i := 0
var _ovl_boxes: Array = []
var _ovl_btn: Button
var _paste_btn: Button
var _multi_btn: Button
var _hid_btn: Button
var _vm_btns := {}
var _tpl_del := false               # 템플릿 칸: 지우기 mode (a tap removes the template)
static var _tpl_tex := {}           # template thumbnails (by its JSON)

func _group() -> bool:
	return _multi and _grp.size() >= 2

## the pieces an action works on: the set, or the one selected
func _members() -> Array:
	if _group(): return _grp.duplicate()
	return [_sel] if _sel >= 0 else []

## a node for a piece: made, in the world, drawn the way 보기 says
func _mk(o: Array) -> Node3D:
	var n := MapKit.make(o, true); _objs_root.add_child(n)
	_style_node(n)
	return n

func _tap_select(p: Vector2) -> void:
	var hs := _picks(p)
	var pk := int(hs[0][1]) if hs.size() else -1
	if not _multi and hs.size() > 1 and pk == _sel:     # the same spot again: the next one behind it
		pk = int(hs[1][1])
	if _multi:
		if pk < 0: return
		if _grp.is_empty() and _sel >= 0: _grp.append(_sel)
		if pk in _grp:
			_grp.erase(pk); _sel = int(_grp.back()) if _grp.size() else -1
		else:
			_grp.append(pk); _sel = pk
	else:
		_sel = pk
	_update_sel()

func _set_multi(on: bool) -> void:
	_multi = on
	_grp = [_sel] if on and _sel >= 0 else []
	if _multi_btn: _style_on(_multi_btn, on)
	_update_sel()

## the box round every piece of the set
func _grp_aabb() -> AABB:
	var bb := AABB(); var first := true
	for i in _grp:
		var ob := _obb(i); var c: Vector3 = ob[0]; var b: Basis = ob[1]; var h: Vector3 = ob[2]
		var e := Vector3(absf(b.x.x) * h.x + absf(b.y.x) * h.y + absf(b.z.x) * h.z, absf(b.x.y) * h.x + absf(b.y.y) * h.y + absf(b.z.y) * h.z, absf(b.x.z) * h.x + absf(b.y.z) * h.y + absf(b.z.z) * h.z)
		var a := AABB(c - e, e * 2.0)
		bb = a if first else bb.merge(a); first = false
	return bb

func _grp_snap() -> void:
	_grp0 = []
	for i in _members(): _grp0.append([i, (_d["objs"][i] as Array).duplicate()])

## move the set by dv from where it was when the finger went down (skip: the piece already moved)
func _grp_shift(dv: Vector3, skip := -1) -> void:
	for e in _grp0:
		var i: int = e[0]; var o0: Array = e[1]; var o: Array = _d["objs"][i]
		if i != skip:
			o[1] = snappedf(float(o0[1]) + dv.x, 0.01); o[2] = snappedf(float(o0[2]) + dv.y, 0.01); o[3] = snappedf(float(o0[3]) + dv.z, 0.01)
		_refresh_obj_quiet(i)
	_update_sel()

## turn the set round its middle by deg (degrees, like a piece's own yaw)
func _grp_turn(deg: float) -> void:
	var t := deg_to_rad(deg)
	for e in _grp0:
		var i: int = e[0]; var o0: Array = e[1]; var o: Array = _d["objs"][i]
		var x := float(o0[1]) - _gz_piv.x; var z := float(o0[3]) - _gz_piv.z
		o[1] = snappedf(_gz_piv.x + x * cos(t) + z * sin(t), 0.01); o[3] = snappedf(_gz_piv.z - x * sin(t) + z * cos(t), 0.01)
		o[4] = fposmod(float(o0[4]) + deg, 360.0)
		_refresh_obj_quiet(i)
	_update_sel()

func _refresh_obj_quiet(i: int) -> void:
	var o: Array = _d["objs"][i]; var n: Node3D = _nodes[i]
	n.position = Vector3(float(o[1]), float(o[2]), float(o[3])); n.rotation_degrees = Vector3(float(o[10]) if o.size() > 10 else 0.0, float(o[4]), float(o[11]) if o.size() > 11 else 0.0)

func _grp_draw() -> void:
	for b in _grp_boxes: if is_instance_valid(b): b.queue_free()
	_grp_boxes = []
	if not _group(): return
	for i in _grp:
		if i == _sel or i >= _d["objs"].size(): continue
		var bx := MeshInstance3D.new(); bx.mesh = _selbox.mesh; bx.material_override = _selbox.material_override; _world.add_child(bx)
		var ob := _obb(i)
		bx.global_transform = Transform3D((ob[1] as Basis) * Basis.from_scale(ob[2] * 2.0 + Vector3.ONE * 0.1), ob[0])
		_grp_boxes.append(bx)

## the set's actions: 해제 · 복제 · 복사 · 삭제 · 90° · 바닥에 · 숨기기 · 템플릿으로
func _set_do(key: String) -> void:
	var ms := _members()
	if ms.is_empty(): return
	match key:
		"cnt": _set_multi(false); _sel = -1; _update_sel()
		"copy":
			clip = _rel(ms); _paste_ui()
			WorkshopScreen.toast(self, Lang.t("%d개 복사 · 위 '붙여넣기'를 누르고 놓을 곳을 탭하세요") % ms.size())
		"hide":
			for i in ms: (_nodes[i] as Node3D).visible = false; (_nodes[i] as Node).set_meta("hid", true)
			_grp = []; _sel = -1; _update_sel(); _hid_ui()
		"tpl": _tpl_ask(_rel(ms))
		"dup":
			if _d["objs"].size() + ms.size() > MapKit.MAX_OBJS: WorkshopScreen.toast(self, Lang.t("오브젝트는 %d개까지예요 (폰 성능)") % MapKit.MAX_OBJS); return
			_push_undo(); _grp = []
			for i in ms:
				var o: Array = (_d["objs"][i] as Array).duplicate(); o[1] = float(o[1]) + 2.0; o[3] = float(o[3]) + 2.0
				_d["objs"].append(o); _nodes.append(_mk(o)); _grp.append(_d["objs"].size() - 1)
			_sel = int(_grp.back()); _update_sel()
		"del":
			_push_undo()
			var desc := ms.duplicate(); desc.sort(); desc.reverse()
			for i in desc:
				_d["objs"].remove_at(i); _objs_root.remove_child(_nodes[i]); _nodes[i].queue_free(); _nodes.remove_at(i)
			_grp = []; _sel = -1; _update_sel()
		"r90":
			_push_undo(); _grp_snap()
			var bb := _grp_aabb(); _gz_piv = bb.get_center()
			_grp_turn(90.0)
		"floor":
			_push_undo()
			for i in ms:
				var o: Array = _d["objs"][i]
				o[2] = snappedf(-MapKit.lowest(o), 0.01) if MapKit.can_tilt(String(o[0])) else 0.0
				_refresh_obj_quiet(i)
			_update_sel()

## pieces placed round their middle (x, z) and their lowest point (y)
func _rel(ms: Array) -> Array:
	var lo := Vector3(INF, INF, INF); var hi := Vector3(-INF, -INF, -INF)
	for i in ms:
		var o: Array = _d["objs"][i]; var v := Vector3(float(o[1]), float(o[2]), float(o[3]))
		lo = lo.min(v); hi = hi.max(v)
	var c := Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)
	var out := []
	for i in ms:
		var o: Array = (_d["objs"][i] as Array).duplicate(true)
		o[1] = snappedf(float(o[1]) - c.x, 0.01); o[2] = snappedf(float(o[2]) - c.y, 0.01); o[3] = snappedf(float(o[3]) - c.z, 0.01)
		if o.size() > 13: o[13] = false                      # (a copy is never locked)
		out.append(o)
	return out

## 붙여넣기 / 템플릿: the armed set goes down centred where the finger tapped
func _place_set(at: Vector3) -> void:
	var set_: Array = clip
	if _arm.begins_with("@tpl:"):
		var ts := tpls(); var k := int(_arm.substr(5))
		set_ = ts[k]["o"] if k < ts.size() else []
	_arm = ""; _catalog(); _hint_text()
	if set_.is_empty(): return
	if _d["objs"].size() + set_.size() > MapKit.MAX_OBJS:
		WorkshopScreen.toast(self, Lang.t("오브젝트는 %d개까지예요 (폰 성능)") % MapKit.MAX_OBJS); return
	_push_undo()
	var px := at.x; var pz := at.z
	if _grid: px = snappedf(px, _xstep()); pz = snappedf(pz, _xstep())
	var D := MapGround.dims(_d)
	_grp = []
	for r in set_:
		var o: Array = (r as Array).duplicate(true)
		o[1] = clampf(snappedf(float(o[1]) + px, 0.01), -D.x * 0.5, D.x * 0.5); o[3] = clampf(snappedf(float(o[3]) + pz, 0.01), -D.y * 0.5, D.y * 0.5)
		o[2] = snappedf(float(o[2]) + maxf(at.y, 0.0), 0.01)
		_d["objs"].append(o); _nodes.append(_mk(o)); _grp.append(_d["objs"].size() - 1)
	_sel = int(_grp.back())
	if _grp.size() > 1 and not _multi: _multi = true; _style_on(_multi_btn, true)
	if _grp.size() == 1: _grp = [] if not _multi else _grp
	_update_sel()

func _paste_ui() -> void:
	if _paste_btn == null: return
	_paste_btn.visible = not clip.is_empty() and not markers_only
	_paste_btn.text = Lang.t("붙여넣기 %d") % clip.size()
	_style_on(_paste_btn, _arm == "@paste")

func _hid_ui() -> void:
	if _hid_btn == null: return
	var n := 0
	for nd in _nodes: if is_instance_valid(nd) and (nd as Node).has_meta("hid"): n += 1
	_hid_btn.visible = n > 0
	_hid_btn.text = Lang.t("숨김 %d개 · 모두 보이기") % n

func _show_all() -> void:
	for nd in _nodes:
		if is_instance_valid(nd) and (nd as Node).has_meta("hid"): (nd as Node3D).visible = true; (nd as Node).remove_meta("hid")
	_hid_ui()

# ---- 템플릿 (saved sets, every map)
static func tpls() -> Array:
	return Profile._d.get("mk_tpls", [])

func _tpl_ask(set_: Array) -> void:
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.55); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(dim)
	var box := PanelContainer.new(); box.add_theme_stylebox_override("panel", WorkshopScreen.sb(Color(0.06, 0.07, 0.09, 0.98), ACCENT, 2, 14))
	dim.add_child(box); box.position = Vector2(400, 170); box.custom_minimum_size = Vector2(480, 0)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); box.add_child(v)
	var mg := MarginContainer.new(); for k in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + k, 8)
	box.remove_child(v); box.add_child(mg); mg.add_child(v)
	v.add_child(WorkshopScreen.label(Lang.t("템플릿으로 저장 · %d개") % set_.size(), 22, FG))
	var le := LineEdit.new(); le.text = Lang.t("템플릿 %d") % (tpls().size() + 1); le.max_length = 20; le.add_theme_font_size_override("font_size", 20)
	le.custom_minimum_size = Vector2(0, 48); le.add_theme_stylebox_override("normal", WorkshopScreen.sb(Color(0, 0, 0, 0.35), LINE, 1, 8)); v.add_child(le)
	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_END; h.add_theme_constant_override("separation", 8); v.add_child(h)
	var no := WorkshopScreen.button("취소", false, 18); no.custom_minimum_size = Vector2(96, 46); h.add_child(no)
	var ok := WorkshopScreen.button("저장", true, 18); ok.custom_minimum_size = Vector2(96, 46); h.add_child(ok)
	no.pressed.connect(func() -> void: Sfx.play("ui"); dim.queue_free())
	ok.pressed.connect(func() -> void:
		Sfx.play("ui")
		var nm := le.text.strip_edges(); if nm == "": nm = Lang.t("템플릿 %d") % (tpls().size() + 1)
		var ts: Array = tpls(); ts.append({"n": nm, "o": set_}); Profile._d["mk_tpls"] = ts; Profile.save()
		dim.queue_free(); _cat = "템플릿"; _search.text = ""; _catalog()
		WorkshopScreen.toast(self, Lang.t("'%s' 저장 · 아래 템플릿 칸에서 골라 놓으세요") % nm))

func _tpl_thumb(t: Dictionary) -> Texture2D:
	var key := JSON.stringify(t["o"]).hash()
	if _tpl_tex.has(key): return _tpl_tex[key]
	var e := 2.0
	for o in t["o"]: e = maxf(e, maxf(absf(float(o[1])), absf(float(o[3]))) + 3.0)
	var S := int(ceil(e * 2.0))
	var tex := MapCustom.overview({"size": S, "w": S, "h": S, "shape": "rect", "floor": "conc", "objs": t["o"]})
	_tpl_tex[key] = tex
	return tex

## the 템플릿 cards: the saved sets, + 저장, 지우기
func _tpl_cards() -> void:
	var add := Panel.new(); add.add_theme_stylebox_override("panel", WorkshopScreen.sb(CARD, ACCENT, 2, 10)); add.custom_minimum_size = Vector2(150, 126)
	var al := WorkshopScreen.label("+ 선택한 것을\n템플릿으로 저장", 15, ACCENT); al.position = Vector2(6, 36); al.size = Vector2(138, 50)
	al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; add.add_child(al)
	_cards.add_item(add); _card_ids.append("@tpl_add")
	var ts := tpls()
	for k in ts.size():
		var t: Dictionary = ts[k]
		var armed: bool = _arm == "@tpl:%d" % k
		var b := Panel.new(); b.custom_minimum_size = Vector2(150, 126)
		b.add_theme_stylebox_override("panel", WorkshopScreen.sb(Color(0.3, 0.17, 0.06) if armed else (Color(0.3, 0.08, 0.06) if _tpl_del else CARD), (BAD if _tpl_del else ACCENT) if armed or _tpl_del else LINE, 3 if armed else 1, 10))
		var tr := TextureRect.new(); tr.texture = _tpl_thumb(t); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; tr.position = Vector2(6, 4); tr.size = Vector2(138, 78); b.add_child(tr)
		var l := WorkshopScreen.label(Lang.t("%s\n%d개") % [t["n"], (t["o"] as Array).size()], 14, FG); l.position = Vector2(4, 84); l.size = Vector2(142, 40)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.clip_text = true; b.add_child(l)
		_cards.add_item(b); _card_ids.append("@tpl:%d" % k)
	if ts.size():
		var dl := Panel.new(); dl.add_theme_stylebox_override("panel", WorkshopScreen.sb(Color(0.3, 0.08, 0.06) if _tpl_del else CARD, BAD, 2 if _tpl_del else 1, 10)); dl.custom_minimum_size = Vector2(110, 126)
		var ll := WorkshopScreen.label("그만 지우기" if _tpl_del else "지우기", 16, BAD); ll.position = Vector2(4, 50); ll.size = Vector2(102, 24)
		ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; dl.add_child(ll)
		_cards.add_item(dl); _card_ids.append("@tpl_del")

func _tpl_pick(id: String) -> void:
	if id == "@tpl_add":
		var ms := _members()
		if ms.is_empty(): WorkshopScreen.toast(self, "먼저 맵에서 오브젝트를 선택하세요 (여러 개 선택으로 묶음도)"); return
		_tpl_ask(_rel(ms)); return
	if id == "@tpl_del": _tpl_del = not _tpl_del; _arm = ""; _catalog(); _hint_text(); return
	if _tpl_del:                                         # 지우기 mode: the tapped template goes
		var ts: Array = tpls(); var k := int(id.substr(5))
		if k < ts.size():
			var nm := String(ts[k]["n"]); ts.remove_at(k); Profile._d["mk_tpls"] = ts; Profile.save()
			WorkshopScreen.toast(self, Lang.t("'%s' 지웠어요") % nm)
		if ts.is_empty(): _tpl_del = false
		_catalog(); return
	_arm = "" if _arm == id else id
	_catalog(); _hint_text()

# ---- 겹침 (solid pieces pushed into each other)
const OVL_SKIP_CATS := ["지형", "바닥·도로", "게임"]
func _ovl_scan() -> void:
	var sig := (_d["objs"] as Array).hash()
	if sig == _ovl_sig: return
	_ovl_sig = sig
	_ovl = overlaps(_d["objs"])
	_ovl_i = 0
	for b in _ovl_boxes: if is_instance_valid(b): b.queue_free()
	_ovl_boxes = []
	var seen := {}
	for pr in _ovl:
		for i in pr:
			if seen.has(i): continue
			seen[i] = true
			var bx := MeshInstance3D.new(); bx.mesh = _selbox.mesh
			var m := StandardMaterial3D.new(); m.albedo_color = Color(1.0, 0.2, 0.15, 0.28); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.no_depth_test = true; bx.material_override = m
			_world.add_child(bx)
			var ob := _obb(i)
			bx.global_transform = Transform3D((ob[1] as Basis) * Basis.from_scale(ob[2] * 2.0 + Vector3.ONE * 0.06), ob[0])
			_ovl_boxes.append(bx)
	if _ovl_btn:
		_ovl_btn.visible = _ovl.size() > 0
		_ovl_btn.text = Lang.t("⚠ 겹침 %d곳") % _ovl.size()

## pairs of solid pieces that go into each other by more than 0.25 m (a small piece inside a big hollow one - a crate in a
## building - is not counted; nor ground / road / terrain pieces, spawns, imported maps)
static func overlaps(objs: Array) -> Array:
	var bs := []
	for i in objs.size():
		var o: Array = objs[i]; var id := String(o[0])
		if MapKit.is_marker(id) or ModelLib.is_model(id) or (o.size() > 7 and int(o[7]) == 0): bs.append(null); continue
		if String(MapKit.info(id).get("cat", "")) in OVL_SKIP_CATS: bs.append(null); continue
		bs.append(_obb_static(o))
	var out := []
	for i in bs.size():
		if bs[i] == null: continue
		for j in range(i + 1, bs.size()):
			if bs[j] == null: continue
			var a: Array = bs[i]; var b: Array = bs[j]
			if (a[0] as Vector3).distance_to(b[0]) > (a[2] as Vector3).length() + (b[2] as Vector3).length(): continue
			if _pen(a, b) <= 0.25: continue
			var va := (a[2] as Vector3).x * (a[2] as Vector3).y * (a[2] as Vector3).z; var vb := (b[2] as Vector3).x * (b[2] as Vector3).y * (b[2] as Vector3).z
			var big: Array = a if va >= vb else b; var small: Array = b if va >= vb else a
			if maxf(va, vb) > 4.0 * minf(va, vb) and _inside(big, small[0]): continue
			out.append([i, j])
	return out

static func _obb_static(o: Array) -> Array:
	var inf := MapKit.box(o)
	var s: Array = inf.get("size", [1, 1, 1]); var off: Array = inf.get("off", [0, 0])
	var k := float(o[5]); var b := MapKit.basis_of(o)
	var S := MapKit.stretch_of(o) if MapKit.can_stretch(String(o[0])) else Vector3.ONE
	var h := Vector3(float(s[0]), maxf(float(s[1]), 0.3), float(s[2])) * 0.5 * k * S
	var c := Vector3(float(o[1]), float(o[2]), float(o[3])) + b * (Vector3(float(off[0]) * k * S.x, float(inf.get("ymin", 0.0)) * k * S.y + h.y, float(off[1]) * k * S.z))
	return [c, b.orthonormalized(), h]

## separating-axis overlap of two boxes: the smallest push that parts them (0 = apart)
static func _pen(a: Array, b: Array) -> float:
	var A: Basis = a[1]; var B: Basis = b[1]; var ha: Vector3 = a[2]; var hb: Vector3 = b[2]
	var T: Vector3 = (b[0] as Vector3) - (a[0] as Vector3)
	var axes := [A.x, A.y, A.z, B.x, B.y, B.z]
	for u in [A.x, A.y, A.z]:
		for w in [B.x, B.y, B.z]:
			var c: Vector3 = (u as Vector3).cross(w)
			if c.length() > 1e-3: axes.append(c.normalized())
	var mn := INF
	for L in axes:
		var l: Vector3 = L
		var ra := ha.x * absf(A.x.dot(l)) + ha.y * absf(A.y.dot(l)) + ha.z * absf(A.z.dot(l))
		var rb := hb.x * absf(B.x.dot(l)) + hb.y * absf(B.y.dot(l)) + hb.z * absf(B.z.dot(l))
		var pen := ra + rb - absf(T.dot(l))
		if pen <= 0.0: return 0.0
		mn = minf(mn, pen)
	return mn

static func _inside(box: Array, p: Vector3) -> bool:
	var q: Vector3 = (box[1] as Basis).inverse() * (p - (box[0] as Vector3)); var h: Vector3 = box[2]
	return absf(q.x) <= h.x and absf(q.y) <= h.y and absf(q.z) <= h.z

## ⚠ 겹침: the camera goes to the next pair, the first of it selected
func _ovl_next() -> void:
	if _ovl.is_empty(): return
	var pr: Array = _ovl[_ovl_i % _ovl.size()]; _ovl_i += 1
	var a := _obb(int(pr[0]))[0] as Vector3; var b := _obb(int(pr[1]))[0] as Vector3
	_target = (a + b) * 0.5; _dist = clampf(a.distance_to(b) * 3.0 + 10.0, 10.0, 40.0); _place_cam()
	if _multi: _set_multi(false)
	_sel = int(pr[0]); _update_sel()
	WorkshopScreen.toast(self, Lang.t("겹침 %d / %d · %s ↔ %s") % [(_ovl_i - 1) % _ovl.size() + 1, _ovl.size(),
		Lang.t(String(MapKit.info(String(_d["objs"][pr[0]][0])).get("name", "?"))), Lang.t(String(MapKit.info(String(_d["objs"][pr[1]][0])).get("name", "?")))])

# ---- 보기 방식: 보통 / 투시 (see-through) / 선만 (edges)
func _set_vmode(m: String) -> void:
	_vmode = m
	for k in _vm_btns: _style_on(_vm_btns[k], k == m)
	for n in _nodes: if is_instance_valid(n): _style_node(n)

static var _xray_mat: StandardMaterial3D
static var _line_mat: StandardMaterial3D
func _style_node(n: Node3D) -> void:
	for li in n.find_children("__line", "MeshInstance3D", true, false): li.get_parent().remove_child(li); li.queue_free()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.has_meta("vm0"): m.set_meta("vm0", [m.visible, m.material_override])
		var v0: Array = m.get_meta("vm0")
		m.visible = bool(v0[0]); m.material_override = v0[1]
		if _vmode == "normal" or not m.visible or m.mesh == null: continue
		if _xray_mat == null:
			_xray_mat = StandardMaterial3D.new(); _xray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_xray_mat.albedo_color = Color(0.95, 0.6, 0.3, 0.28); _xray_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_xray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_line_mat = StandardMaterial3D.new(); _line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _line_mat.albedo_color = Color(1.0, 0.75, 0.45)
		var fv := m.mesh.get_faces()
		if _vmode == "xray" or fv.size() > 60000:          # (a very big model: see-through instead of thousands of lines)
			m.material_override = _xray_mat; continue
		var pts := PackedVector3Array(); pts.resize(fv.size() * 2)
		for t in range(0, fv.size(), 3):
			var j := t * 2
			pts[j] = fv[t]; pts[j + 1] = fv[t + 1]; pts[j + 2] = fv[t + 1]; pts[j + 3] = fv[t + 2]; pts[j + 4] = fv[t + 2]; pts[j + 5] = fv[t]
		var am := ArrayMesh.new(); var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = pts
		if pts.is_empty(): continue
		am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr); am.surface_set_material(0, _line_mat)
		var li := MeshInstance3D.new(); li.name = "__line"; li.mesh = am; li.transform = m.transform
		li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.get_parent().add_child(li)
		m.visible = false

## the new buttons: 여러 개 선택 (under the views), ⚠ 겹침 · 붙여넣기 (top bar), 보통/투시/선만 (top right), 숨김 chip
func _build_ext_ui() -> void:
	_multi_btn = WorkshopScreen.button("여러 개 선택", false, 15); _multi_btn.position = Vector2(12, 118); _multi_btn.size = Vector2(130, 38); add_child(_multi_btn)
	_multi_btn.pressed.connect(func() -> void: Sfx.play("ui"); _set_multi(not _multi))
	var hb := HBoxContainer.new(); hb.position = Vector2(628, 10); hb.add_theme_constant_override("separation", 6); add_child(hb)
	_ovl_btn = WorkshopScreen.button("⚠ 겹침", false, 16); _ovl_btn.custom_minimum_size = Vector2(118, 44); hb.add_child(_ovl_btn)
	_ovl_btn.add_theme_color_override("font_color", BAD)
	for st in ["normal", "hover", "pressed"]: _ovl_btn.add_theme_stylebox_override(st, WorkshopScreen.sb(Color(0.05, 0.06, 0.08, 0.7), BAD, 2, 10))
	_ovl_btn.pressed.connect(func() -> void: Sfx.play("ui"); _ovl_next()); _ovl_btn.visible = false
	_paste_btn = WorkshopScreen.button("붙여넣기", false, 16); _paste_btn.custom_minimum_size = Vector2(118, 44); hb.add_child(_paste_btn)
	_paste_btn.pressed.connect(func() -> void:
		Sfx.play("ui"); _arm = "" if _arm == "@paste" else "@paste"; _catalog(); _hint_text(); _menu_place())
	var vb := HBoxContainer.new(); vb.add_theme_constant_override("separation", 0); add_child(vb)
	WorkshopScreen.fit(vb, Vector2(930, 10), Vector2(234, 44), "right")
	for t in [["normal", "보통"], ["xray", "투시"], ["line", "선만"]]:
		var b := WorkshopScreen.button(t[1], t[0] == "normal", 15); b.custom_minimum_size = Vector2(78, 44); vb.add_child(b); _vm_btns[t[0]] = b
		var key: String = t[0]
		b.pressed.connect(func() -> void: Sfx.play("ui"); _set_vmode(key))
	_set_vmode(_vmode)
	_hid_btn = WorkshopScreen.button("숨김", false, 14); _hid_btn.size = Vector2(200, 34); add_child(_hid_btn); _hid_btn.visible = false
	_hid_btn.pressed.connect(func() -> void: Sfx.play("ui"); _show_all())
	_paste_ui()

# ---------------------------------------------------------------- 블록 모양 편집 (custom blocks: move the corners)
var _bk_on := false
var _bk_i := -1
var _bk_tab := "edge"               # edge 모서리 · vert 꼭짓점 · num 숫자 · mat 재질
var _bk_pt := -1                    # the chosen corner (꼭짓점)
var _bk_edge := 2                   # the chosen top edge (모서리): 0 front 1 right 2 back 3 left
var _bk_faces: Array = [0, 1, 2, 3, 4, 5]
var _bk_gname := "전체"
var _bk_p0: Array = []              # the corners when a drag began
var _bk_bar: PanelContainer
var _bk_panel: Panel
var _bk_tabs := {}
var _bk8_btn: Button
var _bk_nav: HBoxContainer
const BK_EDGES := [[4, 5], [5, 6], [6, 7], [7, 4]]
const BK_EDGE_NAMES := ["앞 모서리", "오른쪽 모서리", "뒤 모서리", "왼쪽 모서리"]
const BK_ALL_EDGES := [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4], [0, 4], [1, 5], [2, 6], [3, 7]]

func _bk8() -> bool: return bool(Profile._d.get("blk8", false))
func _bk_o() -> Array: return _d["objs"][_bk_i]
func _bk_w(p: Vector3) -> Vector3:                # a corner (own space) -> world
	var o := _bk_o()
	return Vector3(float(o[1]), float(o[2]), float(o[3])) + MapKit.basis_of(o) * (p * float(o[5]))

func _bk_enter() -> void:
	if _sel < 0 or not Block.is_block(String(_d["objs"][_sel][0])): return
	if _bk_bar == null: _bk_build()
	_bk_on = true; _bk_i = _sel; _bk_pt = -1; _st_mode = false
	_bk_faces = [0, 1, 2, 3, 4, 5]; _bk_gname = "전체"
	_bk_bar.visible = true; _bk_panel.visible = true; _hint.visible = false
	if _multi_btn: _multi_btn.visible = false
	_drawer_tab.visible = false
	_sel_lbl.visible = false; _selbox.visible = false
	_layout(); _bk_set_tab(_bk_tab); _menu_place()

func _bk_exit() -> void:
	if not _bk_on: return
	_bk_on = false; _bk_i = -1
	_bk_bar.visible = false; _bk_panel.visible = false; _hint.visible = true
	if _multi_btn: _multi_btn.visible = true
	_drawer_tab.visible = true; _sel_lbl.visible = _sel >= 0; _selbox.visible = _sel >= 0
	_layout(); _menu_place()

func _bk_build() -> void:
	_bk_bar = PanelContainer.new(); _bk_bar.add_theme_stylebox_override("panel", WorkshopScreen.sb(Color(0.06, 0.07, 0.09, 0.96), ACCENT, 2, 12))
	_bk_bar.position = Vector2(312, 64); add_child(_bk_bar); _bk_bar.visible = false
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); _bk_bar.add_child(h)
	for t in [["edge", "모서리"], ["vert", "꼭짓점"], ["num", "숫자"], ["mat", "재질"]]:
		var b := WorkshopScreen.button(t[1], false, 17); b.custom_minimum_size = Vector2(78, 46); h.add_child(b)
		var key: String = t[0]; _bk_tabs[key] = b
		b.pressed.connect(func() -> void: Sfx.play("ui"); _bk_set_tab(key))
	var sp := ColorRect.new(); sp.color = Color(0.25, 0.27, 0.3); sp.custom_minimum_size = Vector2(2, 34); sp.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(sp)
	_bk8_btn = WorkshopScreen.button("점 8개", false, 17); _bk8_btn.custom_minimum_size = Vector2(104, 46); h.add_child(_bk8_btn)
	_bk8_btn.pressed.connect(func() -> void:
		Sfx.play("ui"); Profile._d["blk8"] = not _bk8(); Profile.save()
		if not _bk8() and _bk_pt >= 0 and _bk_pt < 4: _bk_pt = -1
		_bk_set_tab(_bk_tab))
	_bk_nav = HBoxContainer.new(); _bk_nav.add_theme_constant_override("separation", 4); h.add_child(_bk_nav)
	for d in [[-1, "◀"], [1, "▶"]]:
		var b := WorkshopScreen.button(d[1], false, 17); b.custom_minimum_size = Vector2(48, 46); _bk_nav.add_child(b)
		var dv: int = d[0]
		b.pressed.connect(func() -> void: Sfx.play("ui"); _bk_pt = posmod((_bk_pt if _bk_pt >= 0 else 0) + dv, 8); _bk_fill(); _gz.queue_redraw())
	var ok := WorkshopScreen.button("완료", true, 17); ok.custom_minimum_size = Vector2(78, 46); h.add_child(ok)
	ok.pressed.connect(func() -> void: Sfx.play("ui"); _bk_exit())
	_bk_panel = Panel.new(); _bk_panel.add_theme_stylebox_override("panel", WorkshopScreen.sb(Color(0.08, 0.09, 0.11, 0.98), ACCENT, 2, 0))
	add_child(_bk_panel); _bk_panel.visible = false
	WorkshopScreen.fit(_bk_panel, Vector2(0, 720 - DRAWER_H), Vector2(1280, DRAWER_H), "stretch")

func _bk_set_tab(t: String) -> void:
	_bk_tab = t
	for k in _bk_tabs: _style_on(_bk_tabs[k] as Button, k == t)
	_style_on(_bk8_btn, _bk8()); _bk8_btn.text = "점 8개 ●" if _bk8() else "점 8개 ○"
	_bk_nav.visible = _bk8() and t == "vert"
	if _bk8() and t == "vert" and _bk_pt < 0: _bk_pt = 6
	_bk_fill(); _gz.queue_redraw()

## the bottom panel: quick shapes (모서리 / 꼭짓점), numbers (숫자) or materials (재질)
func _bk_fill() -> void:
	if not _bk_on or _bk_panel == null: return
	for c in _bk_panel.get_children(): _bk_panel.remove_child(c); c.queue_free()
	var o := _bk_o()
	var v := VBoxContainer.new(); v.position = Vector2(16, 10); v.add_theme_constant_override("separation", 8); _bk_panel.add_child(v)
	var sl := Block.slope(o)
	var warn := (Lang.t("경사 %d°") % roundi(sl)) + Lang.t(" · 너무 가팔라서 걸어 오를 수 없어요 (45° 넘음)" if sl > 45.0 else (" · 걸어 오를 수 있어요" if sl > 1.0 else ""))
	if Block.concave(o): warn += Lang.t("\n안으로 오목한 모양: 충돌은 바깥쪽을 감싸요 (오목한 곳은 막혀요)")
	match _bk_tab:
		"edge", "vert":
			v.add_child(WorkshopScreen.label(Lang.t("빠른 모양 (한 번 누르면 바로 바뀌어요)") + Lang.t("  ·  고른 점을 화살표로 끌기 · 겹친 점은 ◀ ▶" if _bk8() and _bk_tab == "vert" else ("  ·  노란 모서리를 위아래로 끌기" if _bk_tab == "edge" else "  ·  노란 점을 위아래로 끌기")), 15, MUTED))
			var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); v.add_child(h)
			for q in [["ramp", "◺  경사로"], ["rev", "◿  반대 경사"], ["side", "⊿  옆 경사"], ["corner", "◸  모서리 경사"], ["flat", "▭  평평하게"], ["reset", "↺  처음 모양"]]:
				var b := WorkshopScreen.button(q[1], false, 17); b.custom_minimum_size = Vector2(136, 64); h.add_child(b)
				var k: String = q[0]
				b.pressed.connect(func() -> void: Sfx.play("ui"); _bk_quick(k))
			var wl := WorkshopScreen.label(warn, 15, BAD if sl > 45.0 else FG); v.add_child(wl)
		"num":
			var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 34); v.add_child(h)
			var ps := Block.pts(o)
			var c1 := VBoxContainer.new(); c1.add_theme_constant_override("separation", 6); h.add_child(c1)
			var c2 := VBoxContainer.new(); c2.add_theme_constant_override("separation", 6); h.add_child(c2)
			var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
			for p in ps: lo = lo.min(p); hi = hi.max(p)
			_bk_num(c1, "가로", hi.x - lo.x, _xstep(), func(x: float) -> void: _bk_size(0, x))
			_bk_num(c1, "세로", hi.z - lo.z, _xstep(), func(x: float) -> void: _bk_size(2, x))
			_bk_num(c2, "앞 높이", ((ps[4] as Vector3).y + (ps[5] as Vector3).y) * 0.5, _hstep(), func(x: float) -> void: _bk_heights([4, 5], x))
			_bk_num(c2, "뒤 높이", ((ps[6] as Vector3).y + (ps[7] as Vector3).y) * 0.5, _hstep(), func(x: float) -> void: _bk_heights([6, 7], x))
			if _bk8() and _bk_pt >= 0:
				var c3 := VBoxContainer.new(); c3.add_theme_constant_override("separation", 6); h.add_child(c3)
				var pp: Vector3 = ps[_bk_pt]
				for ax in 3:
					var a: int = ax
					_bk_num(c3, Lang.t("점 %d %s") % [_bk_pt + 1, Lang.t(["좌우", "높이", "앞뒤"][ax])], pp[ax], _hstep() if ax == 1 else _xstep(), func(x: float) -> void: _bk_point_set(_bk_pt, a, x), true)
			else:
				var hl := WorkshopScreen.label("꼭짓점 하나씩: 「점 8개」를 켜고\n꼭짓점에서 점을 고르면 여기 나와요", 14, MUTED); h.add_child(hl)
			var wl := WorkshopScreen.label(warn, 15, BAD if sl > 45.0 else FG); v.add_child(wl)
		"mat":
			var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); v.add_child(h)
			h.add_child(WorkshopScreen.label("재질 바꿀 곳:", 15, MUTED))
			var gs: Array = Block.GROUPS.duplicate()
			if not Block.GROUPS.any(func(g): return g[0] == _bk_gname): gs.append([_bk_gname, _bk_faces])
			for g in gs:
				var b := WorkshopScreen.button(g[0], g[0] == _bk_gname, 15); b.custom_minimum_size = Vector2(70, 38); h.add_child(b)
				var gn: String = g[0]; var gf: Array = g[1]
				b.pressed.connect(func() -> void: Sfx.play("ui"); _bk_gname = gn; _bk_faces = gf; _bk_fill(); _gz.queue_redraw())
			h.add_child(WorkshopScreen.label("  또는 블록의 면을 직접 탭", 14, MUTED))
			var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 8); v.add_child(r)
			var cur := Block.mats(o)
			for m in Block.MAT_LIST:
				var key: String = m[0]
				var on: bool = _bk_faces.all(func(f): return String(cur[f]) == key)
				var b := Button.new(); b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(92, 104)
				for stn in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(stn, WorkshopScreen.sb(CARD, Color(0.37, 0.78, 1.0) if on else LINE, 3 if on else 1, 8))
				var tr := TextureRect.new(); tr.position = Vector2(8, 6); tr.size = Vector2(76, 64); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_SCALE
				tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if String(m[2]) != "" and ResourceLoader.exists(String(m[2])): tr.texture = load(String(m[2]))
				b.add_child(tr)
				if String(m[2]) == "":
					var cr := ColorRect.new(); cr.color = m[3]; cr.position = tr.position; cr.size = tr.size; cr.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(cr)
				var l := WorkshopScreen.label(String(m[1]), 14, FG); l.position = Vector2(0, 74); l.size = Vector2(92, 22); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(l)
				b.pressed.connect(func() -> void: Sfx.play("ui"); _bk_mat(key))
				r.add_child(b)

func _bk_num(parent: Control, name: String, val: float, step: float, apply: Callable, signed := false) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); parent.add_child(h)
	var l := WorkshopScreen.label(name, 16, MUTED); l.custom_minimum_size = Vector2(92 if not signed else 104, 0); h.add_child(l)
	var mn := WorkshopScreen.button("−", false, 20); mn.custom_minimum_size = Vector2(52, 44); h.add_child(mn)
	var vl := WorkshopScreen.label(("%+.2f m" if signed else "%.2f m") % val, 18, FG); vl.custom_minimum_size = Vector2(92, 0); vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.add_child(vl)
	var pl := WorkshopScreen.button("+", false, 20); pl.custom_minimum_size = Vector2(52, 44); h.add_child(pl)
	var st := maxf(step, 0.05)
	mn.pressed.connect(func() -> void: Sfx.play("ui"); apply.call(snappedf(val - st, 0.01)))
	pl.pressed.connect(func() -> void: Sfx.play("ui"); apply.call(snappedf(val + st, 0.01)))

func _bk_commit(ps: Array, undo := true) -> void:
	if undo: _push_undo()
	var o := _bk_o()
	while o.size() <= Block.MATS: o.append(Block.extra(String(o[0]))[o.size() - 8])
	o[Block.PTS] = Block.flat(ps)
	_refresh_obj(_bk_i, true)
	_gz.queue_redraw()

func _bk_quick(k: String) -> void:
	var o := _bk_o(); var ps := Block.pts(o)
	if k == "reset": _bk_commit(Block.pts([o[0]])); _bk_fill(); return
	var H := 0.0
	for i in range(4, 8): H = maxf(H, (ps[i] as Vector3).y - (ps[i - 4] as Vector3).y)
	if H < 0.1: H = 1.0
	var up := {"ramp": [6, 7], "rev": [4, 5], "side": [5, 6], "corner": [6], "flat": [4, 5, 6, 7]}[k] as Array
	for i in range(4, 8): ps[i] = Vector3((ps[i] as Vector3).x, (ps[i - 4] as Vector3).y + (H if i in up else 0.0), (ps[i] as Vector3).z)
	_bk_commit(ps); _bk_fill()

func _bk_size(ax: int, L: float) -> void:
	L = clampf(L, 0.2, 60.0)
	var ps := Block.pts(_bk_o()); var lo := 1e9; var hi := -1e9
	for p in ps: lo = minf(lo, (p as Vector3)[ax]); hi = maxf(hi, (p as Vector3)[ax])
	var c := (lo + hi) * 0.5; var k := L / maxf(hi - lo, 0.01)
	for i in 8: var p: Vector3 = ps[i]; p[ax] = c + (p[ax] - c) * k; ps[i] = p
	_bk_commit(ps); _bk_fill()

func _bk_heights(ids: Array, y: float) -> void:
	var ps := Block.pts(_bk_o())
	for i in ids: ps[i] = Vector3((ps[i] as Vector3).x, clampf(y, (ps[int(i) - 4] as Vector3).y, 30.0), (ps[i] as Vector3).z)
	_bk_commit(ps); _bk_fill()

func _bk_point_set(i: int, ax: int, x: float) -> void:
	var ps := Block.pts(_bk_o()); var p: Vector3 = ps[i]; p[ax] = clampf(x, -30.0, 30.0); ps[i] = p
	_bk_commit(ps); _bk_fill()

func _bk_mat(key: String) -> void:
	_push_undo()
	var o := _bk_o()
	while o.size() <= Block.MATS: o.append(Block.extra(String(o[0]))[o.size() - 8])
	var m := Block.mats(o)
	for f in _bk_faces: m[f] = key
	o[Block.MATS] = m
	_refresh_obj(_bk_i, true); _bk_fill()

## a tap while shaping: on a face (재질) / a corner (꼭짓점) of this block; another piece leaves shaping and selects it
func _bk_tap(p: Vector2) -> void:
	var hs := _picks(p)
	if hs.is_empty() or int(hs[0][1]) == _bk_i: return
	_bk_exit(); _tap_select(p)

## the handles: "be:k" a top edge (up / down), "bp:i" a top corner (up / down), "ba:x|y|z" the arrows of the chosen
## corner (점 8개), "bs:i" choose a corner, "bf:f" choose a face (재질)
func _bk_hit(p: Vector2) -> String:
	var ps := Block.pts(_bk_o())
	match _bk_tab:
		"edge":
			var best := -1; var bd := 30.0
			for k in 4:
				var e: Array = BK_EDGES[k]
				var a := _G(_bk_w(ps[e[0]])); var b := _G(_bk_w(ps[e[1]]))
				var dd := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
				if dd < bd: bd = dd; best = k
			if best >= 0: _bk_edge = best; return "be:%d" % best
		"vert":
			if _bk8():
				for i in 8:                                  # (right on a corner: that corner, before any arrow tip near it)
					if i != _bk_pt and p.distance_to(_G(_bk_w(ps[i]))) < 18.0: _bk_pt = i; _bk_fill(); _gz.queue_redraw(); return "bs:%d" % i
				if _bk_pt >= 0:
					var w := _bk_w(ps[_bk_pt])
					for ax in ["y", "x", "z"]:
						if p.distance_to(_G(w + _bk_axis(ax) * _bk_alen())) < GZ_R * 1.2: return "ba:" + ax
				var best := -1; var bd := GZ_R * 1.1
				for i in 8:
					var dd := p.distance_to(_G(_bk_w(ps[i])))
					if dd < bd: bd = dd; best = i
				if best >= 0: _bk_pt = best; _bk_fill(); _gz.queue_redraw(); return "bs:%d" % best
			else:
				var best := -1; var bd := GZ_R * 1.2
				for i in range(4, 8):
					var dd := p.distance_to(_G(_bk_w(ps[i])))
					if dd < bd: bd = dd; best = i
				if best >= 0: _bk_pt = best; return "bp:%d" % best
		"mat":
			var f := _bk_face_at(p)
			if f >= 0:
				_bk_faces = [f]; _bk_gname = Block.FACE_NAMES[f]
				for g in Block.GROUPS: if (g[1] as Array) == [f]: _bk_gname = g[0]
				_bk_fill(); _gz.queue_redraw(); return "bf:%d" % f
	return ""

func _bk_axis(ax: String) -> Vector3:
	var b := MapKit.basis_of(_bk_o())
	return (b * {"x": Vector3.RIGHT, "y": Vector3.UP, "z": Vector3.BACK}[ax]).normalized()
func _bk_alen() -> float: return clampf(_dist * 0.06, 0.8, 4.0)

func _bk_face_at(p: Vector2) -> int:
	var r := _ray(p); var ps := Block.pts(_bk_o()); var best := -1; var bt := 1e9
	for f in 6:
		var q: Array = Block.FACES[f]
		for t in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
			var hit = Geometry3D.ray_intersects_triangle(r[0], r[1], _bk_w(ps[t[0]]), _bk_w(ps[t[1]]), _bk_w(ps[t[2]]))
			if hit == null: hit = Geometry3D.ray_intersects_triangle(r[0], r[1], _bk_w(ps[t[0]]), _bk_w(ps[t[2]]), _bk_w(ps[t[1]]))
			if hit != null:
				var d: float = ((hit as Vector3) - (r[0] as Vector3)).length()
				if d < bt: bt = d; best = f
	return best

func _bk_drag(p: Vector2) -> void:
	if _gz_mode.begins_with("bs") or _gz_mode.begins_with("bf"): return
	var o := _bk_o()
	if _bk_p0.is_empty(): _bk_p0 = Block.pts(o)
	var ps: Array = _bk_p0.duplicate()
	var k := float(o[5])
	var ax := "y"; var ids: Array = []
	if _gz_mode.begins_with("be:"): ids = BK_EDGES[int(_gz_mode.substr(3))]
	elif _gz_mode.begins_with("bp:"): ids = [int(_gz_mode.substr(3))]
	elif _gz_mode.begins_with("ba:"): ids = [_bk_pt]; ax = _gz_mode.substr(3)
	if ids.is_empty(): return
	var w0 := Vector3.ZERO
	for i in ids: w0 += _bk_w(ps[i])
	w0 /= ids.size()
	var a2 := _G(w0 + _bk_axis(ax)) - _G(w0)                 # screen length of one metre along the axis
	if a2.length() < 2.0: return
	var d := (p - _gz_p0).dot(a2.normalized()) / a2.length() / k
	d = snappedf(d, _hstep() if ax == "y" else _xstep())
	var ai: int = {"x": 0, "y": 1, "z": 2}[ax]
	for i in ids:
		var q: Vector3 = ps[i]; q[ai] = q[ai] + d
		if ax == "y" and int(i) >= 4 and not _bk8(): q.y = clampf(q.y, (ps[int(i) - 4] as Vector3).y, 30.0)   # (a top corner stays above its foot)
		q[ai] = clampf(q[ai], -30.0, 30.0)
		ps[i] = q
	_bk_commit(ps, false)
	var nm: String = Lang.t(BK_EDGE_NAMES[int(_gz_mode.substr(3))]) if _gz_mode.begins_with("be:") else Lang.t("점 %d") % (int(ids[0]) + 1)
	var pp: Vector3 = ps[ids[0]]
	_gz_tip = (Lang.t("%s 높이 %.2fm") % [nm, pp.y]) if ax == "y" else ("%s %s %+.2fm" % [nm, Lang.t("좌우" if ax == "x" else "앞뒤"), pp[ai]])

func _bk_draw() -> void:
	if _bk_i < 0 or _bk_i >= _d["objs"].size(): return
	var ps := Block.pts(_bk_o()); var sp := []
	for q in ps: sp.append(_G(_bk_w(q)))
	var blue := Color(0.37, 0.78, 1.0)
	for e in BK_ALL_EDGES: _gz.draw_line(sp[e[0]], sp[e[1]], blue, 3.0, true)
	var f := ThemeDB.fallback_font
	match _bk_tab:
		"edge":
			for k in 4:
				var e: Array = BK_EDGES[k]; var on := k == _bk_edge
				_gz.draw_line(sp[e[0]], sp[e[1]], Color(1, 0.82, 0.25, 1.0 if on else 0.55), 9.0 if on else 6.0, true)
			var e2: Array = BK_EDGES[_bk_edge]
			var mid := ((ps[e2[0]] as Vector3) + (ps[e2[1]] as Vector3)) * 0.5
			_bk_arrow(_G(_bk_w(mid)), _G(_bk_w(mid) + _bk_axis("y") * _bk_alen()), Color(0.25, 0.82, 0.42))
		"vert":
			if _bk8():
				for i in 8:
					var on := i == _bk_pt
					_gz.draw_circle(sp[i], 19.0 if on else 15.0, Color(1, 0.82, 0.25) if on else Color(1, 1, 1, 0.92))
					_gz.draw_arc(sp[i], 19.0 if on else 15.0, 0, TAU, 24, Color(0.08, 0.09, 0.1), 3.0)
					_gz.draw_string(f, (sp[i] as Vector2) + Vector2(-5, 6), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.08, 0.09, 0.1))
				if _bk_pt >= 0:
					var w := _bk_w(ps[_bk_pt])
					for ax in ["x", "z", "y"]:
						var col := {"x": Color(0.92, 0.27, 0.23), "z": Color(0.27, 0.51, 1.0), "y": Color(0.27, 0.82, 0.35)}[ax] as Color
						if _gz_mode != "" and _gz_mode != "ba:" + ax: col.a = 0.3
						_bk_arrow(_G(w), _G(w + _bk_axis(ax) * _bk_alen()), col)
			else:
				for i in range(0, 4): _gz.draw_circle(sp[i], 9.0, Color(1, 1, 1, 0.45))
				for i in range(4, 8):
					var on := i == _bk_pt
					_gz.draw_circle(sp[i], 22.0 if on else 19.0, Color(1, 0.82, 0.25))
					_gz.draw_arc(sp[i], 22.0 if on else 19.0, 0, TAU, 24, Color(0.08, 0.09, 0.1), 3.0)
				if _bk_pt >= 4: _bk_arrow(sp[_bk_pt], _G(_bk_w(ps[_bk_pt]) + _bk_axis("y") * _bk_alen()), Color(0.25, 0.82, 0.42))
		"mat":
			for fc in _bk_faces:
				var q: Array = Block.FACES[fc]
				var poly := PackedVector2Array([sp[q[0]], sp[q[1]], sp[q[2]], sp[q[3]]])
				for i in 4: _gz.draw_line(poly[i], poly[(i + 1) % 4], Color(0.37, 0.78, 1.0), 6.0, true)
	if _gz_tip != "":
		var fs := 24; var tw := f.get_string_size(_gz_tip, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := get_local_mouse_position() + Vector2(30, -60)
		_gz.draw_rect(Rect2(at, Vector2(tw + 28, 42)), Color(1, 1, 1, 0.92))
		_gz.draw_string(f, at + Vector2(14, 30), _gz_tip, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.1, 0.1))

func _bk_arrow(a: Vector2, b: Vector2, col: Color) -> void:
	var dv := (b - a)
	if dv.length() < 4.0: return
	dv = dv.normalized()
	_gz.draw_line(a, b, col, 9.0, true)
	var nrm := Vector2(-dv.y, dv.x)
	_gz.draw_colored_polygon(PackedVector2Array([b + dv * 28.0, b - dv * 6.0 + nrm * 18.0, b - dv * 6.0 - nrm * 18.0]), col)
