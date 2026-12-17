extends Node
# Smoke test for the whole project: compiles every script and loads (and instantiates) every
# scene, without running the game. Exits with code 1 if anything fails.
#
# Run as a scene (not with --script) so the autoloads exist:
#   godot --headless --path . res://tools/check_project.tscn
#
# tools/check.sh wraps this and also fails on any "SCRIPT ERROR" / "Parse Error" in the log.

const SKIP_DIRS := ["res://.godot", "res://addons", "res://android"]
const SELF := ["res://tools/check_project.tscn", "res://tools/check_project.gd"]

var _failures: PackedStringArray = []


func _ready() -> void:
	var scripts := _find("res://", ["gd"])
	var scenes := _find("res://", ["tscn"])
	for path in scripts:
		if not path in SELF:
			_check_script(path)
	for path in scenes:
		if not path in SELF:
			_check_scene(path)
	print("checked ", scripts.size(), " scripts, ", scenes.size(), " scenes")
	if _failures.is_empty():
		print("OK")
		get_tree().quit(0)
	else:
		for f in _failures:
			printerr("FAIL ", f)
		get_tree().quit(1)


func _check_script(path: String) -> void:
	var s := ResourceLoader.load(path) as GDScript
	if s == null:
		_failures.append("%s: could not load" % path)
	elif not s.can_instantiate():
		_failures.append("%s: does not compile" % path)


func _check_scene(path: String) -> void:
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		_failures.append("%s: could not load" % path)
		return
	var node := packed.instantiate()
	if node == null:
		_failures.append("%s: could not instantiate" % path)
		return
	node.free()


func _find(dir: String, exts: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	if dir.trim_suffix("/") in SKIP_DIRS:
		return out
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_find(dir.path_join(sub), exts))
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in exts:
			out.append(dir.path_join(file))
	return out
