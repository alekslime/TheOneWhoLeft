class_name Checkpoint
extends Area3D
# Walk in and the level remembers this moment: dying brings you back here. Winning an Encounter
# does the same by itself, so this is for quiet stretches and the last steps before a boss.

var _used := false


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_enter)


func _on_enter(body: Node3D) -> void:
	if _used or not body.is_in_group("player"):
		return
	_used = true
	var level := StoryLevel.of(self)
	if level:
		level.save_checkpoint()


func checkpoint_state() -> Variant:
	return _used


func restore_checkpoint(was_used: Variant) -> void:
	_used = was_used
