class_name StoryTrigger
extends Area3D
# Says `lines` the first time the player walks in, and tells whoever is listening.

signal entered

@export var lines: PackedStringArray = []
@export var god := false
@export var once := true

var _used := false


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_enter)


func _on_enter(body: Node3D) -> void:
	if not body.is_in_group("player") or (_used and once):
		return
	_used = true
	entered.emit()
	var level := StoryLevel.of(self)
	if level:
		level.say(lines, god)


# For checkpoints (story_level.gd).
func checkpoint_state() -> Variant:
	return _used


func restore_checkpoint(was_used: Variant) -> void:
	_used = was_used
