class_name Breaker
extends Node
# Counts PowerSwitches. When every one in `switches` is thrown, the power comes on: doors in
# `opens` open, every node in `wakes` gets `running = true` (a MeatLine, say), the fights in `starts`
# begin, and `lines` are said.
# Until then each throw says how many are left (`left_lines`, from the most left down to one).

signal powered

@export var switches: Array[PowerSwitch] = []
@export var opens: Array[KitDoor] = []
@export var wakes: Array[Node] = []
## Fights that begin when the power comes on.
@export var starts: Array[Encounter] = []
@export var lines: PackedStringArray = []
## Said after a throw while some are still off: entry 0 when one is left, 1 when two are, ...
@export var left_lines: PackedStringArray = []

var done := false


func _ready() -> void:
	for s in switches:
		if s:
			s.thrown.connect(_on_thrown)


func left() -> int:
	var n := 0
	for s in switches:
		if s and not s.on:
			n += 1
	return n


func _on_thrown() -> void:
	if done:
		return
	var n := left()
	var level := StoryLevel.of(self)
	if n > 0:
		if level and n - 1 < left_lines.size() and left_lines[n - 1] != "":
			level.say([left_lines[n - 1]])
		return
	_power(true)


func _power(say_it: bool) -> void:
	done = true
	for d in opens:
		d.open()
	for w in wakes:
		if w:
			w.set("running", true)
	var level := StoryLevel.of(self)
	if say_it and level and not lines.is_empty():
		level.say(lines)
	if say_it:                         # after a checkpoint the fights put themselves back
		for e in starts:
			if e:
				e.start()
	powered.emit()


# For checkpoints (story_level.gd).
func checkpoint_state() -> Variant:
	return done


func restore_checkpoint(was: Variant) -> void:
	if was and not done:
		_power(false)
