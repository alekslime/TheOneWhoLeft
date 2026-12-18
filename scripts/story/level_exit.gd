class_name LevelExit
extends Area3D
# The way to the next place: walk in, the screen goes black, `lines` are said, `next_scene` loads.

@export_file("*.tscn") var next_scene := ""
@export var lines: PackedStringArray = []
## Optional: only works once this fight is won.
@export var after: Encounter


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_enter)


func _on_enter(body: Node3D) -> void:
	if not body.is_in_group("player") or (after and not after.done):
		return
	var level := StoryLevel.of(self)
	if level:
		level.leave(next_scene, lines)
