extends Node
# Your own body must never be in front of your own eyes. Looks up, ahead and down with the
# player's real camera in every story level, with the body shown and hidden, and compares.
#   godot --path . res://tools/body_test.tscn -- out=/some/dir

func _ready() -> void:
	var out := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	var failed := 0
	for id in ["cellar", "hooks", "corridor", "rooms", "lights_out", "abattoir", "mansion", "breach", "blind_spot", "other_house", "stairway", "plaza"]:
		var level: StoryLevel = load("res://scenes/story/%s.tscn" % id).instantiate()
		add_child(level)
		level.ui.hide()
		for c in level.find_children("*", "CanvasLayer", true, false):
			c.hide()                         # the grain would differ from frame to frame
		for k in 60:
			await get_tree().process_frame
		var cam: Camera3D = level.player.camera
		var body: Node3D
		for c in level.player.get_children():
			if c.get_script() and c.get_script().resource_path.ends_with("the_one.gd"):
				body = c
		level.player.set_physics_process(false)
		get_tree().paused = true
		for pitch in [-80, -50, 0, 50, 80]:
			level.player.get_node("Head").rotation.x = deg_to_rad(pitch)
			var pics := []
			for shown in [true, false, false]:
				body.visible = shown
				for k in 6:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				pics.append(get_viewport().get_texture().get_image())
			var diff := 0
			for y in range(0, pics[0].get_height(), 8):
				for x in range(0, pics[0].get_width(), 8):
					var a: Color = pics[0].get_pixel(x, y)
					var b: Color = pics[1].get_pixel(x, y)
					var c: Color = pics[2].get_pixel(x, y)
					if _far(b, c) < 0.02 and _far(a, b) > 0.06:      # not a flickering candle
						diff += 1
			var part: float = diff * 6400.0 / (pics[0].get_width() * pics[0].get_height())
			print("%s %d: %.1f%% mask %d" % [id, pitch, part, (cam.cull_mask >> 13) & 1])
			if part > 20.0:                      # lamps that flicker make up to a tenth
				failed += 1
			pics[0].save_png("%s/%s_%d.png" % [out, id, pitch])
			pics[1].save_png("%s/%s_%d_without.png" % [out, id, pitch])
		get_tree().paused = false
		level.free()
	print("RESULT %d failed" % failed)
	get_tree().quit(1 if failed else 0)


func _far(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
