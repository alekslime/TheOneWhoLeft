class_name StoryTrigger
extends Area3D
# Says `lines` the first time the player walks in, and tells whoever is listening. With `after`
# set it keeps quiet until that fight is won.

signal entered

@export var lines: PackedStringArray = []
## Shown small at the top instead of spoken: a key and what it does. {blink} is the key it is on.
@export var note := ""
@export var god := false
@export var once := true
## Optional: says nothing until this fight is won.
@export var after: Encounter
## Gives the player their weapons and full speed back (the end of a calm stretch).
@export var arms := false

var _used := false


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_enter)
	if after:                            # won while you stand here
		after.cleared.connect(func(): get_overlapping_bodies().map(_on_enter))


func _on_enter(body: Node3D) -> void:
	if not body.is_in_group("player") or (_used and once) or (after and not after.done):
		return
	_used = true
	entered.emit()
	var level := StoryLevel.of(self)
	if arms:
		body.set_calm(false)
		if level:
			level.calm = false
	if level:
		level.say(lines, god)
		if note != "":
			level.ui.note(preload("res://menus/menu_kit.gd").keys(note), 6.0)


# For checkpoints (story_level.gd).
func checkpoint_state() -> Variant:
	return _used


func restore_checkpoint(was_used: Variant) -> void:
	_used = was_used
	if arms and _used:
		var level := StoryLevel.of(self)
		if level:
			level.calm = false
			level.player.set_calm(false)
