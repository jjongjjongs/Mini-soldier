class_name BossBar
extends CanvasLayer
## boss HUD: a warning banner when a boss arrives, then its name + health bar under the wave counter.
## One bar per boss (stacked); it goes away when the boss dies.

var _rows: Array = []          # [boss, fill ColorRect, back Panel]
var _banner: Label
var _banner_t := 0.0

func _ready() -> void:
	layer = 6
	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 46)
	_banner.add_theme_color_override("font_color", Color(1.0, 0.42, 0.25))
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.anchor_left = 0.0; _banner.anchor_right = 1.0; _banner.anchor_top = 0.3; _banner.anchor_bottom = 0.3
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE; _banner.visible = false
	add_child(_banner)

func add_boss(boss: Node, title: String) -> void:
	_banner.text = Lang.t("⚠ 보스 등장 · %s") % Lang.t(title)
	_banner.visible = true; _banner_t = 3.2
	var i := _rows.size()
	var box := Control.new(); box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_left = 0.5; box.anchor_right = 0.5; box.offset_left = -260; box.offset_right = 260
	box.offset_top = 92 + i * 46; box.offset_bottom = 132 + i * 46
	add_child(box)
	var name_l := Label.new(); name_l.text = title
	name_l.add_theme_font_size_override("font_size", 20)
	name_l.add_theme_color_override("font_color", Color(1.0, 0.75, 0.45))
	name_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85)); name_l.add_theme_constant_override("outline_size", 6)
	name_l.position = Vector2(0, -2); box.add_child(name_l)
	var back := ColorRect.new(); back.color = Color(0.06, 0.06, 0.07, 0.8); back.position = Vector2(0, 24); back.size = Vector2(520, 14)
	box.add_child(back)
	var fill := ColorRect.new(); fill.color = Color(0.92, 0.25, 0.18); fill.position = Vector2(2, 26); fill.size = Vector2(516, 10)
	box.add_child(fill)
	_rows.append([boss, fill, box])
	if boss.has_signal("hp_changed"):
		boss.hp_changed.connect(func(f: float) -> void:
			if is_instance_valid(fill): fill.size.x = 516.0 * f
			if f <= 0.0 and is_instance_valid(box):
				var t := box.create_tween(); t.tween_interval(0.6); t.tween_property(box, "modulate:a", 0.0, 0.5); t.tween_callback(box.queue_free))

func _process(dt: float) -> void:
	if _banner_t > 0.0:
		_banner_t -= dt
		_banner.modulate.a = clampf(_banner_t, 0.0, 1.0)
		_banner.scale = Vector2.ONE
		if _banner_t <= 0.0: _banner.visible = false
