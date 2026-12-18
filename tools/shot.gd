extends Node
# Opens a scene, waits, saves a screenshot, quits. For checking visual work from the command line:
#   godot --path . --resolution 1280x720 res://tools/shot.tscn -- scene=res://menus/TitleMenu.tscn wait=3 out=/tmp/title.png
# Several shots of one run: shots=2,4,6 (seconds) saves out_2.png, out_4.png ...

var _args := {"scene": "", "wait": "3", "out": "user://shot.png", "shots": ""}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		if kv.size() == 2:
			_args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	var scene: Node = load(_args["scene"]).instantiate()
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var times: PackedStringArray = _args["shots"].split(",", false) if _args["shots"] != "" else PackedStringArray([_args["wait"]])
	var waited := 0.0
	for t in times:
		await get_tree().create_timer(float(t) - waited, true, false, true).timeout
		waited = float(t)
		await RenderingServer.frame_post_draw
		var out: String = _args["out"]
		if times.size() > 1:
			out = out.get_basename() + "_" + t + "." + out.get_extension()
		get_viewport().get_texture().get_image().save_png(out)
		print("saved ", out)
	get_tree().quit()
