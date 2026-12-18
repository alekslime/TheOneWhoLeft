class_name DaughterStairs
extends Node
# The Stairway climbs forever until you look down. The daughter stands one floor below, always
# (the loop brings you back over her). Seeing her ends the loop.

@export var loop: LoopTrigger
@export var ghost: Ghost
@export var point: GazePoint
@export var lines: PackedStringArray = ["She waves.", "She has a face after all. She has yours."]


func _ready() -> void:
	point.seen.connect(_on_seen)


func _on_seen() -> void:
	loop.enabled = false
	StoryLevel.of(self).say(lines)
	await get_tree().create_timer(3.0, false).timeout
	ghost.fade(0.0, 3.0)
