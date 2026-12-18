extends Node
# Goes through the House the way the story does: in at the door, look at everything, the bed, down.

func _ready() -> void:
	var house: Node3D = load("res://scenes/levels/house.tscn").instantiate()
	get_tree().root.add_child.call_deferred(house)
	await house.ready
	get_tree().current_scene = house
	var ok := true
	await _wait(1.0)
	for id in ["letters", "swing", "door"]:
		house._gaze.seen.emit(id)
	house._player.global_position = Vector3(0, 1, -2.0)
	await _wait(5.0)
	ok = _check("he comes in", house.part == house.Part.INSIDE) and ok
	for id in house.THINGS:
		house._gaze.seen.emit(id)
	for i in 80:
		if house.part == house.Part.OPEN:
			break
		await _wait(0.5)
	ok = _check("the bedroom opens", house.part == house.Part.OPEN) and ok
	for i in 120:                        # everything he said first, then look at the bed
		if not house._ui.is_talking():
			break
		await _wait(0.5)
	house._gaze.seen.emit("bed")
	await _wait(15.0)
	ok = _check("it has found him", house.part == house.Part.SEEN) and ok
	house._player.global_position = Vector3(10.0, -4.2, -6.1)
	await _wait(8.0)
	var now := get_tree().current_scene
	ok = _check("down into the Cellar", now is StoryLevel and now.title == "THE CELLAR") and ok
	print("RESULT %s" % ("0 failed" if ok else "failed"))
	get_tree().quit(0 if ok else 1)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _check(what: String, good: bool) -> bool:
	print("%s %s" % ["PASS" if good else "FAIL", what])
	return good
