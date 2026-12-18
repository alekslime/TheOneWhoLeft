extends BaseWeapon

# ASHEN REPEATER: hold-to-fire SMG. Spread blooms the longer you hold, shake climbs with it.

@export var range: float = 150.0
@export var bullet_trace_scene: PackedScene   # unused now (tracers come from GunJuice), kept so the scene still loads

const SPREAD_MIN: float = 0.008
const SPREAD_MAX: float = 0.08
const SPREAD_BUILD_RATE: float = 0.7
const SPREAD_DECAY_RATE: float = 3.0
var current_spread: float = SPREAD_MIN
const SHAKE_MIN: float = 0.03
const SHAKE_MAX: float = 0.1
var fire_held_timer: float = 0.0
var _shot_index: int = 0

var muzzle_flash = null
var fire_point: Node3D = null
var animator = null

func _ready() -> void:
	weapon_name = "Ashen Repeater"
	damage = 12.0
	fire_rate = 0.075
	magazine_size = 40
	reload_time = 1.4
	super()
	sight_rear = Vector3(0.001, 0.2035, -0.045)
	sight_front = Vector3(0.001, 0.2035, -0.62)
	ads_distance = 0.16
	buffer_shots = false     # holding the button already fires at full rate
	if has_node("FirePoint"): fire_point = $FirePoint
	if has_node("FirePoint/MuzzleFlash"): muzzle_flash = $FirePoint/MuzzleFlash
	if has_node("FireSound"): fire_sound = $FireSound
	if has_node("ReloadSound"): reload_sound = $ReloadSound
	if has_node("EmptySound"): empty_sound = $EmptySound
	if has_node("WeaponAnimator"): animator = $WeaponAnimator
	if fire_sound:
		fire_sound.stream = load("res://assets/audio/weapons/smg_fire.mp3")
		fire_sound.volume_db = -5.0
	if reload_sound:
		reload_sound.stream = load("res://assets/audio/weapons/reload.mp3")
		reload_sound.volume_db = -3.0
	if empty_sound:
		empty_sound.stream = load("res://assets/audio/weapons/gun_empty_click.mp3")
		empty_sound.volume_db = -8.0
	on_reload_start.connect(func():
		_play_reload_sound()
		if animator: animator.ashen_reload()
	)
	if animator: animator.ashen_equip()

func _process(delta: float) -> void:
	if visible and Input.is_action_pressed("fire"):
		fire_held_timer += delta
		current_spread = clampf(current_spread + SPREAD_BUILD_RATE * delta, SPREAD_MIN, SPREAD_MAX)
		try_fire()
	else:
		fire_held_timer = 0.0
		current_spread = move_toward(current_spread, SPREAD_MIN, SPREAD_DECAY_RATE * delta)

func _fire() -> void:
	current_ammo -= 1
	can_fire = false
	fire_timer.start()
	_shot_index += 1
	do_shake(lerpf(SHAKE_MIN, SHAKE_MAX, clampf(fire_held_timer / 1.5, 0.0, 1.0)))
	if animator: animator.ashen_fire()
	if fire_sound and fire_sound.stream:
		fire_sound.pitch_scale = randf_range(0.92, 1.08)
		fire_sound.play()
	var cam := get_camera()
	if cam:
		var right: Vector3 = cam.global_transform.basis.x
		var up: Vector3 = cam.global_transform.basis.y
		var forward: Vector3 = -cam.global_transform.basis.z
		var sx: float = randf_range(-current_spread, current_spread)
		var sy: float = randf_range(-current_spread, current_spread)
		var direction: Vector3 = (forward + right * sx + up * sy).normalized()
		var from: Vector3 = cam.global_position
		var end: Vector3 = from + direction * range
		var query := PhysicsRayQueryParameters3D.create(from, end)
		query.exclude = [get_tree().get_first_node_in_group("player")]
		var result: Dictionary = Portal.cast(cam.get_world_3d().direct_space_state, query)
		if result.has("collider"):
			end = result["position"]
			_apply_hit(result["collider"], end, result["normal"], result["dir"])
		if _shot_index % 2 == 0:
			_tracer(end, result["path"])       # a tracer every other round reads as a stream, not a laser
	if muzzle_flash:
		muzzle_flash.restart()
		muzzle_flash.emitting = true
	ammo_changed.emit(current_ammo, magazine_size)
	on_fire.emit()
	if current_ammo <= 0:
		on_empty.emit()
		if empty_sound: empty_sound.play()

func on_draw() -> void:
	if animator: animator.ashen_equip()
