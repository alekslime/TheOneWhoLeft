extends RefCounted
# The story's place on disk, so CONTINUE on the title screen survives closing the game: the level
# you were in and its last checkpoint (StoryLevel.checkpoint, all plain values). Written when a
# level begins and at every checkpoint; cleared by BEGIN and by the ending.

const PATH := "user://story.save"
const VERSION := 1

# Benchmarks, tours and tests (res://tools/...) load levels as if played; they must not overwrite
# the player's place. tools/save_test.gd turns this on for itself.
static var allow_tools := false


static func from_tools() -> bool:
	return Array(OS.get_cmdline_args()).any(func(a: String) -> bool: return a.begins_with("res://tools/"))


# A level began, or a checkpoint was reached in it.
static func write(scene: String, checkpoint: Dictionary) -> void:
	if not allow_tools and from_tools():
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("story save: cannot write %s (%s)" % [PATH, error_string(FileAccess.get_open_error())])
		return
	f.store_var({"version": VERSION, "scene": scene, "checkpoint": checkpoint})


# {"scene": ..., "checkpoint": {...}}, or {} when there is nothing to continue.
static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = f.get_var()          # never objects: allow_objects stays off
	if not data is Dictionary or data.get("version") != VERSION:
		return {}
	var scene: String = data.get("scene", "")
	if scene == "" or not ResourceLoader.exists(scene):
		return {}
	if not data.get("checkpoint") is Dictionary:
		data["checkpoint"] = {}
	return data


static func clear() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
