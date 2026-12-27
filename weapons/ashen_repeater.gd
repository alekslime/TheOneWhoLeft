extends BaseWeapon

# ASHEN REPEATER: hold-to-fire SMG. Spread blooms the longer you hold, shake climbs with it.
# E burns a third of the magazine into one line that goes through everyone standing in it.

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
	damage = 14.0
	head_multiplier = 2.0
	unseen_multiplier = 7.0
	alt_name = "ASH LANCE"
	alt_cost = 13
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
	if visible and Input.is_action_pressed("fire") and get_parent().is_processing_input():
		fire_held_timer += delta
		current_spread = clampf(current_spread + SPREAD_BUILD_RATE * delta, SPREAD_MIN, SPREAD_MAX)
		try_fire()
	else:
		fire_held_timer = 0.0
		current_spread = move_toward(current_spread, SPREAD_MIN, SPREAD_DECAY_RATE * delta)

const LANCE_DAMAGE: float = 85.0
const LANCE_WIDTH: float = 0.35        # it catches who it nearly misses
const LANCE_COOLDOWN: float = 0.9

func _alt() -> void:
	var cam := get_camera()
	if cam == null:
		return
	current_ammo -= alt_cost
	can_fire = false
	fire_timer.start(LANCE_COOLDOWN)
	if animator: animator.ashen_fire()
	var space := cam.get_world_3d().direct_space_state
	var up: Vector3 = cam.global_transform.basis.y
	var right: Vector3 = cam.global_transform.basis.x
	var from: Vector3 = cam.global_position
	var forward: Vector3 = -cam.global_transform.basis.z
	var struck: Array = []
	var middle: Array = []
	var end: Vector3 = from + forward * range
	for off in [Vector3.ZERO, right * LANCE_WIDTH, -right * LANCE_WIDTH, up * LANCE_WIDTH, -up * LANCE_WIDTH]:
		var skip: Array[RID] = [player.get_rid()]
		var at: Vector3 = from
		var to: Vector3 = from + forward * range + off
		var path: Array = []
		for i in 14:
			var query := PhysicsRayQueryParameters3D.create(at, to)
			query.exclude = skip
			var result: Dictionary = cast(space, query)
			path.append_array(result.get("path", []))
			if not result.has("collider"):
				break
			var hit = result["collider"]
			to = query.to
			at = result["position"]
			if off == Vector3.ZERO:
				end = at
			if not hit.has_method("take_damage"):
				if off == Vector3.ZERO:
					_apply_hit(hit, at, result["normal"], result["dir"])
				break
			skip.append(hit.get_rid())
			if not struck.has(hit):
				struck.append(hit)
				_apply_hit(hit, at, result["normal"], result["dir"], LANCE_DAMAGE, 0.8)
		if off == Vector3.ZERO:
			middle = path
	var j = GameManager.juice
	if j:
		j.play("lance", 0.0, 1.0, 0.04)
		var muzzle_at: Vector3 = fire_point.global_position if fire_point else from
		for i in middle.size():
			j.tracer(muzzle_at if i == 0 else middle[i][0], middle[i][1], Color(1.0, 0.95, 0.85), 0.12, 0.35)
			j.tracer(muzzle_at if i == 0 else middle[i][0], middle[i][1], Color(1.0, 0.35, 0.1, 0.5), 0.34, 0.22)
		j.muzzle(muzzle_at, forward, 0.9)
	if player:
		player.kick(6.0, randf_range(-1.5, 1.5))
		player.fov_kick += 9.0
	do_shake(0.24)
	_flash_muzzle_light(12.0)
	ammo_changed.emit(current_ammo, magazine_size)
	on_fire.emit()
	if current_ammo <= 0:
		on_empty.emit()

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
		var result: Dictionary = cast(cam.get_world_3d().direct_space_state, query)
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
