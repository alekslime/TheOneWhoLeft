extends Node3D
# How fighting works, checked on a bare floor with the real player, guns and enemies: the blink,
# headshots, wind-ups and parries, every gun's second fire, the Hollow Round, and the score.
#   godot --path . res://tools/combat_test.tscn -- out=/some/dir [part ...]      (parts: PARTS)
# Saves a picture of the blink, its afterimage and the Hollow Round to out.

const PLAYER := preload("res://scenes/player/player.tscn")
const HUD := preload("res://scenes/ui/hud.tscn")
const PARTS := ["blink", "head", "parry", "remnant", "grief", "repeater", "hollow", "music", "stitched", "twins", "liar"]
const ENEMY := {
	"believer": "res://enemies/RemnantBeliever.tscn", "bound": "res://enemies/TheBound.tscn",
	"fast": "res://scenes/enemies/fast_enemy.tscn", "ranged": "res://enemies/RangedEnemy.tscn",
}

var _out := "user://shots"
var _failed := 0
var _p: CharacterBody3D
var _wall: StaticBody3D


func _ready() -> void:
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.substr(4)
		elif a in PARTS:
			only.append(a)
	DirAccess.make_dir_recursive_absolute(_out)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	add_child(sun)
	var hud := HUD.instantiate()
	hud.set_script(load("res://scenes/ui/hud.gd"))      # as every level does
	add_child(hud)
	_p = PLAYER.instantiate()
	add_child(_p)
	for part in only if not only.is_empty() else PARTS:
		print("== ", part)
		await _fresh()
		await call("_" + part)
	print("RESULT %d failed" % _failed)
	get_tree().quit(1 if _failed else 0)


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = size
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = size
	b.add_child(c)
	b.add_child(m)
	b.position = at
	add_child(b)
	return b


# Everybody gone, the player whole and in the middle, looking along -Z.
func _fresh() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	if _wall:
		_wall.queue_free()
		_wall = null
	for a in ["blink", "fire", "melee"]:
		Input.action_release(a)
	_p.global_position = Vector3(0, 1.0, 0)
	_p.rotation = Vector3.ZERO
	_p.velocity = Vector3.ZERO
	_p.current_health = 100.0
	_p.blink.cooldown = 0.0
	_p.blink.sure = 0.0
	for w in _p.weapon_manager.weapons:
		w.current_ammo = w.magazine_size
		w.can_fire = true
	await _wait(0.4)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_failed += 1


func _enemy(kind: String, at: Vector3, still := true) -> Node3D:
	var e: Node3D = load(ENEMY[kind]).instantiate()
	add_child(e)
	e.global_position = at
	if still:
		e.set_physics_process(false)
	return e


func _look_at(at: Vector3) -> void:
	var to: Vector3 = at - _p.camera.global_position
	_p.rotation.y = atan2(-to.x, -to.z)
	_p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	_p.head.rotation.x = _p.pitch
	_p.recoil_pitch = 0.0
	_p.recoil_roll = 0.0
	_p.camera.rotation = Vector3.ZERO
	_p.shake_intensity = 0.0
	_p.camera.position.x = 0.0


func _gun(called: String) -> BaseWeapon:
	for i in _p.weapon_manager.weapons.size():
		if _p.weapon_manager.weapons[i].weapon_name == called:
			_p.weapon_manager._equip(i)
	return _p.weapon_manager.current_weapon


func _picture(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, file])


func _blink() -> void:
	var foe := _enemy("believer", Vector3(0, 1, -7), false)
	await _wait(0.5)
	Input.action_press("blink")
	await _wait(0.2)
	_check(Blink.shut, "holding the key shuts the eyes")
	await _picture("blink_shut")
	var before: float = _p.current_health
	_p.take_damage(20.0)
	_check(_p.current_health == before, "nothing hurts while they are shut")
	_p.take_damage(1.0, Vector3.ZERO, true)
	_check(_p.current_health < before, "except what is said to")
	_p.global_position = Vector3(12, 1, 0)
	await _wait(0.35)
	var to_old: float = foe.global_position.distance_to(Vector3(0, 1, 0))
	Input.action_release("blink")
	await _wait(0.1)
	_check(not Blink.shut, "letting go opens them")
	_check(Blink.lost and to_old < 7.0, "the enemy went for where you were (%.1f m from it)" % to_old)
	await _picture("blink_after")
	_check(_p.blink.sure > 0.0 and not _p.blink.can_blink(), "the next hit is certain, and it has to rest")
	await _wait(Blink.LOST + 0.2)
	_check(not Blink.lost, "then it knows again")
	# A tap is a whole blink, and nobody can keep them shut for ever.
	_p.blink.cooldown = 0.0
	Input.action_press("blink")
	await _wait(Blink.SAFE + 0.4)
	_p.current_health = 100.0
	_p.take_damage(5.0)
	_check(Blink.shut and _p.current_health < 100.0, "held too long, they are still shut and hide nobody")
	await _wait(Blink.MAX_SHUT - Blink.SAFE - 0.1)
	_check(not Blink.shut, "they open by themselves after %.1f s" % Blink.MAX_SHUT)
	Input.action_release("blink")


