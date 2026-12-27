class_name Abyss
extends Area3D
# Nothing to stand on. Whoever falls in is back at `back_to`, facing the way it does.

@export var back_to: Node3D
@export var lines: PackedStringArray = []

var _falls := 0


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_enter)


func _on_enter(body: Node3D) -> void:
	if back_to == null:
		return
	if not body.is_in_group("player"):
		if body.has_meta("home"):                # an enemy: where it came from
			body.set_deferred("global_position", body.get_meta("home"))
		return
	body.velocity = Vector3.ZERO
	body.set_deferred("global_transform", back_to.global_transform)
	body.reset_physics_interpolation.call_deferred()
	SpaceFX.jolt(self, 0.7)
	if GameManager.juice:
		GameManager.juice.play("land", 0.0, 0.7)
	var level := StoryLevel.of(self)
	if level and _falls < lines.size():
		level.say([lines[_falls]])
	_falls += 1
