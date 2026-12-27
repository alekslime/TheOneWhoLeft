extends Node
# Opens every level with a real renderer for a few frames, so every shader in it is compiled; check.sh
# fails on any SHADER ERROR in the log. (The headless check never compiles shaders: a typo in one only
# showed up in a screenshot.)
#   godot --path . --rendering-driver opengl3 res://tools/shader_check.tscn [-- part=1/4]   (every fourth level)

const DIRS := ["res://scenes/story/", "res://scenes/levels/"]


func _ready() -> void:
	var n := 0
	var at := 0
	var part := PackedStringArray(["1", "1"])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.trim_prefix("part=").split("/")
	for dir in DIRS:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".tscn"):
				continue
			at += 1
			if at % int(part[1]) != int(part[0]) - 1:
				continue
			var scene: PackedScene = load(dir + f)
			if scene == null:
				continue
			var level := scene.instantiate()
			add_child(level)
			for k in 4:
				await get_tree().process_frame
			level.free()
			await get_tree().process_frame
			n += 1
	print("shaders: opened %d levels" % n)
	get_tree().quit()