func _stitched() -> void:
	var foe := _enemy("believer", Vector3(0, 1, -6))
	Encounter.Variants.apply(foe, "stitched")
	await _wait(0.3)
	var was: float = foe.current_health
	foe.take_damage(10.0)
	_check(foe.current_health == was, "one of the stitched does not feel it")
	Input.action_press("blink")
	await _wait(0.6)
	Input.action_release("blink")
	await _wait(0.2)
	await _picture("stitched")
	foe.take_damage(10.0)
	_check(foe.current_health == was - 10.0, "until there is an afterimage")


func _twins() -> void:
	var fight := Encounter.new()
	fight.enemies = PackedStringArray(["twins"])
	fight.warn = 0.0
	fight.first_delay = 0.05
	fight.health_drop = -1
	add_child(fight)
	fight.global_position = Vector3(0, 0, -9)
	fight.start()
	await _wait(0.6)
	_check(fight.alive.size() == 5, "five of him (%d)" % fight.alive.size())
	var real: Node3D = null
	var false_one: Node3D = null
	for e in fight.alive:
		e.set_physics_process(false)
		if Ward.on(e).real:
			real = e
		else:
			false_one = e
	false_one.take_damage(5000.0)
	_check(not false_one.is_dead and fight.alive.size() == 5, "four of them cannot be killed")
	Blink.after = 0.9
	await _wait(0.1)
	await _picture("twins")
	real.take_damage(5000.0)
	await _wait(0.6)
	_check(fight.done, "and when the real one dies they are all gone")
	fight.queue_free()


func _liar() -> void:
	for seen in [true, false]:
		var l := Liar.new()
		add_child(l)
		l.global_position = Vector3(0, 0, -5)
		await _wait(0.2)
		_p.current_health = 100.0
		if seen:
			_look_at(Vector3(0, 0.4, -5))
			Blink.after = 0.95
			await _wait(0.8)
			await _picture("liar")
			_check(l.done and _p.current_health == 100.0, "looked at in the afterimage, it is found out")
			for p in get_children().filter(func(n): return n is Area3D):
				p.queue_free()
		else:
			Blink.after = 0.0
			await _wait(0.1)
			_p.global_position = Vector3(0, 1, -4)
			await _wait(0.2)
			_check(l.done and _p.current_health < 100.0, "walked up to, it bites")
		l.queue_free()


func _head() -> void:
	var gun := _gun("The Remnant")
	for kind in ENEMY:
		var foe := _enemy(kind, Vector3(0, 1, -6))
		await _wait(0.5)
		var head := CritSpot.head_of(foe)
		_check(head != Vector3.INF and head.y > 1.1, "%s has a head (%.2f m up)" % [kind, head.y])
		foe.max_health = 1000.0
		foe.current_health = 1000.0
		# Rays all over the skull, from where the player stands: a shot you see hit it, hits it.
		var hits := 0
		var eye: Vector3 = _p.camera.global_position
		for x in range(-2, 3):
			for y in range(-2, 3):
				var at := head + Vector3(x, y, 0) * 0.07
				var q := PhysicsRayQueryParameters3D.create(eye, eye + eye.direction_to(at) * 50.0)
				q.exclude = [_p.get_rid()]
				var r := gun.cast(get_world_3d().direct_space_state, q)
				if r.get("collider") == foe and CritSpot.hit(foe, r["position"], eye.direction_to(at)):
					hits += 1
		_check(hits >= 21, "%s: %d of 25 shots at the head count" % [kind, hits])
		_look_at(foe.global_position)
		gun.can_fire = true
		gun.current_ammo = 6
		gun.try_fire()
		var body: float = 1000.0 - foe.current_health
		foe.current_health = 1000.0
		_look_at(head)
		gun.can_fire = true
		gun.current_ammo = 6
		gun.try_fire()
		var skull: float = 1000.0 - foe.current_health
		_check(skull > body * 2.0 and body > 0.0, "%s: head %.0f, body %.0f" % [kind, skull, body])
		foe.free()
	var sure_foe := _enemy("believer", Vector3(0, 1, -6))
	await _wait(0.2)
	_p.blink.sure = 1.0
	_look_at(sure_foe.global_position)
	sure_foe.max_health = 1000.0
	sure_foe.current_health = 1000.0
	gun.can_fire = true
	gun.current_ammo = 6
	gun.try_fire()
	_check(1000.0 - sure_foe.current_health >= gun.damage * 2.9 and _p.blink.sure <= 0.0, "after a blink one hit is certain, then no more")


