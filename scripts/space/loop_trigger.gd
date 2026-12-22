class_name LoopTrigger
extends Area3D
# An impossible loop: when the player walks into this area they are moved to `target`, keeping
# exactly where they stood relative to this node, which way they faced and their momentum. Build
# the two places to look the same and the jump is invisible (a corridor that never ends, stairs
# that only go down). Nothing is rendered, so it costs nothing.
#
# `looped` fires every pass, so a level can change the place a little each time around.

signal looped(count: int)

@export var target: Node3D
@export var enabled := true
@export var max_loops := -1          # -1 = forever; after that the trigger switches itself off

## Said on the first pass, the second, and so on.
@export var lines: PackedStringArray = []
## The way up on the far side, for a loop out of a gravity zone (zero = carried through as it was).
@export var arrive_up := Vector3.ZERO
## A knock on the screen at each pass (0 = none: the loop stays a secret).
@export_range(0.0, 1.0) var jolt := 0.0

var count := 0


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_enter)


func _on_enter(body: Node3D) -> void:
	if not enabled or target == null or not body.has_method("pass_through"):
		return
	body.pass_through.call_deferred(target.global_transform * global_transform.affine_inverse(), arrive_up)
	count += 1
	if max_loops >= 0 and count >= max_loops:
		enabled = false
	var level := StoryLevel.of(self)
	if level and count <= lines.size():
		level.say([lines[count - 1]])
	if jolt > 0.0:
		SpaceFX.jolt(self, jolt)
	looped.emit(count)


# For checkpoints (story_level.gd).
func checkpoint_state() -> Variant:
	return [enabled, count]


func restore_checkpoint(was: Variant) -> void:
	enabled = was[0]
	count = was[1]
