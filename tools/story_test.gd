extends Node
# Plays the story levels from start to exit with a walking player and real physics: every door,
# loop, portal, gravity change and fight on the way has to work. Enemies are killed as they come.
#   godot --path . res://tools/story_test.tscn -- [cellar hooks ...]
# Prints PASS/FAIL per check and "RESULT n failed".

const ALL := ["cellar", "hooks", "corridor", "abattoir", "mansion", "breach", "stairway", "plaza"]

var level: StoryLevel
var player: CharacterBody3D
var fails := 0
var killing := true
var met := {}                        # encounter -> most enemies alive at once


func _ready() -> void:
	var ids := OS.get_cmdline_user_args()
	for id in ids if not ids.is_empty() else PackedStringArray(ALL):
		print("== " + id)
		level = load("res://scenes/story/%s.tscn" % id).instantiate()
		add_child(level)
		player = level.player
		player.set_process_input(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		met.clear()
		await _frames(20)
		_static_checks()
		await call("_" + id)
		_check("the exit was taken", level.leaving, str(player.global_position))
		_check("the next scene exists", _next_ok())
		level.free()
		await _frames(3)
	print("RESULT %d failed" % fails)
	get_tree().quit(1 if fails else 0)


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
	for e: Encounter in level.find_children("*", "Encounter", true, false):
		for id in e.enemies:
			if Encounter.entry(id).is_empty():
				_check("%s knows '%s'" % [e.name, id], false)
		for m: Node3D in e.find_children("*", "Marker3D", false, false):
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
		if to.length() < 0.6 or stop.call():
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
	await _route([Vector3(2, 1, -37), Vector3(5, 1, -38.5)])
	var loop: LoopTrigger = level.find_child("Loop", true, false)
	await _go(Vector3(5, 1, -76), 30.0)
	_check("the stairs down loop three times", loop.count == 3, str(loop.count))
	await _go(Vector3(5, 1, -80), 4.0, func(): return level.leaving)


func _hooks() -> void:
	await _go(Vector3(0, 1, -2), 4.0, func(): return player.global_position.x > 30)
	_check("the larder opens into the great hall", player.global_position.x > 30, str(player.global_position))
	await _route([Vector3(60, 1, 17)])
	await _won("Ambush1")
	await _route([Vector3(60, 1, 1)])
	await _won("Ambush2")
	await _route([Vector3(60, 1, -14)])
	await _won("Ambush3")
	await _go(Vector3(60, 1, -33), 6.0, func(): return player.global_position.x < 30)
	_check("and out of the other side of the larder", player.global_position.x < 30, str(player.global_position))
	await _go(Vector3(0, 1, -10.5), 4.0, func(): return level.leaving)


func _corridor() -> void:
	var loop: LoopTrigger = level.find_child("Loop", true, false)
	await _go(Vector3(0, 1, -300), 60.0, func(): return loop.count >= 2 and player.global_position.z < -20)
	_check("the corridor goes on", loop.count >= 2, str(loop.count))
	await _frames(5)
	var door: BehindYou = level.get_node("BehindYou")
	var gap := door.global_position.z - player.global_position.z
	_check("the door is behind you", gap > 4.0 and gap < 9.0, str(gap))
	await _stare(door.global_position + Vector3.UP * 1.5, 0.5)
	_check("it stays when you turn round", not loop.enabled)
	await _go(door.global_position + Vector3(0, 0, 2), 12.0, func(): return level.leaving)


func _abattoir() -> void:
	await _route([Vector3(2.5, 1, 11.5)])
	await _won("FloorFight")
	await _route([Vector3(3.5, 1, 4), Vector3(3.5, 1, -8), Vector3(0, 1, -14)])
	await _go(Vector3(0, 1, -19.4), 4.0, func(): return player.grav_frame.y.z > 0.9)
	await _frames(40)
	_check("the wall is a floor", player.grav_frame.y.z > 0.9, str(player.grav_frame.y))
	await _go(Vector3(0, 20, -19), 6.0, func(): return player.grav_frame.y.y < -0.9)
	_check("then the ceiling is", player.grav_frame.y.y < -0.9, "%s %s" % [player.grav_frame.y, player.global_position])
	await _frames(60)
	await _go(Vector3(1, 13, -12))
	await _won("FromBelow")
	_check("standing on the ceiling", player.global_position.y > 11.5, str(player.global_position))
	await _route([Vector3(0, 13, 17)])
	await _go(Vector3(0, 13, 21.5), 4.0, func(): return level.leaving)


func _mansion() -> void:
	await _route([Vector3(0, 1, 7), Vector3(5, 1, 7), Vector3(8, 1, 9), Vector3(5, 1, 7), Vector3(0, 1, 7), Vector3(0, 1, -12), Vector3(0, 1, -20)])
	var w: WifeScene = level.get_node("WifeScene")
	await _frames(5)
	_check("the scene starts", w.state == WifeScene.State.HAUNT, str(w.state))
	player.current_health = 60.0
	killing = false
	var t := 0.0
	while w.state != WifeScene.State.RUSH and t < 10.0:     # ignore her
		_face(player.global_position + Vector3(0, 0, 50))
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_check("ignored, she comes for you", w.state == WifeScene.State.RUSH)
	killing = true
	t = 0.0
	while w.state != WifeScene.State.GONE and t < 60.0:
		_face(w.ghost.global_position + Vector3.UP * 1.2)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	_check("looked at, she lets go (%.0f s)" % t, w.state == WifeScene.State.GONE, "round %d" % w.round_no)
	await _frames(330)
	await _route([Vector3(0, 1, -44)])
	await _go(Vector3(0, 1, -48), 5.0, func(): return level.leaving)


func _breach() -> void:
	await _route([Vector3(0, 1, 17)])
	await _won("Keepers")
	await _won("Warden", 30.0)
	await _route([Vector3(0, 1, -10)])
	await _go(Vector3(0, 1, -27), 5.0, func(): return level.leaving)


func _stairway() -> void:
	var loop: LoopTrigger = level.get_node("Loop")
	await _route([Vector3(0, 1, 5.5), Vector3(5.2, 1, 5.2)])
	var turn := [Vector3(5.2, 0, -5.2), Vector3(-5.2, 0, -5.2), Vector3(-5.2, 0, 5.2), Vector3(5.2, 0, 5.2)]
	for i in 4:
		await _route(turn)
	_check("the stair loops", loop.count >= 1, str(loop.count))
	_check("between the second turn and the third", absf(player.global_position.y - 16.0) < 5.0, str(player.global_position))
	await _go(Vector3(3.4, 0, 3.4), 3.0)
	var kid: Ghost = level.get_node("Daughter")
	await _stare(kid.global_position + Vector3.UP * 0.8, 12.0)
	_check("she is seen from above", not loop.enabled, str(player.global_position))
	await _route([Vector3(5.2, 0, 5.2)])
	for i in 3:
		if player.global_position.y < 29.0:
			await _route(turn)
	await _go(Vector3(5.2, 0, -5), 6.0, func(): return level.leaving)


func _plaza() -> void:
	await _route([Vector3(2, 1, 11)])
	await _won("Choir")
	await _route([Vector3(0, 1, 2), Vector3(0, 1, -24)])
	await _go(Vector3(0, 1, -34), 4.0, func(): return player.global_position.z > 0)
	_check("the far arch is the near arch", player.global_position.z > 15.0, str(player.global_position))
	await _route([Vector3(0, 1, 21)])
	await _won("ChoirAgain")
	await _route([Vector3(-1, 1, 4), Vector3(-12, 1, 3), Vector3(-12, 1, 0)])
	await _go(Vector3(-17, 1, 0), 4.0, func(): return player.global_position.x > 100)
	_check("the rotunda is inside the shrine", player.global_position.x > 100, str(player.global_position))
	await _route([Vector3(219, 1, 0)])
	var w: WheelFight = level.get_node("WheelFight")
	var t := 0.0
	while not w.wheel.is_dead and t < 60.0:
		for r in w.wheel._rings:
			for eye in r[4]:
				if eye.awake and not eye.is_dead:
					eye.take_damage(1000.0)
		if w.wheel._heart_body.collision_layer:
			w.wheel._heart_body.take_damage(1000.0)
		await _frames(5)
		t += 5.0 / Engine.physics_ticks_per_second
	_check("the wheel goes blind (%.0f s)" % t, w.wheel.is_dead, str(w.wheel.state))
	await _frames(400)
	await _route([Vector3(212, 1, 14), Vector3(186, 1, 14), Vector3(178, 1, 0), Vector3(166, 1, 0)])
	await _go(Vector3(159.5, 1, 0), 5.0, func(): return level.leaving)
