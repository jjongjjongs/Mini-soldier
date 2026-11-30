class_name DoorUse
extends Node
## the action button on a 제작 map with doors: near a door it reads 문 열기 / 문 닫기, a tap toggles it
var _was := false
func _ready() -> void:
	process_priority = 100                 # after the mode has set its own action label this frame
func _process(_dt: float) -> void:
	var sc := get_tree().current_scene
	var pl = sc.get("player") if sc else null
	if pl == null or not is_instance_valid(pl) or not pl.alive:
		_was = Controls.act_held; return
	if Controls.act_label != "" and not Controls.act_label.begins_with("문"):
		_was = Controls.act_held; return     # (설치 / 해체 come first)
	var d := Door.nearest((pl as Node3D).global_position, 2.2)
	if d == null:
		if Controls.act_label.begins_with("문"): Controls.act_label = ""
		_was = Controls.act_held; return
	Controls.act_label = "문 닫기" if d.target > 0.5 else "문 열기"
	if Controls.act_held and not _was: d.set_target(0.0 if d.target > 0.5 else 1.0, true)
	_was = Controls.act_held
