extends BaseWeapon

# THE HOLLOW ROUND: launcher. Slow heavy shell that implodes on impact. Explosion juice
# (flash, rumble, shake) lives in the projectile via GameManager.juice.boom().

@export var projectile_scene: PackedScene
@export var projectile_speed: float = 38.0

var explosion_sound: AudioStreamPlayer3D = null
var fire_point: Node3D = null
var animator = null

func _ready() -> void:
	weapon_name = "The Hollow Round"
	damage = 65.0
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
			get_tree().current_scene.add_child(projectile)
			projectile.global_position = spawn_pos
			projectile.look_at(spawn_pos + forward, Vector3.UP)
			var player_node = get_tree().get_first_node_in_group("player")
			projectile.setup(forward, calculate_damage(), player_node)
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
