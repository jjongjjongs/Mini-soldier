class_name DefeatScene
extends Node
## 좀비 모드 전멸 연출 (~3.5 s, solo): the world slows down, the camera lifts off the fallen player and circles above
## the body while the zombies close in, the screen drains to a dark red with letterbox bars and 「전멸」, then it fades
## to black and the usual result overlay comes up. Co-op keeps its own downed / revive flow.

static var active := false

var main: Node3D
var player: PlayerBody
var cam: Camera3D
var _t := 0.0                      # real seconds (Engine.time_scale is slowed down meanwhile)
var _hidden: Array = []
var _layer: CanvasLayer
var _tint: ColorRect
var _flash: ColorRect
var _fade: ColorRect
var _bars: Array[ColorRect] = []
var _title: Label
var _sub: Label
var _from: Transform3D
var _yaw0 := 0.0
const LEN := 3.6
const SLOW := 0.3

static func start(m: Node3D, p: PlayerBody, c: Camera3D) -> DefeatScene:
	var d := DefeatScene.new(); d.main = m; d.player = p; d.cam = c
	m.add_child(d); return d

func _ready() -> void:
	active = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.move = Vector2.ZERO; Controls.fire_held = false; Controls.scoped = false
	for n in main.find_children("*", "WaveManager", true, false): (n as Node).process_mode = Node.PROCESS_MODE_DISABLED   # no clear / rescue now
	player.set_process(false); player.velocity.x = 0.0; player.velocity.z = 0.0
	if player._soldier: player._soldier.visible = true           # 1인칭 / scoped: show the fallen body
	var vm := cam.get_node_or_null("ViewModel")
	if vm: (vm as Node3D).visible = false
	_from = cam.global_transform
	var f := -_from.basis.z
	_yaw0 = atan2(f.x, f.z) + PI                                 # start circling from behind where we looked
	for n in main.get_tree().root.find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).visible: (n as CanvasLayer).visible = false; _hidden.append(n)
	_ui()
	Engine.time_scale = SLOW
	Controls.vibrate(250)

func _ui() -> void:
	_layer = CanvasLayer.new(); _layer.layer = 50; add_child(_layer)
	_tint = _rect(Color(0.32, 0.02, 0.02, 0.0))
	for top in [true, false]:
		var b := _rect(Color(0, 0, 0, 1))
		b.anchor_bottom = 0.0 if top else 1.0; b.anchor_top = 0.0 if top else 1.0
		b.offset_top = 0.0; b.offset_bottom = 0.0
		_bars.append(b)
	_title = Label.new(); _title.text = "전멸"
	_title.add_theme_font_size_override("font_size", 96)
	_title.add_theme_color_override("font_color", Color(0.95, 0.22, 0.18))
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85)); _title.add_theme_constant_override("outline_size", 14)
	_sub = Label.new()
	_sub.text = Lang.t("웨이브 %d에서 쓰러졌다  ·  처치 %d") % [Controls.wave, Controls.kills]
	_sub.add_theme_font_size_override("font_size", 34)
	_sub.add_theme_color_override("font_color", Color(0.92, 0.86, 0.82))
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); _sub.add_theme_constant_override("outline_size", 8)
	for l in [_title, _sub]:
		var lb := l as Label
		lb.set_anchors_preset(Control.PRESET_FULL_RECT); lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.modulate.a = 0.0; _layer.add_child(lb)
	# above the body (it lies in the middle of the frame)
	_title.offset_top = -250; _title.offset_bottom = -250
	_sub.offset_top = -150; _sub.offset_bottom = -150
	_flash = _rect(Color(1.0, 0.25, 0.2, 0.55))
	_fade = _rect(Color(0, 0, 0, 0.0))

func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new(); r.color = c; r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE; _layer.add_child(r); return r

func _process(dt: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(cam): _finish(); return
	if get_tree().paused: return                 # pause menu open: hold the scene
	_t += dt / maxf(0.01, Engine.time_scale)
	# slow motion for the fall, back to normal speed while the camera circles
	Engine.time_scale = lerpf(SLOW, 1.0, smoothstep(1.2, 2.2, _t))
	# camera: from where it was, up and back into a slow circle above the body
	var body := player.global_position + Vector3(0, 0.5, 0)
	var ang := _yaw0 + _t * deg_to_rad(22.0)
	var want := body + Vector3(sin(ang) * 3.4, 4.2, cos(ang) * 3.4)
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(body, want); q.collision_mask = 1
	var ex: Array[RID] = [player.get_rid()]                        # walls / roofs pull the camera in, the crowd does not
	for z in get_tree().get_nodes_in_group("zombie"):
		if z is CollisionObject3D: ex.append((z as CollisionObject3D).get_rid())
	for r in Allies.rids(get_tree()): ex.append(r)
	q.exclude = ex
	var h := space.intersect_ray(q)
	if h: want = (h["position"] as Vector3) - (want - body).normalized() * 0.3     # under a roof / beside a wall
	var k := smoothstep(0.0, 1.4, _t)
	var orbit := Transform3D(Basis(), want).looking_at(body, Vector3.UP)
	cam.global_transform = _from.interpolate_with(orbit, k)
	# screen: red flash, the tint and bars come in, the title, then a fade to black
	_flash.color.a = 0.55 * (1.0 - smoothstep(0.0, 0.45, _t))
	_tint.color.a = 0.38 * smoothstep(0.1, 1.2, _t)
	var bar := 110.0 * smoothstep(0.0, 0.8, _t)
	_bars[0].offset_bottom = bar; _bars[1].offset_top = -bar
	_title.modulate.a = smoothstep(0.6, 1.2, _t)
	_title.scale = Vector2.ONE * lerpf(1.25, 1.0, smoothstep(0.6, 1.2, _t)); _title.pivot_offset = _title.size * 0.5
	_sub.modulate.a = smoothstep(1.2, 1.8, _t)
	_fade.color.a = smoothstep(LEN - 0.5, LEN, _t)
	if _t >= LEN: _finish()

func _finish() -> void:
	if not active: return
	active = false
	Engine.time_scale = 1.0
	for n in _hidden:
		if is_instance_valid(n): (n as CanvasLayer).visible = true
	queue_free()
	Controls.end_run(false)

func _exit_tree() -> void:
	if active:                                # left the scene mid-way (menu): never keep the world slowed down
		active = false; Engine.time_scale = 1.0
