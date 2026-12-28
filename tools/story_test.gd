extends Node
# Plays the story levels from start to exit with a walking player and real physics: every door,
# loop, portal, gravity change and fight on the way has to work. Enemies are killed as they come.
#   godot --path . res://tools/story_test.tscn -- [cellar hooks ...]
# With `die` the player also dies after every fight and before every boss, and goes on from the
# checkpoint.
# A long level can be played in parts, at the same time: lights_out.1 lights_out.2 ... (PARTS says where
# each part begins).
# Prints PASS/FAIL per check and "RESULT n failed".

const ALL := ["cellar", "hooks", "corridor", "rooms", "lights_out", "abattoir", "mansion", "breach", "blind_spot", "other_house", "stairway", "plaza"]

const PARTS := {
	"lights_out": [Vector3.INF, Vector3(0, 1, -61.5), Vector3(0, 1, -101.4), Vector3(0, 1, -176.6)],
	"other_house": [Vector3.INF, Vector3(7.5, 1, -58)],
}

var level: StoryLevel
var player: CharacterBody3D
var fails := 0
var killing := true
var dying := false
var met := {}                        # encounter -> most enemies alive at once


func _ready() -> void:
	var ids := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return not a.contains("="))   # out=... is not a level
	dying = ids.has("die")
	ids.erase("die")
	for asked: String in ids if not ids.is_empty() else ALL:
		var id := asked.get_slice(".", 0)
		var part := int(asked.get_slice(".", 1)) if asked.contains(".") else 0
		print("== " + asked)
		StoryLevel.checkpoint = {}
		_load("res://scenes/story/%s.tscn" % id)
		met.clear()
		await _frames(20)
		_static_checks()
		if part == 0 and PARTS.has(id):
			for k in PARTS[id].size():
				await call("_%s_%d" % [id, k + 1])
		elif part > 0:
			if PARTS[id][part - 1] != Vector3.INF:
				player.global_position = PARTS[id][part - 1]
				await _frames(30)
			await call("_%s_%d" % [id, part])
			if part < PARTS[id].size():
				level.free()
				await _frames(3)
				continue
		else:
			await call("_" + id)
		_check("the exit was taken", level.leaving, str(player.global_position))
		_check("the next scene exists", _next_ok())
		level.free()
		await _frames(3)
	print("RESULT %d failed" % fails)
	get_tree().quit(1 if fails else 0)


func _load(path: String) -> void:
	level = load(path).instantiate()
	add_child(level)
	player = level.player
	player.set_process_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# What dying does: the scene again from the file, and then whatever the checkpoint says.
func _die(where: String) -> void:
	if not dying:
		return
	var saved := StoryLevel.checkpoint.duplicate()
	_check("%s: there is a checkpoint" % where, level.has_checkpoint())
	if not level.has_checkpoint():
		return
	var path := level.scene_file_path
	level.free()
	await _frames(3)
	_load(path)
	await _frames(30)
	var at: Vector3 = (saved["at"] as Transform3D).origin
	_check("%s: back where it was" % where, player.global_position.distance_to(at) < 2.0, "%s, not %s" % [player.global_position, at])
	_check("%s: the same way up" % where, player.grav_frame.y.dot((saved["grav_frame"] as Basis).y) > 0.99, str(player.grav_frame.y))
	var wrong := ""
	for n in saved["nodes"]:
		var node := level.get_node(n)
		if not node is Checkpoint and not node is Portal and str(node.checkpoint_state()) != str(saved["nodes"][n]):
			wrong += " %s %s, was %s" % [n, node.checkpoint_state(), saved["nodes"][n]]
	_check("%s: nothing forgotten" % where, wrong == "", wrong)


func _check(what: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + what + ("  " + info if info and not ok else ""))
	if not ok:
		fails += 1


func _next_ok() -> bool:
	for x: LevelExit in level.find_children("*", "LevelExit", true, false):
		if not ResourceLoader.exists(x.next_scene):
			return false
	return true


func _static_checks() -> void:
	var space := level.get_world_3d().direct_space_state
	for f: AfterFigure in level.find_children("*", "AfterFigure", true, false):
		var at := f.global_position
		var on := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 0.8)
		on.exclude = [player.get_rid()]
		var tall := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.UP * (2.1 if f.pose in ["stand", "walk"] else 1.05))
		tall.exclude = [player.get_rid()]
		_check("%s stands where somebody could" % level.get_path_to(f), not space.intersect_ray(on).is_empty() and space.intersect_ray(tall).is_empty(), "%s %s" % [f.pose, at])
	for e: Encounter in level.find_children("*", "Encounter", true, false):
		for id in e.enemies:
			if Encounter.entry(id).is_empty():
				_check("%s knows '%s'" % [e.name, id], false)
		for m: Node3D in e.find_children("*", "Marker3D", false, false):
			if m.get_child_count() > 0:     # something hangs there (a carcass on a hook): they drop out of it
				var clear := PhysicsRayQueryParameters3D.create(m.global_position + Vector3.UP * 1.2, m.global_position)
				var down := PhysicsRayQueryParameters3D.create(m.global_position, m.global_position + Vector3.DOWN * 12.0)
				_check("%s: %s is open air over a floor" % [e.name, m.name], space.intersect_ray(clear).is_empty() and not space.intersect_ray(down).is_empty(), str(m.global_position))
				continue
			var q := PhysicsRayQueryParameters3D.create(m.global_position + Vector3.UP * 1.2, m.global_position + Vector3.DOWN)
			_check("%s: %s stands on a floor, not in a wall" % [e.name, m.name], space.intersect_ray(q).get("position", Vector3.INF).distance_to(m.global_position) < 0.3, str(m.global_position))


