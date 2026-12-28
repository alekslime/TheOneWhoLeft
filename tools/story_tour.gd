extends Node
# Pictures of the story levels from fixed spots, to check them by eye after an edit.
#   godot --path . res://tools/story_tour.tscn -- out=/some/dir cellar hooks ...
# With `portals` it takes the difficult angles on the portals instead. A view may give a third vector,
# which way is up for the camera, for places walked upside down or on a wall. `clean` hides the HUD, for
# pictures to show, and `fight` lets every encounter in the level begin. `view=mansion:0,1.7,8:0,1.6,-12` adds a spot of your own (camera, looking at).
# `pace=dread` or `pace=fight` shows the level as it looks exploring, or in a fight (story/pace.gd).
# `blink` shows what is only there in the afterimage (space/after_image.gd).
# `set=Guests:state:3` sets a property on the first node of that name first (an UnseenSwap's version, say).

const VIEWS := {        # [camera, looking at]
	"cellar": [[Vector3(0, 1.7, 4.5), Vector3(0, 1.4, -6)], [Vector3(0, 1.7, -3), Vector3(0, 2.2, 9)], [Vector3(-2, 1.7, -8), Vector3(2, 1, -20)],
		[Vector3(5, 1.8, -27), Vector3(5, 0.9, -34)], [Vector3(5, 1.6, -40), Vector3(5, -6, -52)], [Vector3(5, -15.3, -71), Vector3(5, -15.6, -80)]],
	"hooks": [[Vector3(0, 1.7, 7.5), Vector3(0, 1.5, 0)], [Vector3(60, 1.8, 28), Vector3(60, 4, 0)], [Vector3(52, 1.8, -4), Vector3(64, 6, -26)],
		[Vector3(62, 1.8, 18), Vector3(73, 2.5, 16)], [Vector3(44, 1.7, 10), Vector3(14, 2, 10)], [Vector3(30, 3.2, 11), Vector3(14, 2, 9), Vector3(0, -1, 0.3)],
		[Vector3(84, 1.7, -10), Vector3(95, -6, -10)], [Vector3(95, -16.8, -7), Vector3(95, -14, -16), Vector3.DOWN], [Vector3(103, -9, -2), Vector3(95, -9, -10)]],
	"corridor": [[Vector3(0, 1.6, -3), Vector3(0, 1.4, -30)], [Vector3(-0.5, 1.6, -16), Vector3(-12, 1.2, -16)], [Vector3(-4, 1.6, -14), Vector3(-12, 1.0, -18)],
		[Vector3(12, 1.6, -18), Vector3(8, 0.9, -18)], [Vector3(15.9, 1.6, -11), Vector3(15.9, 1.5, -40)], [Vector3(-3.4, 1.6, -26), Vector3(-20, 1.0, -28)],
		[Vector3(4, 1.7, -32), Vector3(16, 1.0, -44)], [Vector3(23, 1.6, -44), Vector3(29.7, 1.6, -45)], [Vector3(200, 1.6, 4.5), Vector3(200, 1.6, -20), Vector3.DOWN]],
	"rooms": [[Vector3(0, 1.7, 5.5), Vector3(2, 1.5, -5)], [Vector3(4.5, 1.7, 3), Vector3(3.5, 1.6, -4)], [Vector3(0, 1.8, 210), Vector3(0, 1.4, 200)], [Vector3(5, 1.7, 203.5), Vector3(5, 1.6, 190)],
		[Vector3(-5, 1.7, 207.5), Vector3(-5, 1.6, 190)], [Vector3(3, 1.7, -196), Vector3(-2, 4, -205)], [Vector3(-3.3, 5, -197), Vector3(2, 4, -205)], [Vector3(0, 1.9, -397.8), Vector3(0, 0.8, -400.3)],
		[Vector3(1.5, 1.7, -396.5), Vector3(-0.5, 5, -400)], [Vector3(0, 1.8, -596), Vector3(0, 0, -600)], [Vector3(0, 4, -600), Vector3(0.6, 0, -600.5)]],
	"abattoir": [[Vector3(0, 1.7, 53), Vector3(0, 1.6, 20)], [Vector3(0, 1.7, 44), Vector3(0, 2, 57)], [Vector3(0, 1.7, 48.5), Vector3(0, 9, 45.5)],
		[Vector3(0, 1.8, 18), Vector3(0, 5, -18)], [Vector3(-3, 1.8, 17), Vector3(8, 12, 4)], [Vector3(-18.5, 1.7, -6), Vector3(-40, 1.6, -6)],
		[Vector3(27, 1.7, -6), Vector3(34, 8, -6)], [Vector3(38, 12.3, -6), Vector3(40, 12.7, -6), Vector3.DOWN], [Vector3(-8, 1.7, -23.5), Vector3(-8, 8, -34)],
		[Vector3(-2.9, 13, -32), Vector3(-2.9, 2, -28.8), Vector3(-1, 0, 0)], [Vector3(16, 1.8, -24.5), Vector3(16, 4, -47)],
		[Vector3(0, 12.3, 5), Vector3(0, 12.6, 30), Vector3.DOWN], [Vector3(0, 12.3, 24), Vector3(0, 12.5, 56), Vector3.DOWN], [Vector3(0, 12.3, 43), Vector3(0, 0, 46), Vector3.DOWN]],
	"mansion": [[Vector3(0, 1.7, 8), Vector3(0, 1.6, -12)], [Vector3(1.5, 1.8, -3.6), Vector3(-3.4, 1.8, -4.2)], [Vector3(5, 1.7, 9.8), Vector3(10, 0.6, 5.5)],
		[Vector3(9.2, 1.3, 8.2), Vector3(10.9, 0.45, 8.7)], [Vector3(5.9, 1.6, 5.5), Vector3(5.9, 1.4, 2)], [Vector3(306, 1.7, -24), Vector3(312, 5, 8)], [Vector3(304, 1.7, 8), Vector3(316, 3, 9.6)],
		[Vector3(0, 1.8, -50), Vector3(0, 3, -43)], [Vector3(0, 1.8, -45.5), Vector3(0, 2, -70)]],
	"breach": [[Vector3(0, 1.8, 28), Vector3(0, 4, 0)], [Vector3(-6, 1.8, 26), Vector3(-14, 6, 22)], [Vector3(16, 1.8, 20), Vector3(16, 1.6, 12)],
		[Vector3(300, 1.7, 6), Vector3(300, 8, -4)], [Vector3(303, 3, 0), Vector3(300, 19.5, 0)], [Vector3(-20, 1.8, 6), Vector3(-20, 6, -16)],
		[Vector3(-20, 8.7, -13.5), Vector3(-20, 7.5, -20)], [Vector3(-20, 8.7, -13.5), Vector3(-20, 7.5, 0)], [Vector3(0, 1.8, -12), Vector3(0, 2, -26)]],
	"blind_spot": [[Vector3(0, 1.7, 3), Vector3(0, 0.4, -22)], [Vector3(-1, 1.7, -19), Vector3(-13.4, 0.5, -24)], [Vector3(-13.4, 1.7, -34.5), Vector3(-13.4, 1.4, -46)],
		[Vector3(60, 1.7, -49), Vector3(59, 1.6, -72)], [Vector3(60, 1.7, -77.6), Vector3(60, 1.2, -84)], [Vector3(60, 1.8, -90), Vector3(60, 1.6, -106)], [Vector3(3.4, 1.6, -26), Vector3(2.8, 1.7, -23)]],
	"lights_out": [[Vector3(0, 1.7, 5), Vector3(-1, 1.2, -6)], [Vector3(0, 1.7, -12), Vector3(1.5, 1.2, -28)], [Vector3(-3, 1.7, -35.7), Vector3(-12, 1.0, -40)],
		[Vector3(-4, 1.7, -44.9), Vector3(6, 1.0, -44.9)], [Vector3(0, 1.8, -60), Vector3(0, 1.5, -80)], [Vector3(0, 1.8, -84.2), Vector3(0, 1.0, -93)],
		[Vector3(0, 1.7, -104.4), Vector3(4, -1, -122)], [Vector3(0, 1.7, -145), Vector3(0, 1.4, -160)], [Vector3(0, 1.8, -176), Vector3(0, 2, -195)], [Vector3(0, 1.7, -204.4), Vector3(0.5, 1.4, -209)]],
	"other_house": [[Vector3(0, 1.7, 3), Vector3(0, 1.1, -2)], [Vector3(0, 1.7, -5.5), Vector3(0, 1.4, -18)], [Vector3(3.2, 1.7, -7), Vector3(7.5, 0.8, -7.6)],
		[Vector3(7.5, 1.7, -14), Vector3(7.5, 1.0, -25)], [Vector3(7.5, 1.8, -28.4), Vector3(7.5, 1.4, -45)], [Vector3(7.5, 1.7, -46.8), Vector3(7.5, 0.7, -54)],
		[Vector3(7.5, 1.7, -58), Vector3(7.5, 1.4, -80)], [Vector3(7.5, 1.8, -96), Vector3(7.5, 1.5, -112)], [Vector3(7.5, 1.7, -119), Vector3(7.5, 1.1, -124)], [Vector3(7.5, 1.7, -128.5), Vector3(7.5, 1.3, -142)]],
	"stairway": [[Vector3(0, 1.7, 15), Vector3(0, 2, 4)], [Vector3(0, 1.6, 5), Vector3(1, 12, -2)], [Vector3(4, 13.8, 2.5), Vector3(0, 6.6, 0)], [Vector3(5.2, 31.7, 4), Vector3(5.2, 31.4, -5)]],
	"plaza": [[Vector3(0, 1.8, 44), Vector3(0, 4, 0)], [Vector3(0, 1.8, 20), Vector3(0, 12, 58)], [Vector3(0, 1.8, 76), Vector3(0, 10, 112)],
		[Vector3(0, 1.8, 92), Vector3(0, 18, 112)], [Vector3(0, 1.8, 86), Vector3(0, 1.2, 76)]],
}


