extends Node
# CONTINUE after closing the game: win the Cellar's first fight (a checkpoint), forget everything in
# memory as a fresh start would, continue from disk, and see where you are. Then the title screen
# offers CONTINUE, BEGIN takes it away, and the ending clears it. A real save is put back after.
#   godot --path . res://tools/save_test.tscn

const StorySave := preload("res://scripts/story/story_save.gd")
var fails := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var backup := FileAccess.get_file_as_bytes(StorySave.PATH) if FileAccess.file_exists(StorySave.PATH) else PackedByteArray()
	StorySave.allow_tools = true
	StorySave.clear()
	get_tree().current_scene = null              # so this is not thrown out with the scene

	get_tree().change_scene_to_file("res://scenes/story/cellar.tscn")
	await _wait(1.0)
	var level := get_tree().current_scene as StoryLevel
	var saved := StorySave.read()
	_check("entering a level saves it", saved.get("scene") == level.scene_file_path and saved["checkpoint"].is_empty(), str(saved))

	level.player.global_position = Vector3(2, 1, -9)
	var fight: Encounter = level.get_node("Shelves/FirstBelievers")
	fight.start()
	while not fight.done:
		await _wait(0.2)
		level.player.current_health = 100.0
		for e in fight.alive:
			if is_instance_valid(e) and not e.is_dead:
				e.take_damage(100000.0)
	await _wait(2.0)
	_check("the fight gave a checkpoint", level.has_checkpoint())
	var at := (StoryLevel.checkpoint["at"] as Transform3D).origin
	saved = StorySave.read()
	_check("the checkpoint is on disk", saved.get("checkpoint", {}).get("at") is Transform3D \
			and (saved["checkpoint"]["at"] as Transform3D).origin.distance_to(at) < 0.01, str(saved.get("checkpoint", {}).get("at")))

	# Closing the game: nothing is left in memory but the file.
	level.player.global_position = Vector3(5, 1, -29)
	StoryLevel.checkpoint = {}
	get_tree().change_scene_to_file("res://menus/TitleMenu.tscn")
	await _wait(0.8)
	var title: Node = get_tree().current_scene
	var cont: Button = _button(title, "CONTINUE")
	_check("the title screen offers CONTINUE", cont != null)
	if cont:
		cont.pressed.emit()
		await _wait(2.5)
		level = get_tree().current_scene as StoryLevel
		_check("CONTINUE goes back to the level", level != null and level.scene_file_path == "res://scenes/story/cellar.tscn", str(get_tree().current_scene))
		if level:
			_check("and to the checkpoint", level.player.global_position.distance_to(at) < 1.5, str(level.player.global_position))
			_check("with the fight already won", level.get_node("Shelves/FirstBelievers").done)

	# BEGIN starts over: nothing to continue.
	get_tree().change_scene_to_file("res://menus/TitleMenu.tscn")
	await _wait(0.8)
	var begin: Button = _button(get_tree().current_scene, "BEGIN")
	begin.pressed.emit()
	await _wait(0.3)
	_check("BEGIN clears the save", StorySave.read().is_empty())

	# The ending clears it too.
	StorySave.write("res://scenes/story/plaza.tscn", {})
	get_tree().change_scene_to_file("res://scenes/levels/ending.tscn")
	await _wait(0.5)
	_check("the ending clears the save", StorySave.read().is_empty())

	StorySave.clear()
	if not backup.is_empty():
		FileAccess.open(StorySave.PATH, FileAccess.WRITE).store_buffer(backup)
	print("RESULT %d failed" % fails)
	get_tree().quit(1 if fails else 0)


func _button(root: Node, text: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false):
		if b.text.to_upper() == text and b.is_visible_in_tree():
			return b
	return null


func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s  %s" % ["PASS" if ok else "FAIL", what, detail])
	if not ok:
		fails += 1


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