func _physics_process(_delta: float) -> void:
	if level == null or not is_instance_valid(level) or not killing:
		return
	player.current_health = player.max_health
	for e: Encounter in level.find_children("*", "Encounter", true, false):
		met[e.name] = maxi(met.get(e.name, 0), e.alive.size())
		for enemy in e.alive:
			if is_instance_valid(enemy) and enemy.is_inside_tree() and not enemy.get("is_dead"):
				enemy.remove_meta(&"ward")      # stitched, or one of five: combat_test.gd tries those
				enemy.take_damage(100000.0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _face(at: Vector3) -> void:
	var to: Vector3 = player.grav_frame.inverse() * (at - player.camera.global_position)
	player.global_basis = player.grav_frame * Basis(Vector3.UP, atan2(-to.x, -to.z))
	player.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	player.head.rotation.x = player.pitch


# Walk to `at`; gives up after `secs`.
func _go(at: Vector3, secs := 12.0, stop := func(): return false) -> bool:
	var t := 0.0
	while t < secs:
		var inv: Basis = player.grav_frame.inverse()
		var to: Vector3 = inv * (at - player.global_position)
		to.y = 0.0
		if stop.call():
			for i in 12:                     # a step clear of the doorway
				var on: Vector3 = -player.global_basis.z * 5.0
				player.velocity = on + player.grav_frame.y * player.velocity.dot(player.grav_frame.y)
				await get_tree().physics_frame
			return true
		if to.length() < 0.6:
			return true
		var d := to.normalized() * 6.0
		player.global_basis = player.grav_frame * Basis(Vector3.UP, atan2(-d.x, -d.z))
		player.velocity = player.grav_frame * Vector3(d.x, (inv * player.velocity).y, d.z)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return false


func _route(points: Array) -> void:
	for p in points:
		if not await _go(p):
			_check("reached %s" % p, false, "stuck at %s" % player.global_position)
			return


func _won(nm: String, secs := 20.0) -> void:
	var e: Encounter = level.find_child(nm, true, false)
	var t := 0.0
	while not e.done and t < secs:
		await _frames(10)
		t += 10.0 / Engine.physics_ticks_per_second
	_check("%s won (%d enemies)" % [nm, e.enemies.size()], e.done and met.get(nm, 0) > 0, "started %s, alive %s" % [e.running, e.alive])
	await _frames(80)                       # doors
	if e.checkpoint:
		await _die(nm)


# Walk to `at` while looking at `look` (backwards, say); gives up after `secs`.
func _back_to(at: Vector3, look: Vector3, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		var inv: Basis = player.grav_frame.inverse()
		var to: Vector3 = inv * (at - player.global_position)
		to.y = 0.0
		if to.length() < 0.6:
			return true
		_face(look)
		var d := to.normalized() * 4.0
		player.velocity = player.grav_frame * Vector3(d.x, (inv * player.velocity).y, d.z)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return false


func _stare(at: Vector3, secs: float) -> void:
	for i in int(secs * Engine.physics_ticks_per_second):
		_face(at)
		await get_tree().physics_frame


func _cellar() -> void:
	await _route([Vector3(0, 1, 4)])
	await _go(Vector3(0, 4, 14), 6.0, func(): return player.global_position.z < -10)
	_check("the stairs up lead back into the cellar", player.global_position.z < -10 and player.global_position.y < 2.0, str(player.global_position))
	await _go(Vector3(-6, 1, -19.8))
	await _route([Vector3(-6.3, 1, -8.5), Vector3(2, 1, -9)])
	await _won("FirstBelievers")
	await _route([Vector3(2, 1, -23.5), Vector3(5, 1, -24), Vector3(5, 1, -29), Vector3(2, 1, -30)])
	await _won("Guests")
	# The dig: the end comes no nearer, and the House is on the other side of it.
	await _route([Vector3(9, 1, -31), Vector3(13, 1, -31)])
	var fov0: float = player.camera.fov
	await _route([Vector3(24, 1, -31)])
	_check("the end gets no nearer (the view widens)", player.camera.fov > fov0 + 10.0, "%.0f -> %.0f" % [fov0, player.camera.fov])
	await _route([Vector3(33.4, 1, -31)])
	await _stare(Vector3(35.2, 1.3, -31), 2.5)
	_check("the wallpaper through the crack is seen", not level.gaze.is_on("Dig/Wallpaper"))
	await _route([Vector3(12, 1, -31), Vector3(6, 1, -33)])
	await _route([Vector3(2, 1, -37), Vector3(5, 1, -38.5)])
	var loop: Portal = level.find_child("Loop", true, false)
	await _go(Vector3(5, 1, -76), 30.0)
	_check("the stairs down loop three times", loop.count == 3, str(loop.count))
	await _go(Vector3(5, 1, -80), 4.0, func(): return level.leaving)


func _hooks() -> void:
	await _go(Vector3(0, 1, -2), 4.0, func(): return player.global_position.x > 30)
	_check("the larder opens into the great hall", player.global_position.x > 30, str(player.global_position))
	await _route([Vector3(60, 1, 25)])
	await _die("the great hall")
	await _route([Vector3(60, 1, 17)])
	await _won("Ambush1")
	# The tunnel that turns over.
	var roll: GravityZone = level.find_child("Roll", true, false)
	await _route([Vector3(55, 1, 9.2), Vector3(44, 1, 9.6)])
	await _go(Vector3(13.6, 2, 10), 25.0, func(): return level.find_child("TunnelSwitch", true, false).on)
	_check("the tunnel switch is thrown", level.find_child("TunnelSwitch", true, false).on, str(player.global_position))
	_check("the tunnel turned over at least once", roll.angle != 0.0 or player.grav_frame.y.y < 0.9, str(roll.angle))
	await _won("Ambush2")
	await _go(Vector3(50, 2, 10), 30.0, func(): return player.global_position.x > 45.0)
	await _frames(90)
	_check("out of the tunnel the right way up", player.grav_frame.y.y > 0.99, str(player.grav_frame.y))
	# The heap: step off the bridge, round to the underside, out through the drain.
	await _route([Vector3(52, 1, 10), Vector3(60, 1, -4), Vector3(71.5, 1, -9), Vector3(76, 1, -10), Vector3(90, 1, -10), Vector3(93, 1, -10)])
	await _go(Vector3(97, 1, -10), 3.0, func(): return player.global_position.x > 93.8)
	await _frames(90)
	_check("landed on the heap", player.is_on_floor() and player.global_position.y < -1.0 and player.global_position.y > -4.5, str(player.global_position))
	var c := Vector3(95, -9, -10)
	var round: Array = []
	for deg in [50.0, 100.0, 140.0, 175.0]:
		round.append(c + Vector3(0, cos(deg_to_rad(deg)), -sin(deg_to_rad(deg))) * 6.5)
	await _route(round)
	_check("upside down under the heap", player.grav_frame.y.y < -0.9, str(player.grav_frame.y))
	_check("the heap switch is thrown", level.find_child("HeapSwitch", true, false).on, str(player.global_position))
	await _won("Ambush3")
	_check("the far door is open", level.find_child("WayOut", true, false).is_open)
	await _go(c + Vector3(0, cos(deg_to_rad(140.0)), sin(deg_to_rad(140.0))) * 6.5, 8.0, func(): return player.global_position.x < 85)
	await _frames(30)
	_check("the drain throws you out by the door, the right way up", player.global_position.x < 85 and player.grav_frame.y.y > 0.99, "%s %s" % [player.global_position, player.grav_frame.y])
	await _route([Vector3(76, 1, -10), Vector3(71.5, 1, -9), Vector3(60, 1, -20), Vector3(60, 1, -26)])
	await _go(Vector3(60, 1, -33), 6.0, func(): return player.global_position.x < 30)
	_check("and out of the other side of the larder", player.global_position.x < 30, str(player.global_position))
	await _go(Vector3(0, 1, -10.5), 4.0, func(): return level.leaving)


func _corridor() -> void:
	var back := Vector3(0, 1.5, 5)               # look up the hall, away from every door
	var state := func(id: String) -> int: return level.get_node("Corridor/%sDoor" % id).state
	# The mail room is open; the letters pile up while you are not looking.
	await _route([Vector3(0, 1, -16), Vector3(-4, 1, -16), Vector3(-11, 1, -16)])
	await _stare(Vector3(-12.6, 0.9, -15.8), 1.6)
	await _stare(Vector3(-3, 1.0, -16), 0.4)
	_check("the letters piled up", level.get_node("MailRoom/Piles").state > 0, str(level.get_node("MailRoom/Piles").state))
	await _route([Vector3(-4, 1, -16), Vector3(0, 1, -16), Vector3(0, 1, -18)])
	await _stare(back, 1.0)
	_check("the mail room has gone and the archive is open", state.call("Mail") == 1 and state.call("Archive") == 1, "%s %s" % [state.call("Mail"), state.call("Archive")])
	# The archive: the count, and the aisle with no end.
	await _route([Vector3(0, 1, -21), Vector3(4, 1, -21), Vector3(12, 1, -18), Vector3(15.9, 1, -18)])
	var north: Portal = level.find_child("AisleNorth", true, false)
	await _go(Vector3(15.9, 1, -40), 8.0, func(): return north.count > 0)
	_check("the aisle comes round again", north.count > 0 and player.global_position.z > -12, str(player.global_position))
	await _route([Vector3(15.9, 1, -21.5)])
	await _stare(Vector3(16.95, 1.25, -22), 1.6)
	await _route([Vector3(15.9, 1, -18), Vector3(12, 1, -18), Vector3(4, 1, -21), Vector3(0, 1, -21), Vector3(0, 1, -23)])
	await _stare(back, 1.0)
	_check("the archive has gone and the cell is open", state.call("Archive") == 2 and state.call("Cell") == 1, "%s %s" % [state.call("Archive"), state.call("Cell")])
	# The cell: look away and there are more of them.
	await _route([Vector3(0, 1, -27), Vector3(-4.2, 1, -27)])
	await _stare(Vector3(-4.6, 0.7, -28.0), 1.2)
	await _stare(Vector3(0, 1.5, -27), 0.8)
	_check("the cell is one of many", level.get_node("Cell/CellWall").state == 1)
	await _route([Vector3(-12, 1, -26), Vector3(-21.5, 1, -26)])
	await _stare(Vector3(-22.6, 0.75, -27.5), 1.6)
	await _route([Vector3(-12, 1, -26), Vector3(-3.5, 1, -26.5), Vector3(0, 1, -27), Vector3(0, 1, -29)])
	await _stare(back, 1.0)
	_check("the cell has gone and the canteen is open", state.call("Cell") == 2 and state.call("Canteen") == 1, "%s %s" % [state.call("Cell"), state.call("Canteen")])
	# The canteen, and a gun again.
	await _route([Vector3(0, 1, -31), Vector3(3, 1, -31), Vector3(5, 1, -31)])
	_check("armed for the canteen", not player.calm and not level.calm)
	await _route([Vector3(7.5, 1, -33)])
	await _won("Supper")
	await _won("Seconds")
	await _route([Vector3(20.5, 1, -45), Vector3(23, 1, -45), Vector3(27.5, 1, -45)])
	await _stare(Vector3(29.7, 1.6, -45), 1.6)
	await _route([Vector3(25.8, 1, -46)])
	await _go(Vector3(25.8, 1, -52), 5.0, func(): return player.global_position.x > 150)
	_check("the pantry opens into the hall, upside down", player.global_position.x > 150 and player.grav_frame.y.y < -0.9, "%s %s" % [player.global_position, player.grav_frame.y])
	# The way out is behind you.
	var loop: LoopTrigger = level.get_node("Upside/Loop")
	await _go(Vector3(200, 2, -300), 60.0, func(): return loop.count >= 2 and player.global_position.z < -20)
	_check("the corridor goes on", loop.count >= 2, str(loop.count))
	await _frames(5)
	var door: BehindYou = level.get_node("Upside/BehindYou")
	var gap := door.global_position.z - player.global_position.z
	_check("the door is behind you", gap > 4.0 and gap < 9.0, str(gap))
	await _stare(door.global_position + Vector3.UP * 1.5, 0.5)
	_check("it stays when you turn round", not loop.enabled)
	await _go(door.global_position + Vector3(0, 0, 2), 12.0, func(): return level.leaving)


func _abattoir() -> void:
	# The intake: the way in heals over while you look ahead.
	await _route([Vector3(0, 1, 40), Vector3(0, 1, 31)])
	_check("the way in has healed over", level.find_child("WayIn", true, false).state == 1)
	await _won("IntakeFight")
	await _route([Vector3(0, 1, 17), Vector3(2.5, 1, 11)])
	await _won("FloorFight")
	# The cold store: the far wall moves back each time you look away.
	await _route([Vector3(-3, 1, 2), Vector3(-11, 1, -3), Vector3(-11, 1, -6), Vector3(-16, 1, -6), Vector3(-20, 1, -6)])
	var far: UnseenSwap = level.find_child("FarWall", true, false)
	for x in [-25.0, -33.0, -41.0, -49.0]:
		await _route([Vector3(x, 1, -6)])
		await _stare(Vector3(-15, 1.5, -6), 0.7)
	_check("the cold store grew four times", far.state == 4, str(far.state))
	await _route([Vector3(-59.6, 1, -6)])
	_check("the cold switch is thrown", level.find_child("ColdSwitch", true, false).on)
	await _won("ColdFight")
	# The boiler: all the way round the inside of the drum.
	await _route([Vector3(-20, 1, -6), Vector3(-14, 1, -6), Vector3(-11, 1, -3.5), Vector3(11, 1, -4), Vector3(11, 1, -6), Vector3(25, 1, -6), Vector3(28, 1, -6)])
	var c := Vector3(33, 7, -6)
	var round: Array = []
	for k in [[45.0, 34.0], [90.0, 35.0], [135.0, 36.0], [180.0, 38.5]]:
		var a2 := deg_to_rad(k[0])
		round.append(Vector3(k[1], c.y, c.z) + Vector3(0, -cos(a2), sin(a2)) * 6.0)
	await _route(round)
	_check("upside down at the top of the drum", player.grav_frame.y.y < -0.9, str(player.grav_frame.y))
	_check("the boiler switch is thrown", level.find_child("BoilerSwitch", true, false).on)
	await _won("BoilerFight")
	round.reverse()
	await _route(round.slice(1) + [Vector3(28, 1, -6), Vector3(20, 1, -6), Vector3(11, 1, -6)])
	_check("back on the floor", player.grav_frame.y.y > 0.99, str(player.grav_frame.y))
	# The sorting room: the west wall, the ceiling, then down the east wall to the switch.
	var cz := -28.8
	await _route([Vector3(11, 1, -12), Vector3(-8, 1, -15), Vector3(-8, 1, -21), Vector3(-8, 1, -25)])
	await _go(Vector3(-13.6, 1, cz), 6.0, func(): return player.grav_frame.y.x > 0.9)
	_check("on the west wall", player.grav_frame.y.x > 0.9, str(player.grav_frame.y))
	await _go(Vector3(-13.2, 15.5, cz), 8.0, func(): return player.grav_frame.y.y < -0.9)
	await _frames(40)
	_check("on the ceiling", player.grav_frame.y.y < -0.9, str(player.grav_frame.y))
	await _go(Vector3(-2.6, 15.5, cz), 8.0, func(): return player.grav_frame.y.x < -0.9)
	await _frames(40)
	_check("on the east wall", player.grav_frame.y.x < -0.9, str(player.grav_frame.y))
	await _frames(40)
	await _go(Vector3(-2.6, 8.5, cz), 6.0, func(): return level.find_child("SortSwitch", true, false).on)
	_check("the sorting switch is thrown", level.find_child("SortSwitch", true, false).on, str(player.global_position))
	await _go(Vector3(-2.6, 3.0, cz), 4.0, func(): return player.grav_frame.y.y > 0.9)
	await _frames(90)
	_check("dropped back onto the floor", player.grav_frame.y.y > 0.99 and player.global_position.y < 1.5, "%s %s" % [player.grav_frame.y, player.global_position])
	await _won("SortFight")
	_check("the power is on", level.find_child("Breaker", true, false).done)
	_check("the line is running", level.find_child("MeatLine", true, false).running)
	# The workshop: three waves.
	await _route([Vector3(-6, 1, -25), Vector3(-8, 1, -21), Vector3(-8, 1, -16), Vector3(8, 1, -16), Vector3(8, 1, -21), Vector3(8, 1, -24.5), Vector3(14, 1, -27)])
	await _won("Work1")
	await _won("Work2")
	await _won("Work3")
	# Up the wall, over the ceiling, and back over the intake upside down.
	await _route([Vector3(8, 1, -24.5), Vector3(8, 1, -21), Vector3(8, 1, -16), Vector3(0, 1, -14)])
	await _go(Vector3(0, 1, -19.4), 4.0, func(): return player.grav_frame.y.z > 0.9)
	await _frames(40)
	_check("the wall is a floor", player.grav_frame.y.z > 0.9, str(player.grav_frame.y))
	await _go(Vector3(0, 20, -19), 6.0, func(): return player.grav_frame.y.y < -0.9)
	_check("then the ceiling is", player.grav_frame.y.y < -0.9, "%s %s" % [player.grav_frame.y, player.global_position])
	await _frames(60)
	await _go(Vector3(1, 13, -12))
	await _won("FromBelow")
	_check("standing on the ceiling", player.global_position.y > 11.5, str(player.global_position))
	await _route([Vector3(0, 13, 17), Vector3(0, 13, 22), Vector3(0, 13, 27)])
	_check("through the door into the barracks, still upside down", player.global_position.z > 24 and player.grav_frame.y.y < -0.9, "%s %s" % [player.grav_frame.y, player.global_position])
	await _won("Barracks")
	await _go(Vector3(0, 13, 55.6), 10.0, func(): return level.leaving)


func _mansion() -> void:
	await _go(Vector3(0, 1, -40), 10.0, func(): return player.global_position.z > 9.0 and level.get_node("Gallery/NorthEnd").count > 0)
	_check("the hall goes on", player.global_position.z > 5.0, str(player.global_position))
	await _route([Vector3(0, 1, 7), Vector3(6.3, 1, 7), Vector3(6.3, 1, 4.5)])
	await _go(Vector3(6.3, 1, 0), 4.0, func(): return player.global_position.x > 200)
	_check("the wardrobe makes you small", player.global_position.x > 200, str(player.global_position))
	await _route([Vector3(306, 1, 9.6)])
	await _go(Vector3(320, 1, 9.6), 5.0, func(): return player.global_position.x < 200)
	_check("the dollhouse is the ballroom", player.global_position.z < -40, str(player.global_position))
	await _route([Vector3(0, 1, -47)])
	await _die("the Hostess")
	await _route([Vector3(0, 1, -50.5)])
	var w: HostessScene = level.get_node("HostessScene")
	await _frames(5)
	_check("the scene starts", w.state == HostessScene.State.HAUNT, str(w.state))
	player.current_health = 60.0
	killing = false
	var t := 0.0
	while w.state != HostessScene.State.RUSH and t < 10.0:     # ignore her
		_face(player.global_position + Vector3(0, 0, 50))
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_check("ignored, she comes for you", w.state == HostessScene.State.RUSH)
	killing = true
	t = 0.0
	while w.state != HostessScene.State.GONE and t < 60.0:
		_face(w.ghost.global_position + Vector3.UP * 1.2)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_check("looked at, she lets go (%.0f s)" % t, w.state == HostessScene.State.GONE, "round %d" % w.round_no)
	await _frames(330)
	await _route([Vector3(0, 1, -74), Vector3(0, 1, -80), Vector3(0, 1, -87.5)])
	_check("through the vestibule into the dining room", player.global_position.z < -85.0, str(player.global_position))
	# Look at the portraits; every time, more of them sit down behind you.
	var guests: UnseenSwap = level.find_child("Guests", true, false)
	var look := func(stand: Vector3, at: Vector3) -> void:
		await _route([stand])
		await _stare(at, 3.0)
	# From an angle, the table still in view, the way a player does it: they sit down anyway.
	await _route([Vector3(2.6, 1, -91.6)])
	_face(Vector3(5.96, 2.2, -94.6))
	var table_seen: bool = guests._seen(player.camera)
	await _stare(Vector3(5.96, 2.2, -94.6), 14.0)      # the room's lines are said first
	_check("someone sat down while you looked at the Hostess (table in view: %s)" % table_seen, guests.state == 1, str(guests.state))
	await _route([Vector3(4.5, 1, -87.5), Vector3(-4.5, 1, -87.5)])
	await look.call(Vector3(-4.6, 1, -106.6), Vector3(-5.96, 2.2, -106.6))
	await _route([Vector3(-4.5, 1, -87.5), Vector3(4.5, 1, -87.5)])
	await look.call(Vector3(4.6, 1, -102.6), Vector3(5.96, 2.2, -102.6))
	_check("every place is taken", guests.state == 3, str(guests.state))
	await _won("Supper")
	_check("the back door is open", level.find_child("BackDoor", true, false).is_open)
	await _route([Vector3(4.5, 1, -110), Vector3(2.0, 1, -115.4), Vector3(0, 1, -115.6)])
	await _go(Vector3(0, 1, -119), 5.0, func(): return level.leaving)


func _breach() -> void:
	await _route([Vector3(0, 1, 17)])
	await _won("Keepers")
	# The tower changes while it is not looked at.
	var tower: UnseenSwap = level.find_child("Tower", true, false)
	var before := tower.state
	await _stare(Vector3(-14, 4, 22), 1.0)
	await _stare(Vector3(10, 2, -20), 1.5)
	_check("the tower is another night once you look away", tower.state != before, str(tower.state))
	# The watch room: through the door that stands on its own, into the eye.
	await _route([Vector3(16, 1, 18)])
	await _go(Vector3(16, 1, 10), 4.0, func(): return player.global_position.x > 200)
	_check("the freestanding door opens into the eye", player.global_position.x > 200, str(player.global_position))
	var c := Vector3(300, 10, 0)
	var round: Array = []
	for deg in [-30.0, -70.0, -110.0, -150.0]:
		round.append(c + Vector3(0, -cos(deg_to_rad(deg)), sin(deg_to_rad(deg))) * 9.3)
	await _route(round)
	var sw := level.find_child("EyeSwitch", true, false)
	await _go(c + Vector3(sin(deg_to_rad(20.0)), cos(deg_to_rad(20.0)), 0) * 9.0, 10.0, func(): return sw.on)
	_check("walked up the inside of the eye to its switch", sw.on, "%s %s" % [player.global_position, player.grav_frame.y])
	round.reverse()
	await _route(round)
	await _go(c + Vector3(0, -9.3, 2), 4.0, func(): return player.global_position.x < 100)
	await _frames(30)
	_check("back out into the yard the right way up", player.global_position.x < 100 and player.grav_frame.y.y > 0.99, "%s %s" % [player.global_position, player.grav_frame.y])
	await _won("EyeFight")
	if player.global_position.x > 200:     # died, and the checkpoint was taken in the eye
		var side := signf(player.global_position.x - c.x)
		for deg in [60.0, 30.0, 0.0]:
			await _go(c + Vector3(side * sin(deg_to_rad(deg)), -cos(deg_to_rad(deg)), -0.15 * deg / 30.0) * 9.3, 6.0)
		await _go(c + Vector3(0, -9.3, -3), 4.0)
		await _go(c + Vector3(0, -9.3, 2), 4.0, func(): return player.global_position.x < 100)
		_check("out of the eye again", player.global_position.x < 100, str(player.global_position))
	# The broken stairs: forward they are gone, backwards they hold.
	await _route([Vector3(16, 1, 18), Vector3(-11, 1, 16), Vector3(-20, 1, 8), Vector3(-20, 1, 1)])
	await _route([Vector3(-20, 1, -1), Vector3(-20, 7, -13.3)])
	await _frames(20)
	var gap: OnlyUnseen = level.find_child("MissingSteps", true, false)
	_check("looking at the missing steps, there are none", not gap.get_child(1).visible)
	await _stare(Vector3(-20, 8.5, 10), 0.8)
	_check("looking away, they are back", gap.get_child(1).visible)
	await _back_to(Vector3(-20, 8, -19.5), Vector3(-20, 8.5, 10), 10.0)
	_check("walked up the missing steps backwards", player.global_position.y > 6.5 and player.global_position.z < -18.0, str(player.global_position))
	var ss := level.find_child("StairSwitch", true, false)
	await _go(Vector3(-20, 8, -23.4), 4.0, func(): return ss.on)
	_check("the stair switch is thrown", ss.on)
	await _won("StairFight")
	await _won("Warden", 30.0)
	await _route([Vector3(0, 1, -10)])
	await _go(Vector3(0, 1, -27), 5.0, func(): return level.leaving)


func _blink() -> void:
	while not player.blink.can_blink():
		await _frames(5)
	player.blink.close_eyes()
	await _frames(30)
	player.blink.open_eyes()
	await _frames(6)


func _blind_spot() -> void:
	var gap: AfterBlock = level.find_child("After*", true, false)
	await _route([Vector3(0, 1, -4)])
	_check("there is no floor while you look", not AfterImage.there())
	await _go(Vector3(0, 1, -9), 3.0, func(): return player.global_position.y < -3.0)
	await _frames(90)
	_check("falling brings you back to the edge", player.global_position.y > 0.0 and player.global_position.z > -7.0, str(player.global_position))
	await _route([Vector3(0, 1, -5)])
	await _blink()
	_check("the afterimage has a floor", AfterImage.there() and gap != null)
	await _route([Vector3(0, 1, -20)])
	_check("across on it", player.global_position.z < -17.5 and player.global_position.y > 0.0, str(player.global_position))
	var nm: HiddenName = level.find_child("HiddenName", true, false)
	await _route([Vector3(-2, 1, -25), Vector3(3, 1, -25.6)])
	await _stare(nm.global_position, 0.5)
	_check("no name while you have not blinked", not nm.found)
	await _blink()
	await _stare(nm.global_position, 1.6)
	_check("the name is found in the afterimage", nm.found)
	await _route([Vector3(-2, 1, -25), Vector3(-3.5, 1, -22)])
	await _blink()
	await _route([Vector3(-13.4, 1, -22)])
	await _blink()
	await _route([Vector3(-13.4, 1, -30)])
	_check("over to the doors", player.global_position.z < -28.0, str(player.global_position))
	var c := Vector3(-13.4, 1, -40)
	var logic: FollowHim = level.find_child("FollowHim", true, false)
	await _route([c + Vector3(0, 0, 4)])
	await _go(c + Vector3(-10.5, 0, 0), 5.0, func(): return player.global_position.z > -34.0)
	_check("a wrong door comes back", logic.step == 0 and player.global_position.x < 0.0, str(player.global_position))
	for i in 3:
		await _route([c + Vector3(0, 0, 3)])
		var door: LoopTrigger = logic.doors[logic.order[i]]
		var inside := Vector3(door.global_position.x, 1, door.global_position.z)
		if absf(inside.x - c.x) > 1.0:
			await _route([Vector3(c.x, 1, c.z)])
		await _go(inside + (inside - c).normalized() * 1.5, 5.0, func(): return logic.step > i)
		await _frames(10)
	_check("the third right door leads on", player.global_position.x > 40.0, str(player.global_position))
	var h := Vector3(60, 1, -60)
	killing = false
	await _route([h + Vector3(0, 0, 7)])
	var first: Encounter = level.find_child("Missed", true, false)
	for i in 40:
		await _frames(10)
		if not first.alive.is_empty():
			break
	await _frames(10)
	var foe: Node3D = first.alive[0]
	var mesh: MeshInstance3D = foe.get_node("Model").find_children("*", "MeshInstance3D", true, false)[0]
	_check("its guards are not seen", mesh.layers == AfterImage.BIT, str(mesh.layers))
	killing = true
	await _won("Missed")
	await _won("MissedMore", 30.0)
	await _route([h + Vector3(4, 0, -8), h + Vector3(0, 0, -11), h + Vector3(0, 0, -19)])
	var years: UnseenSwap = level.find_child("Years", true, false)
	for i in 4:
		await _blink()
		_check("blink %d is year %d of the room" % [i + 1, i + 1], years.state == i + 1, str(years.state))
	await _route([h + Vector3(0, 0, -21), h + Vector3(0, 0, -27), h + Vector3(0, 0, -39)])
	var eye: BlindDoor = level.find_child("Eye", true, false)
	await _go(h + Vector3(0, 0, -46), 2.0, func(): return level.leaving)
	_check("the eye is shut", not level.leaving and eye.open < 0.1, str(eye.open))
	await _blink()
	await _go(h + Vector3(0, 0, -50), 4.0, func(): return level.leaving)


# Eyes shut for `secs`.
func _hold(secs: float) -> void:
	while not player.blink.can_blink():
		await _frames(5)
	Input.action_press("blink")
	await _frames(int(secs * Engine.physics_ticks_per_second))
	Input.action_release("blink")
	await _frames(4)


func _lodger_catches(l: Lodger) -> void:
	_check("the Lodger is up", l.awake)
	await _frames(90)
	while not player.blink.can_blink():
		await _frames(5)
	var was: Vector3 = l.global_position
	await _frames(40)
	_check("it stands still while you look", l.global_position.distance_to(was) < 0.01, str(l.global_position - was))
	await _hold(0.6)
	_check("and walks while you do not", l.global_position.distance_to(was) > 1.0, str(l.global_position - was))
	killing = false
	player.current_health = 100.0
	var times: int = l.times
	for i in 4:
		if l.times == times:
			await _hold(Blink.MAX_SHUT)
	_check("shut them for too long and it has you", l.times == times + 1 and player.current_health < 100.0 and not player.is_dead, "%d, %.0f" % [l.times, player.current_health])
	killing = true
	await _frames(60)
	_check("then it is gone from in front of you", l.away() > 8.0, "%.1f" % l.away())


func _lights_out_1() -> void:
	await _route([Vector3(0, 1, -5), Vector3(0, 1, -12)])
	var off: LightsOut = level.find_child("LightsOut", true, false)
	await _route([Vector3(0, 1, -28)])
	await _frames(150)
	_check("the lights go out", off.done and not (level.get_node("Lamps").get_child(0) as Node3D).visible)
	await _route([Vector3(0, 1, -31)])
	var beds := level.get_node("Beds")
	var l: Lodger = beds.get_node("Lodger")
	await _lodger_catches(l)
	await _walk_to(Vector3(1.5, 1, -44.9), "the lamp")
	await _frames(20)
	var lamp: SafeLight = beds.get_node("SafeLight")
	_check("in the light", lamp.holds(player.global_position), str(player.global_position))
	var times: int = l.times
	for i in 3:
		await _hold(Blink.MAX_SHUT)
	_check("it does not come into a light", l.times == times and l.global_position.distance_to(player.global_position) < 6.0, "%d %s" % [l.times, l.global_position])
	await _die("the lamp in the ward")
	beds = level.get_node("Beds")
	await _walk_to(Vector3(11.2, 1, -40.2), "the east switch")
	_check("the east switch", beds.get_node("East").on, str(player.global_position))
	await _walk_to(Vector3(-11.2, 1, -49.6), "the west switch")
	_check("the west switch", beds.get_node("West").on, str(player.global_position))
	await _walk_to(Vector3(0, 1, -56.4), "the ward door")
	await _route([Vector3(0, 1, -61.5)])
	await _frames(10)
	_check("it stays outside", not level.get_node("Beds/Lodger").visible)


func _lights_out_2() -> void:
	await _route([Vector3(0, 1, -65)])
	await _won("Patients")
	await _won("Relatives", 30.0)
	await _route([Vector3(0, 1, -80), Vector3(0, 1, -84.6)])
	var roll: RollCall = level.get_node("RollCall/RollCall")
	for i in 3:
		await _route([Vector3(0, 1, -84.6)])
		await _hold(1.4)
		var seat: Node3D = roll._figures[roll.odd][0]
		await _stare(seat.global_position + Vector3.UP, 1.3)
		_check("found him, %d" % (i + 1), roll.found == i + 1, str(roll.found))
	await _die("the roll call")
	await _route([Vector3(-2.4, 1, -86), Vector3(-2.2, 1, -96.4), Vector3(0, 1, -98), Vector3(0, 1, -101.4)])


func _lights_out_3() -> void:
	await _hold(0.6)
	await _route([Vector3(0, 1, -112), Vector3(9, 1, -112), Vector3(9, 1, -121.2)])
	_check("over the first beams", player.global_position.distance_to(Vector3(9, 1, -121.2)) < 1.5, str(player.global_position))
	await _hold(1.6)
	await _route([Vector3(-5.6, 1, -121.2)])
	_check("over what was never there", player.global_position.x < -4.5 and player.global_position.y > 0.0, str(player.global_position))
	await _route([Vector3(-5.6, 1, -130), Vector3(1, 1, -130), Vector3(1, 1, -138), Vector3(0, 1, -141), Vector3(0, 1, -147.5)])
	await _go(Vector3(0, 1, -152), 1.5)
	_check("a wall", player.global_position.z > -150.0, str(player.global_position))
	for i in 3:
		await _hold(0.7)
		await _route([Vector3(0, 1, -153.0 - 6.6 * i)])
		_check("through wall %d" % (i + 1), player.global_position.z < -152.0 - 6.6 * i, str(player.global_position))
	await _route([Vector3(0, 1, -169.6), Vector3(0, 1, -176.6)])


func _lights_out_4() -> void:
	await _route([Vector3(0, 1, -180)])
	await _won("Surgeons")
	await _won("TheTall", 30.0)
	await _won("Matinee", 40.0)
	await _route([Vector3(2.5, 1, -190), Vector3(0, 1, -202)])
	await _go(Vector3(0, 1, -208.5), 5.0, func(): return level.leaving)


# Along the navigation mesh.
func _walk_to(at: Vector3, what: String) -> void:
	var map := player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, player.global_position, at, true)
	_check("a way to %s" % what, path.size() > 1 and path[-1].distance_to(at) < 1.6, "%d" % path.size())
	for p in path:
		if not await _go(p, 6.0):
			print("   stuck at %s on the way to %s" % [player.global_position, p])


func _other_house_1() -> void:
	await _route([Vector3(2.4, 1, 0), Vector3(2.0, 1, -3), Vector3(0, 1, -3.4), Vector3(0, 1, -9)])
	await _go(Vector3(4, 1, -9), 1.5)
	_check("your hall has no door", player.global_position.x < 1.7, str(player.global_position))
	await _hold(0.7)
	await _go(Vector3(3.6, 1, -9), 3.0)
	_check("and now it has", player.global_position.x > 2.6, str(player.global_position))
	await _route([Vector3(4.6, 1, -11), Vector3(7.5, 1, -11.6)])
	await _hold(0.7)
	await _route([Vector3(7.5, 1, -14.5)])
	_check("into the wall", player.global_position.z < -13.6, str(player.global_position))
	await _route([Vector3(7.5, 1, -26), Vector3(7.5, 1, -30.5)])
	await _won("Visitors")
	await _won("Overstayed", 30.0)
	await _route([Vector3(15, 1, -36), Vector3(12, 1, -43.5), Vector3(7.5, 1, -44), Vector3(7.5, 1, -48)])
	var bad: Liar = level.get_node("Dining/Liar")
	player.current_health = 100.0
	await _route([Vector3(7.5, 1, -49.4)])
	await _hold(1.6)
	await _stare(bad.global_position + Vector3.UP * 0.4, 1.0)
	_check("a liar is found out", bad.done, str(bad.global_position))
	await _route([Vector3(7.5, 1, -55), Vector3(7.5, 1, -58)])


func _other_house_2() -> void:
	var l: Lodger = level.get_node("NineYears/Lodger")
	await _route([Vector3(7.5, 1, -63)])
	_check("the Lodger is up", l.awake)
	for z in [-66.1, -80.6, -87.6]:
		await _route([Vector3(7.5, 1, z + 1.6)])
		await _hold(0.6)
		await _route([Vector3(7.5, 1, z - 1.4)])
		_check("through the wall at %.0f" % z, player.global_position.z < z - 0.5, str(player.global_position))
	await _route([Vector3(7.5, 1, -94), Vector3(7.5, 1, -97.5), Vector3(7.5, 1, -100)])
	_check("it stops", not l.visible)
	await _won("Guards")
	await _won("Everybody", 40.0)
	await _route([Vector3(7.5, 1, -105), Vector3(7.5, 1, -119), Vector3(7.5, 1, -119.9)])
	var pact: Pact = level.get_node("Table/Pact")
	await _hold(0.6)
	_check("looking too soon does not count", pact.held == 0)
	for i in 3:
		await _hold(Blink.MAX_SHUT + 0.1)
	_check("it has said it", pact.done, str(pact.held))
	await _frames(300)
	await _route([Vector3(10, 1, -121), Vector3(10, 1, -125.5), Vector3(7.5, 1, -126)])
	await _go(Vector3(7.5, 1, -142), 8.0, func(): return level.leaving)


func _stairway() -> void:
	var loop: LoopTrigger = level.get_node("Loop")
	await _route([Vector3(0, 1, 5.5), Vector3(5.2, 1, 5.2)])
	var turn := [Vector3(5.2, 0, -5.2), Vector3(-5.2, 0, -5.2), Vector3(-5.2, 0, 5.2), Vector3(5.2, 0, 5.2)]
	for i in 4:
		await _route(turn)
	_check("the stair loops", loop.count >= 1, str(loop.count))
	_check("between the second turn and the third", absf(player.global_position.y - 16.0) < 5.0, str(player.global_position))
	await _go(Vector3(3.4, 0, 3.4), 3.0)
	var kid: Ghost = level.get_node("Kid")
	await _stare(kid.global_position + Vector3.UP * 0.8, 12.0)
	_check("she is seen from above", not loop.enabled, str(player.global_position))
	await _route([Vector3(5.2, 0, 5.2)])
	for i in 3:
		if player.global_position.y < 29.0:
			await _route(turn)
	await _go(Vector3(5.2, 0, -5), 6.0, func(): return level.leaving)


func _plaza() -> void:
	await _route([Vector3(0, 1, 36)])
	await _won("Faithful")
	await _won("FaithfulAgain", 30.0)
	await _frames(120)
	var city: Node3D = level.get_node("Heaven")      # after the deaths: the level is loaded again
	_check("the gate opens behind you", city._way_open, "")
	await _route([Vector3(0, 1, 56), Vector3(0, 1, 70)])
	var causeway: Portal = level.get_node("Causeway")
	await _go(Vector3(0, 1, 90), 40.0)
	_check("the causeway goes round three times", causeway.count == 3, str(causeway.count))
	await _frames(30)
	_check("the gate shuts behind you in the rotunda", city._room == 1 and not city._way_open, "room %d" % city._room)
	await _frames(240)
	var wheel: Node3D = city.wheel()
	_check("the wheel wakes", wheel.is_awake(), str(wheel.state))
	await _die("the Wheel")
	city = level.get_node("Heaven")
	await _frames(240)
	wheel = city.wheel()
	_check("the wheel wakes again", wheel.is_awake(), str(wheel.state))
	var t := 0.0
	while not wheel.is_dead and t < 60.0:
		for r in wheel._rings:
			for eye in r[4]:
				if eye.awake and not eye.is_dead:
					eye.take_damage(1000.0)
		if wheel._heart_body.collision_layer:
			wheel._heart_body.take_damage(1000.0)
		if wheel.state == wheel.State.STARING:
			break
		await _frames(5)
		t += 5.0 / Engine.physics_ticks_per_second
	_check("it does not die of being shot", wheel.state == wheel.State.STARING and not wheel.is_dead, str(wheel.state))
	await _frames(60)
	await _die("the last eye")
	city = level.get_node("Heaven")
	await _frames(150)
	wheel = city.wheel()
	_check("it is still staring", wheel.state == wheel.State.STARING, str(wheel.state))
	for i in 8:
		if wheel.state == wheel.State.STARING:
			await _hold(Blink.MAX_SHUT)
	_check("the Wheel blinks", wheel.state != wheel.State.STARING, str(wheel.state))
	t = 0.0
	while not wheel.is_dead and t < 14.0:
		await _frames(10)
		t += 10.0 / Engine.physics_ticks_per_second
	_check("the wheel goes blind (%.0f s)" % t, wheel.is_dead, str(wheel.state))
	await _frames(400)
	var kid: Ghost = level.get_node("TheWayOn/Kid")
	_check("they are on the causeway", kid.visible and kid.presence > 0.5, str(kid.presence))
	await _route([Vector3(0, 1, 86)])
	await _go(Vector3(0, 1, 76), 5.0, func(): return level.leaving)
	_check("you hold the door", level.leaving)


func _rooms() -> void:
	# Round the pillar: the first time there is no door, two sheets on there is.
	await _route([Vector3(4.5, 1, 5), Vector3(4.5, 1, 1.2)])
	var q := PhysicsRayQueryParameters3D.create(player.camera.global_position, player.camera.global_position + Vector3(0, 0, -20))
	q.exclude = [player]
	var shot := Portal.cast(player.get_world_3d().direct_space_state, q)
	_check("shots go through", shot["path"].size() == 2 and shot["position"].x > 50, str(shot))
	await _go(Vector3(4.5, 1, -20), 3.0, func(): return player.global_position.x > 50)
	_check("the pillar's other side is another room", absf(player.global_position.x - 64.5) < 1.0, str(player.global_position))
	var o := Vector3(60, 0, 0)
	await _route([o + Vector3(4.5, 1, -4.5), o + Vector3(-3.4, 1, -4.5), o + Vector3(-3.4, 1, 4.5), o + Vector3(4.5, 1, 4.5)])
	await _go(o + Vector3(4.5, 1, -20), 4.0, func(): return player.global_position.x > 110)
	await _route([Vector3(124, 1, -4.5), Vector3(120, 1, -5)])
	await _go(Vector3(120, 1, -9), 4.0, func(): return player.global_position.z > 100)
	_check("the third room has a door", player.global_position.z > 100, str(player.global_position))
	var a := Engine.get_physics_frames()
	await _route([Vector3(-5, 1, 208)])
	await _go(Vector3(-5, 1, 100), 3.0, func(): return player.global_position.x > 30)
	await _go(player.global_position + Vector3(0, 0, -30), 4.0, func(): return player.global_position.x < 30)
	_check("the long tunnel is short", player.global_position.z < 195.5 and player.global_position.x < 0, str(player.global_position))
	await _route([Vector3(5, 1, 190), Vector3(5, 1, 196.5)])
	await _go(Vector3(5, 1, 300), 2.0, func(): return player.global_position.x > 30)
	a = Engine.get_physics_frames()
	await _go(player.global_position + Vector3(0, 0, 60), 12.0, func(): return player.global_position.x < 30)
	_check("the short tunnel is long", player.global_position.z > 200 and Engine.get_physics_frames() - a > 200, "%s %d" % [player.global_position, Engine.get_physics_frames() - a])
	await _go(Vector3(5, 1, 100), 3.0, func(): return player.global_position.x > 30)
	await _go(player.global_position + Vector3(0, 0, -60), 12.0, func(): return player.global_position.x < 30)
	await _route([Vector3(5, 1, 192), Vector3(0, 1, 190)])
	await _go(Vector3(0, 1, 180), 3.0, func(): return player.global_position.z < 0)
	_check("into the cube", player.global_position.z < -190, str(player.global_position))
	await _route([Vector3(1, 1, -203)])
	await _go(Vector3(0, 1, -210), 3.0, func(): return player.grav_frame.y.x > 0.9)
	_check("the west wall is the floor", player.grav_frame.y.x > 0.9, str(player.grav_frame.y))
	await _route([Vector3(-4, 5, -199)])
	await _frames(20)
	_check("standing on it", player.is_on_floor() and player.global_position.x < -3.5, str(player.global_position))
	await _route([Vector3(-4, 5, -203)])
	await _go(Vector3(-4, 5, -210), 3.0, func(): return player.grav_frame.y.y < -0.9)
	await _frames(20)
	_check("then the ceiling", player.is_on_floor() and player.global_position.y > 8.0, str(player.global_position))
	await _route([Vector3(4.2, 9, -202), Vector3(3, 9, -203.5)])
	await _go(Vector3(3, 9, -210), 3.0, func(): return player.global_position.z < -300)
	_check("and upright again in the box room", player.global_position.z < -300 and player.grav_frame.y.y > 0.99, "%s %s" % [player.global_position, player.grav_frame.y])
	await _route([Vector3(2.6, 1, -398), Vector3(2.6, 1, -403), Vector3(0, 1, -403.5)])
	await _go(Vector3(0, 1, -410), 3.0, func(): return player.global_position.z < -500)
	await _go(Vector3(0, 1, -600), 10.0)
	for i in 900:
		if not level.leaving:
			await get_tree().physics_frame
	var well: Portal = level.get_node("Well/Down")
	_check("you fall for a while (%d times)" % well.count, well.count == 14)