func _parry() -> void:
	var foe := _enemy("believer", Vector3(0, 1, -1.35), false)
	var raised := -1.0
	var t := 0.0
	while t < 2.0 and _p.current_health >= 100.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if raised < 0.0 and foe.is_striking():
			raised = t
	_check(raised >= 0.0 and t - raised > 0.2, "a blow is raised %.2f s before it falls" % (t - raised))
	_p.current_health = 100.0
	while not foe.is_striking():
		await get_tree().physics_frame
	_look_at(foe.global_position)
	var had: float = foe.current_health
	Input.action_press("melee")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("melee")
	_check(foe.current_health < had and foe._reeling > 1.0, "a punch before it falls knocks it aside")
	await _wait(1.0)
	_check(_p.current_health >= 100.0, "and nothing comes of it")
	# A step back is enough.
	foe.free()
	foe = _enemy("bound", Vector3(0, 1, -1.8), false)
	while not foe.is_striking():
		await get_tree().physics_frame
	_p.global_position = Vector3(0, 1, 4)
	await _wait(0.8)
	_check(_p.current_health >= 100.0, "stepping back from the Bound's blow is enough")


func _remnant() -> void:
	var gun := _gun("The Remnant")
	var foe := _enemy("bound", Vector3(0, 1, -4))
	for i in 3:                              # until the shots can find it
		await get_tree().physics_frame
	_look_at(foe.global_position)
	gun.try_alt()
	await _wait(0.8)
	_check(gun.current_ammo == 0, "fanning empties the cylinder")
	_check(foe.is_dead or foe.current_health < foe.max_health, "and hits")


func _grief() -> void:
	var gun := _gun("The Grief")
	_look_at(_p.camera.global_position + Vector3(0, -1, -0.35))
	gun.try_alt()
	var top := 0.0
	for i in 40:
		await get_tree().physics_frame
		top = maxf(top, _p.global_position.y)
	_check(gun.current_ammo == gun.magazine_size - 2, "both barrels take two shells")
	_check(top > 2.4, "aimed at the floor they throw you up (%.1f m)" % (top - 0.9))


func _repeater() -> void:
	var gun := _gun("Ashen Repeater")
	var row: Array = []
	for i in 3:
		var foe := _enemy("believer", Vector3(0, 1, -5 - 3 * i))
		foe.max_health = 500.0
		foe.current_health = 500.0
		row.append(foe)
	await _wait(0.2)
	_look_at(Vector3(0, 1.0, -10))
	gun.try_alt()
	_check(row.all(func(e): return e.current_health < 500.0), "the lance goes through three in a row")
	_check(gun.current_ammo == gun.magazine_size - gun.alt_cost, "and costs %d rounds" % gun.alt_cost)
	await _picture("lance")


func _hollow() -> void:
	var gun := _gun("The Hollow Round")
	# A thin wall must stop it, and whoever stands behind the wall is safe.
	_wall = _box(Vector3(0, 2, -10), Vector3(12, 4, 0.08))
	var behind := _enemy("believer", Vector3(0, 1, -11.5))
	var front := _enemy("bound", Vector3(2.0, 1, -8.0))
	await _wait(0.3)
	_look_at(Vector3(0, 1.2, -10))
	gun.try_fire()
	await _wait(0.6)
	var shells := get_tree().get_nodes_in_group("hollow_shell")
	_check(shells.size() == 1 and shells[0].embedded and shells[0].global_position.z > -10.1, "the shell sticks to a thin wall")
	await _wait(0.4)
	await _picture("hollow")
	await _wait(0.6)
	_check(behind.current_health == behind.max_health, "the wall covers who is behind it")
	_check(front.current_health < front.max_health and front.is_stunned, "it hurts and stuns the Bound")
	_check(get_tree().get_nodes_in_group("hollow_shell").is_empty(), "and then it is gone")
	await _picture("hollow_blast")
	gun.can_fire = true
	_look_at(Vector3(0, 30, -30))
	gun.try_fire()
	await _wait(0.2)
	gun.try_alt()
	_check(get_tree().get_nodes_in_group("hollow_shell").is_empty(), "E closes it in the air")


