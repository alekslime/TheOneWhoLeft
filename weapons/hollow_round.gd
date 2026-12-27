extends BaseWeapon

# THE HOLLOW ROUND: launcher. A slow heavy shell that sticks, pulls, and implodes
# (hollow_round_projectile.gd). E closes every shell that is out, right now, wherever it is.

@export var projectile_scene: PackedScene
@export var projectile_speed: float = 38.0

var explosion_sound: AudioStreamPlayer3D = null
var fire_point: Node3D = null
var animator = null

func _ready() -> void:
	weapon_name = "The Hollow Round"
	damage = 90.0
	alt_name = "CLOSE IT"
	alt_cost = 0
	fire_rate = 0.9
	magazine_size = 4
	reload_time = 2.2
	super()
	# The scope is a solid model, so look over the top of it.
	sight_rear = Vector3(0.0, 0.272, -0.2)
	sight_front = Vector3(0.0, 0.272, -0.39)
	ads_distance = 0.3
	if has_node("FirePoint"): fire_point = $FirePoint
	if has_node("FireSound"): fire_sound = $FireSound
	if has_node("ReloadSound"): reload_sound = $ReloadSound
	if has_node("EmptySound"): empty_sound = $EmptySound
	if has_node("WeaponAnimator"): animator = $WeaponAnimator
	if fire_sound:
		fire_sound.stream = load("res://assets/audio/weapons/grenade_launcher_pop.mp3")
		fire_sound.volume_db = 1.0
	if reload_sound:
		reload_sound.stream = load("res://assets/audio/weapons/reload.mp3")
		reload_sound.volume_db = -3.0
	if empty_sound:
		empty_sound.stream = load("res://assets/audio/weapons/gun_empty_click.mp3")
		empty_sound.volume_db = -8.0
	on_reload_start.connect(func():
		_play_reload_sound()
		if animator: animator.hollow_reload()
	)
	if animator: animator.hollow_equip()

func try_alt() -> void:                 # costs nothing, and works while reloading
	var out := get_tree().get_nodes_in_group("hollow_shell")
	if out.is_empty():
		_dry()
	for shell in out:
		shell.close()

func _fire() -> void:
	current_ammo -= 1
	can_fire = false
	fire_timer.start()
	if animator: animator.hollow_fire()
	if fire_sound and fire_sound.stream:
		fire_sound.pitch_scale = randf_range(0.95, 1.05)
		fire_sound.play()
	if projectile_scene:
		var cam := get_camera()
		if cam:
			var forward: Vector3 = -cam.global_transform.basis.z
			var spawn_pos: Vector3 = fire_point.global_position if fire_point else cam.global_position
			var projectile = projectile_scene.instantiate()
			GameManager.world().add_child(projectile)
			projectile.global_position = spawn_pos
			# From the eye to the muzzle first, so a shell never starts on the far side of a wall.
			var reach := PhysicsRayQueryParameters3D.create(cam.global_position, spawn_pos)
			reach.exclude = [player.get_rid()]
			if not cam.get_world_3d().direct_space_state.intersect_ray(reach).is_empty():
				projectile.global_position = cam.global_position
			else:                        # and to where the crosshair is, not beside it
				var aim := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + forward * 90.0)
				aim.exclude = [player.get_rid()]
				var seen := cam.get_world_3d().direct_space_state.intersect_ray(aim)
				var to: Vector3 = seen["position"] if seen else aim.to
				if to.distance_to(cam.global_position) > 3.0:
					forward = spawn_pos.direction_to(to)
			var player_node = get_tree().get_first_node_in_group("player")
			projectile.setup(forward, damage * (unseen_multiplier if player_node.blink.take_sure_shot() else 1.0), player_node)
			projectile.speed = projectile_speed
	else:
		push_warning("Hollow Round: No projectile scene assigned!")
	ammo_changed.emit(current_ammo, magazine_size)
	on_fire.emit()
	if current_ammo <= 0:
		on_empty.emit()
		if empty_sound: empty_sound.play()

func on_draw() -> void:
	if animator: animator.hollow_equip()
