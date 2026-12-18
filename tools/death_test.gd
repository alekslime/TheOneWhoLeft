extends Node
# The real thing: win a fight, die by damage, press R on the death screen, and see where you are.

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	get_tree().current_scene = null              # so this is not thrown out with the scene
	get_tree().change_scene_to_file("res://scenes/story/cellar.tscn")
	await _wait(1.0)
	var level := get_tree().current_scene as StoryLevel
	level.player.global_position = Vector3(2, 1, -9)
	var fight: Encounter = level.get_node("Shelves/FirstBelievers")
	fight.start()
	while not fight.done:
		await _wait(0.2)
		level.player.current_health = 100.0
		for e in fight.alive:
			if is_instance_valid(e) and not e.is_dead:
				e.take_damage(100000.0)
	for k in 5:
		await _wait(0.4)
		await _shot("note%d" % k)
	var at := (StoryLevel.checkpoint["at"] as Transform3D).origin
	level.player.global_position = Vector3(5, 1, -29)
	await _wait(0.5)
	level.player.take_damage(100000.0)
	await _wait(3.6)
	for o in get_tree().get_nodes_in_group("death_overlay"):
		o._do_restart()
	for k in 6:
		await _wait(0.5)
		await _shot("back%d" % k)
	level = get_tree().current_scene as StoryLevel
	var ok: bool = not level.player.is_dead and level.player.global_position.distance_to(at) < 1.5 \
			and level.get_node("Shelves/FirstBelievers").done and level.player.current_health == level.player.max_health
	print("%s dying goes back to the checkpoint  %s" % ["PASS" if ok else "FAIL", level.player.global_position])
	var menu: Node = level.get_node("PauseMenu")
	menu.toggle_pause()
	await _wait(0.6)
	await _shot("pause")
	menu._on_restart()
	await _wait(1.0)
	level = get_tree().current_scene as StoryLevel
	var fresh: bool = not level.has_checkpoint() and not level.get_node("Shelves/FirstBelievers").done
	print("%s RESTART begins the level again" % ["PASS" if fresh else "FAIL"])
	get_tree().quit(0 if ok and fresh else 1)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			get_viewport().get_texture().get_image().save_png("%s/%s.png" % [a.substr(4), nm])