func _music() -> void:
	for s in MusicManager.SETS:
		var stream := MusicManager._stream(s) as AudioStreamSynchronized
		var n: int = MusicManager.SETS[s][0]
		var same := stream != null and stream.stream_count == n
		for i in n if same else 0:
			same = same and absf(stream.get_sync_stream(i).get_length() - stream.get_sync_stream(0).get_length()) < 0.01
		_check(same, "%s: %d stems of the same length" % [s, n])
	MusicManager.play("hell", 0.2)
	await _wait(1.0)
	var riff := MusicManager.RIFF
	for i in 40:                             # the last part's fight may still be fading
		if MusicManager._gains[MusicManager._active][riff] < 0.05:
			break
		await _wait(0.25)
	var calm: float = MusicManager._gains[MusicManager._active][riff]
	var far := _enemy("believer", Vector3(0, 1, -36))
	far.set_physics_process(false)
	await _wait(1.0)
	var heard: Array = MusicManager._gains[MusicManager._active].duplicate()
	_check(heard[1] > 0.5 and heard[riff] < 0.05, "somebody far off wakes only the engine (%.2f, riff %.2f)" % [heard[1], heard[riff]])
	var foes: Array[Node3D] = [far]
	for i in 5:
		foes.append(_enemy("believer", Vector3(i * 2 - 4, 1, -8)))
	await _wait(2.5)
	var fight: float = MusicManager._gains[MusicManager._active][riff]
	_check(calm < 0.05 and fight > 0.5, "a fight brings the riff in (%.2f to %.2f)" % [calm, fight])
	_check(MusicManager._players[MusicManager._active].playing, "and it plays")

	# Under water.
	var gun := AudioStreamPlayer.new()
	add_child(gun)
	_check(gun.bus == &"World", "every sound belongs to the world")
	var dry := MusicManager._players[MusicManager._active].pitch_scale
	_p.blink.cooldown = 0.0
	Input.action_press("blink")
	await _wait(0.4)
	var at := AudioServer.get_bus_index("World")
	_check(MusicManager.depth > 0.95 and AudioServer.is_bus_effect_enabled(at, 0) and MusicManager._world[0].cutoff_hz < 800.0, "eyes shut, the world is under water")
	_check(AudioServer.get_bus_effect(at, 3) is AudioEffectHighPassFilter and AudioServer.is_bus_effect_enabled(at, 3), "and what the reverb piles up is taken out")
	_check(MusicManager._players[MusicManager._active].pitch_scale < dry - 0.1, "the music sinks")
	_check(MusicManager._under.playing and _p.blink._heart.bus == &"Under", "and something else is down there")
	Input.action_release("blink")
	await _wait(0.6)
	_check(MusicManager.depth > 0.1 and MusicManager.depth < 0.7, "the afterimage is halfway up (%.2f)" % MusicManager.depth)
	for i in 60:
		if MusicManager.depth <= 0.0:
			break
		await _wait(0.25)
	_check(not AudioServer.is_bus_effect_enabled(at, 0) and not MusicManager._under.playing, "and then it is dry again")

	# The last one falls.
	for e in foes:
		if is_instance_valid(e):
			e.queue_free()
	for i in 20:
		if MusicManager._won.playing:
			break
		await _wait(0.25)
	_check(MusicManager._won.playing and MusicManager._gains[MusicManager._active][riff] < 0.05, "won: the band stops, one chord rings")
	for s in MusicManager.SETS:
		if MusicManager.BEATS.has(s):
			var beats: float = MusicManager._stream(s).get_sync_stream(0).get_length() / MusicManager.BEATS.get(s, 0.0)
			_check(absf(beats - roundf(beats)) < 0.02, "%s: a whole number of beats (%.2f)" % [s, beats])
