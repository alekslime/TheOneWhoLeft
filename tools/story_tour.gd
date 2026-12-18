extends Node
# Pictures of the story levels from fixed spots, to check them by eye after an edit.
#   godot --path . res://tools/story_tour.tscn -- out=/some/dir cellar hooks ...

const VIEWS := {        # [camera, looking at]
	"cellar": [[Vector3(0, 1.7, 4.5), Vector3(0, 1.4, -6)], [Vector3(0, 1.7, -3), Vector3(0, 2.2, 9)], [Vector3(-2, 1.7, -8), Vector3(2, 1, -20)],
		[Vector3(5, 1.8, -27), Vector3(5, 0.9, -34)], [Vector3(5, 1.6, -40), Vector3(5, -6, -52)], [Vector3(5, -15.3, -71), Vector3(5, -15.6, -80)]],
	"hooks": [[Vector3(0, 1.7, 7.5), Vector3(0, 1.5, 0)], [Vector3(60, 1.8, 28), Vector3(60, 4, 0)], [Vector3(52, 1.8, -4), Vector3(64, 6, -26)]],
	"corridor": [[Vector3(0, 1.6, -3), Vector3(0, 1.4, -30)], [Vector3(0, 1.6, -8), Vector3(0, 1.4, 5)], [Vector3(-1, 1.6, -5), Vector3(2, 1.5, -8)]],
	"abattoir": [[Vector3(0, 1.8, 18), Vector3(0, 4, -18)], [Vector3(-9, 1.8, -4), Vector3(3, 8, -19)], [Vector3(0, 12, 8), Vector3(0, 12.4, 22)]],
	"mansion": [[Vector3(0, 1.7, 12), Vector3(0, 1.6, -12)], [Vector3(1.5, 1.8, -3.6), Vector3(-3.4, 1.8, -4.2)], [Vector3(5, 1.7, 9.5), Vector3(11, 1, 6)],
		[Vector3(8.6, 1.6, 8.4), Vector3(10.2, 1.36, 8.6)], [Vector3(0, 1.8, -15), Vector3(0, 2, -40)], [Vector3(1.2, 1.5, -29.5), Vector3(0, 1.2, -32)]],
	"breach": [[Vector3(0, 1.8, 28), Vector3(0, 7, -20)], [Vector3(-14, 1.8, -4), Vector3(6, 3, -30)]],
	"stairway": [[Vector3(0, 1.7, 15), Vector3(0, 2, 4)], [Vector3(0, 1.6, 5), Vector3(1, 12, -2)], [Vector3(4, 13.8, 2.5), Vector3(0, 6.6, 0)], [Vector3(5.2, 31.7, 4), Vector3(5.2, 31.4, -5)]],
	"plaza": [[Vector3(0, 1.8, 24), Vector3(0, 3, -10)], [Vector3(-4, 1.8, -20), Vector3(0, 3, -30)], [Vector3(-6, 1.8, 7), Vector3(-14, 2.2, 0)],
		[Vector3(226, 1.8, 0), Vector3(200, 10, 0)], [Vector3(166.5, 1.7, 0), Vector3(161, 1.2, 0)]],
}


func _ready() -> void:
	var out := "user://shots"
	var ids: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif VIEWS.has(a):
			ids.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	for id in ids if not ids.is_empty() else VIEWS.keys():
		var level: StoryLevel = load("res://scenes/story/%s.tscn" % id).instantiate()
		add_child(level)
		level.player.set_physics_process(false)
		level.player.set_calm(true)
		level.ui.hush()
		level.ui.visible = false
		var cam := Camera3D.new()
		cam.fov = 75
		cam.cull_mask = level.player.camera.cull_mask
		add_child(cam)
		cam.make_current()
		for i in VIEWS[id].size():
			var v: Array = VIEWS[id][i]
			cam.look_at_from_position(v[0], v[1])
			level.player.global_position = v[0] - Vector3.UP
			for k in 25:
				await get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			for k in 30:
				await get_tree().process_frame
			print("%s_%d  %.1f ms" % [id, i, (Time.get_ticks_usec() - t0) / 30000.0])
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [out, id, i])
		cam.queue_free()
		level.free()
	get_tree().quit()