# Portals from the side, close up and far away: where they break if they break.
const PORTALS := {
	"mansion": [[Vector3(-2.2, 1.7, -2.6), Vector3(-3.6, 1.7, -4.4)], [Vector3(-2.9, 1.7, -6.5), Vector3(-3.5, 1.8, -4)], [Vector3(8.9, 1.5, 10.2), Vector3(10.5, 1.2, 7.6)]],
	"hooks": [[Vector3(1.9, 1.7, 1.5), Vector3(0, 1.5, 0)], [Vector3(0.6, 1.7, 0.9), Vector3(-0.6, 1.6, 0)], [Vector3(60, 1.7, 29.8), Vector3(59.3, 1.6, 31)]],
	"cellar": [[Vector3(0.5, 4.7, 12.4), Vector3(-0.4, 4.4, 14)], [Vector3(-6.5, 1.7, -18), Vector3(-8.2, 1.5, -20)]],
}


func _ready() -> void:
	var out := "user://shots"
	var ids: Array = []
	var own := {}
	var clean := "clean" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("view="):
			var v := a.substr(5).split(":")
			own.get_or_add(v[0], []).append([_vec(v[1]), _vec(v[2])])
		elif VIEWS.has(a):
			ids.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	var views: Dictionary = PORTALS if "portals" in OS.get_cmdline_user_args() else VIEWS
	if not own.is_empty():
		views = own
	if ids.is_empty():
		ids = views.keys()
	for id in ids:
		var level: StoryLevel = load("res://scenes/story/%s.tscn" % id).instantiate()
		add_child(level)
		level.player.set_physics_process(false)
		level.player.set_calm(true)
		level.ui.hush()
		level.ui.visible = false
		if "blink" in OS.get_cmdline_user_args():
			level.player.blink.process_mode = Node.PROCESS_MODE_DISABLED
			Blink.after = 0.95
		if clean:
			for hud in get_tree().get_nodes_in_group("hud"):
				hud.hide()
		for a in OS.get_cmdline_user_args():
			if a.begins_with("set="):            # set=Node:property:value, the node found by name
				var kv := a.substr(4).split(":")
				var n := level.find_child(kv[0], true, false)
				if n:
					n.set(kv[1], str_to_var(kv[2]))
					if n.has_method("_show"):
						n.call("_show")
		for a in OS.get_cmdline_user_args():
			if a.begins_with("pace="):          # pace=dread | fight: the look of exploring or of a fight
				level.player.set_calm(false)
				level.player.weapon_manager.visible = false
				if a == "pace=fight" and level.has_node("Pace"):
					level.get_node("Pace")._hurt = 1e6
		if "fight" in OS.get_cmdline_user_args():
			for e in level.find_children("*", "Encounter", true, false):
				e.start()
			var frames := 200                   # fight_frames=N: catch them arriving
			for b in OS.get_cmdline_user_args():
				if b.begins_with("fight_frames="):
					frames = int(b.substr(13))
			for k in frames:
				await get_tree().process_frame
		var cam := Camera3D.new()
		cam.fov = 75
		cam.cull_mask = level.player.camera.cull_mask
		add_child(cam)
		cam.make_current()
		for i in views[id].size():
			var v: Array = views[id][i]
			cam.look_at_from_position(v[0], v[1], v[2] if v.size() > 2 else Vector3.UP)
			level.player.global_position = v[0] - Vector3.UP
			level.player.rotation.y = cam.rotation.y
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


func _vec(text: String) -> Vector3:
	var f := text.split_floats(",")
	return Vector3(f[0], f[1], f[2])
