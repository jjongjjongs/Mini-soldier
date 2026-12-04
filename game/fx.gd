extends CanvasLayer
## Screen feedback shared across every scene (autoload): red damage vignette
## when the player is hurt, and a center hitmarker when the player lands a hit.

var _vig: ColorRect
var _hm: HitMarker
var _hurt_t := 0.0
var _flash: ColorRect
var _flash_t := 0.0
var _flash_len := 1.0
var _smoke: ColorRect

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vig = ColorRect.new()
	_vig.color = Color(0.85, 0.06, 0.06, 0.0)
	_vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vig)
	_flash = ColorRect.new(); _flash.color = Color(1, 1, 0.97, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT); _flash.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_flash)
	_smoke = ColorRect.new(); _smoke.color = Color(0.68, 0.69, 0.7, 0.0)
	_smoke.set_anchors_preset(Control.PRESET_FULL_RECT); _smoke.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_smoke)
	_hm = HitMarker.new()
	add_child(_hm)

## 섬광탄: the screen goes white for `secs` (holds, then fades), with a ringing in the ears
func flashbang(secs: float, k: float) -> void:
	if secs > _flash_t: _flash_t = secs; _flash_len = secs
	Sfx.play("flash_ring", lerpf(-14.0, -2.0, k))
	Controls.vibrate(int(80 + 200 * k))

func clear_screen() -> void:
	_flash_t = 0.0; _hurt_t = 0.0

func hurt() -> void:
	_hurt_t = 1.0

func hitmarker() -> void:
	if _hm:
		_hm.pop()

func _process(dt: float) -> void:
	if _hurt_t > 0.0:
		_hurt_t = maxf(0.0, _hurt_t - dt * 2.2)
	if _vig:
		_vig.color.a = _hurt_t * 0.42
	if _flash_t > 0.0: _flash_t = maxf(0.0, _flash_t - dt)
	if _flash: _flash.color.a = clampf(_flash_t / maxf(0.4, _flash_len * 0.5), 0.0, 1.0)
	if _smoke:                                     # the camera inside a smoke cloud: grey out
		var a := 0.0
		var cam := get_viewport().get_camera_3d()
		if cam and not Grenade.smokes.is_empty():
			var now := Time.get_ticks_msec() / 1000.0
			for e in Grenade.smokes:
				if now > float(e[2]): continue
				var d := cam.global_position.distance_to(e[0])
				a = maxf(a, clampf(1.0 - (d - float(e[1]) * 0.6) / (float(e[1]) * 0.5), 0.0, 1.0) * 0.88)
		_smoke.color.a = lerpf(_smoke.color.a, a, minf(1.0, dt * 4.0))
