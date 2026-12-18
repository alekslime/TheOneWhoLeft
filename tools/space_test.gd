extends Node
# Walks the player through scenes/levels/space_lab.tscn and checks every space trick, with
# screenshots. Run with a display:
#   godot --path . res://tools/space_test.tscn -- out=/tmp/lab
# Prints PASS/FAIL per check and "RESULT n failed".

var out := "user://space_test"
var player: CharacterBody3D
var fails := 0
var lab: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	lab = load("res://scenes/levels/space_lab.tscn").instantiate()
	add_child(lab)
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	player.set_process_input(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	await _run()
	print("RESULT %d failed" % fails)
	get_tree().quit(1 if fails else 0)


func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("  " + info if info else ""))
	if not ok:
		fails += 1


func _place(pos: Vector3, yaw: float, pitch := 0.0) -> void:
	player.grav_frame = Basis()
	player.default_up = Vector3.UP
	player.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	player.velocity = Vector3.ZERO
	player.head.rotation.x = pitch
	player.pitch = pitch


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(name: String) -> void:
	await _frames(8)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))


# Push the player along `dir` (world) for `secs`, by velocity, so the physics and portals run.
func _walk(dir: Vector3, secs: float, speed := 6.0) -> void:
	var t := 0.0
	while t < secs:
		var local_dir: Vector3 = player.grav_frame.inverse() * dir
		player.velocity = player.grav_frame * Vector3(local_dir.x * speed, (player.grav_frame.inverse() * player.velocity).y, local_dir.z * speed)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _run() -> void:
	# Hub, looking north at the closet door: the hall should show through it.
	_place(Vector3(0, 1.0, 3), 0.0)
	await _shot("1_hub_north")
	_place(Vector3(0, 1.0, 3), PI * 0.5)
	await _shot("1_hub_west")

	# Walk through the north door: should come out in the big hall (x ~ 300).
	_place(Vector3(0, 1.0, -3), 0.0)
	await _frames(5)
	await _walk(Vector3(0, 0, -1), 1.2)
	_check("north door leads to the hall", absf(player.global_position.x - 300.0) < 20.0, str(player.global_position))
	await _shot("2_in_hall")
	player.rotate_object_local(Vector3.UP, PI)
	await _shot("2_hall_back_to_hub")
	await _walk(-player.global_basis.z, 1.5)
	_check("and back to the hub", player.global_position.length() < 12.0, str(player.global_position))

	# Endless corridor: walk 60 m away from the hub, still inside the corridor.
	_place(Vector3(-3, 1.0, 0), PI * 0.5)
	await _frames(5)
	await _walk(Vector3(-1, 0, 0), 0.9)
	var in_cor := absf(player.global_position.x + 300.0) < 3.0
	_check("west door leads to the corridor", in_cor, str(player.global_position))
	for i in 20:
		await _walk(-player.global_basis.z, 1.0)
		if i % 5 == 4: print("  corridor z=%.2f loops=%d wall=%s" % [player.global_position.z, lab.get_node("Corridor/Loop").count, player.is_on_wall()])
	var loop: LoopTrigger = lab.get_node("Corridor/Loop")
	_check("the corridor loops", loop.count >= 2 and player.global_position.z > -36.0, "loops=%d pos=%s" % [loop.count, player.global_position])
	await _shot("3_corridor")

	# Gravity room: step into the wall zone, the east wall becomes the floor.
	_place(Vector3(0, 1.0, 303), 0.0)
	await _frames(5)
	await _walk(Vector3(1, 0, 0), 1.0)
	await _frames(90)
	var up: Vector3 = player.grav_frame.y
	_check("wall zone turns up to -X", up.dot(Vector3(-1, 0, 0)) > 0.95, "up=%s pos=%s floor=%s" % [up, player.global_position, player.is_on_floor()])
	_check("standing on the east wall", player.is_on_floor() and player.global_position.x > 6.5, str(player.global_position))
	await _shot("4_on_the_wall")

	# The tube: walk in, then sideways up the curve until we are on the ceiling.
	_place(Vector3(0, 1.4, 291), 0.0)
	await _frames(5)
	await _walk(Vector3(0, 0, -1), 0.8)
	_check("inside the tube", player.global_position.z < 290.0, str(player.global_position))
	for i in 40:
		await _walk(player.global_basis.x, 0.1, 7.0)
	up = player.grav_frame.y
	_check("walked round the tube", player.is_on_floor() and up.y < 0.5, "up=%s pos=%s" % [up, player.global_position])
	await _shot("5_tube")

	# Recursion: the two mirrors, and the dollhouse window.
	_place(Vector3(2, 1.0, -300), -PI * 0.5 + PI)
	await _shot("6_mirror")
	var ma: Portal = lab.get_node("Recursion/MirrorA")
	for i in ma._vps.size():
		ma._vps[i].get_texture().get_image().save_png(out.path_join("6_mirror_vp%d.png" % i))
	_place(Vector3(0, 1.0, -300 + 0.6), PI, -0.25)
	await _shot("6_dollhouse")
