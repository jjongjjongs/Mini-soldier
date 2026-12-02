class_name TouchStrip
extends Control
## A row you move with your thumb: drag left / right anywhere on it to scroll (no thin scroll bar to hit), a short tap
## picks the item under the finger. Items are plain Controls (they get no input themselves).
signal picked(index: int)

var row := HBoxContainer.new()
var _x := 0.0                     # scroll position (px, >= 0)
var _down := false
var _dragging := false
var _p0 := Vector2.ZERO
var _vel := 0.0

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)

func add_item(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in c.find_children("*", "Control", true, false): (k as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(c)

func clear() -> void:
	for c in row.get_children(): row.remove_child(c); c.queue_free()
	_x = 0.0; _apply()

func _max() -> float:
	return maxf(0.0, row.get_combined_minimum_size().x - size.x)

func _apply() -> void:
	_x = clampf(_x, 0.0, _max())
	row.position = Vector2(-_x, 0)
	row.size.y = size.y

## keep the item at `i` in view (a chosen category)
func show_item(i: int) -> void:
	if i < 0 or i >= row.get_child_count(): return
	var c := row.get_child(i) as Control
	await get_tree().process_frame
	if size.x <= 1.0 or not is_instance_valid(c): return     # (not laid out yet: stay at the start)
	if c.position.x < _x: _x = c.position.x - 8.0
	elif c.position.x + c.size.x > _x + size.x: _x = c.position.x + c.size.x - size.x + 8.0
	_apply()

func _gui_input(ev: InputEvent) -> void:
	var press := ev is InputEventScreenTouch or (ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	if press:
		if ev.pressed:
			_down = true; _dragging = false; _p0 = ev.position; _vel = 0.0
		elif _down:
			_down = false
			if not _dragging: _tap(ev.position)
		accept_event()
	elif (ev is InputEventScreenDrag or ev is InputEventMouseMotion) and _down:
		if not _dragging and absf(ev.position.x - _p0.x) > 12.0: _dragging = true
		if _dragging:
			_x -= ev.relative.x; _vel = -ev.relative.x; _apply()
		accept_event()
	elif ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		_x += 60.0 if (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN else -60.0; _apply(); accept_event()

func _process(dt: float) -> void:                 # a flick keeps going a little
	if _down or absf(_vel) < 0.5: return
	_x += _vel; _vel *= pow(0.02, dt); _apply()

func _tap(p: Vector2) -> void:
	var x := p.x + _x
	for i in row.get_child_count():
		var c := row.get_child(i) as Control
		if x >= c.position.x and x <= c.position.x + c.size.x: picked.emit(i); return

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED: _apply()
