extends BaseWeapon

# THE REMNANT: heavy revolver. One hard-hitting hitscan round at a time, snappy cadence.
# E fans the hammer: everything left in the cylinder, as fast as the hand goes.

@export var range: float = 200.0
@export var bullet_trace_scene: PackedScene   # unused now (tracers come from GunJuice), kept so the scene still loads

var muzzle_flash = null
var fire_point: Node3D = null
var animator = null

func _ready() -> void:
	weapon_name = "The Remnant"
	damage = 50.0
	alt_name = "FAN THE HAMMER"
	fire_rate = 0.36
	magazine_size = 6
	reload_time = 1.6
	super()
	sight_rear = Vector3(0.0, 0.094, -0.05)
	sight_front = Vector3(0.0, 0.109, -0.265)
	ads_distance = 0.38
	if has_node("FirePoint"): fire_point = $FirePoint
	if has_node("FirePoint/MuzzleFlash"): muzzle_flash = $FirePoint/MuzzleFlash
	if has_node("FireSound"): fire_sound = $FireSound
	if has_node("ReloadSound"): reload_sound = $ReloadSound
	if has_node("CockSound"): cock_sound = $CockSound
	if has_node("EmptySound"): empty_sound = $EmptySound
	if has_node("WeaponAnimator"): animator = $WeaponAnimator
	if fire_sound:
		fire_sound.stream = load("res://assets/audio/weapons/revolver_shot.mp3")
		fire_sound.volume_db = -1.0
	if reload_sound:
		reload_sound.stream = load("res://assets/audio/weapons/reload.mp3")
		reload_sound.volume_db = -3.0
	if cock_sound:
		cock_sound.stream = load("res://assets/audio/weapons/revolver_cock.mp3")
	if empty_sound:
		empty_sound.stream = load("res://assets/audio/weapons/gun_empty_click.mp3")
		empty_sound.volume_db = -8.0
	on_reload_start.connect(func():
		_play_reload_sound()
		if animator: animator.remnant_reload()
	)
	if animator: animator.remnant_equip()

const FAN_RATE: float = 0.085
const FAN_SPREAD: float = 0.045
var _fanning: bool = false

func _alt() -> void:
	if _fanning:
		return
	_fanning = true
	var first := true
	while current_ammo > 0 and visible and not is_reloading and is_inside_tree():
		_fire()
		_after_fire()
		can_fire = false                  # the hand is busy
		if not first and player and player.has_method("shake"):
			do_shake(0.14)
		first = false
		await get_tree().create_timer(FAN_RATE, false).timeout
	_fanning = false

func on_holster() -> void:
	super()
	_fanning = false

func _fire() -> void:
	current_ammo -= 1
	can_fire = false
	fire_timer.start()
	if animator: animator.remnant_fire()
	if fire_sound and fire_sound.stream:
		fire_sound.pitch_scale = randf_range(0.95, 1.05)
		fire_sound.play()
	_play_cock_delayed()
	var cam := get_camera()
	if cam:
		var forward: Vector3 = -cam.global_transform.basis.z
		if _fanning:                      # not aimed so much as thrown
			forward = (forward + cam.global_transform.basis.x * randf_range(-FAN_SPREAD, FAN_SPREAD)
					+ cam.global_transform.basis.y * randf_range(-FAN_SPREAD, FAN_SPREAD)).normalized()
		var from: Vector3 = cam.global_position
		var end: Vector3 = from + forward * range
		var query := PhysicsRayQueryParameters3D.create(from, end)
		query.exclude = [get_tree().get_first_node_in_group("player")]
		var result: Dictionary = cast(cam.get_world_3d().direct_space_state, query)
		if result.has("collider"):
			end = result["position"]
			var dealt: float = _apply_hit(result["collider"], end, result["normal"], result["dir"])
			if dealt > 0.0:
				do_shake(0.16)    # the hit lands with a little extra thump
		_tracer(end, result["path"])
	if muzzle_flash:
		muzzle_flash.restart()
		muzzle_flash.emitting = true
	ammo_changed.emit(current_ammo, magazine_size)
	on_fire.emit()
	if current_ammo <= 0:
		on_empty.emit()

func _play_cock_delayed() -> void:
	# The post-shot cock click was the 'clink' after every shot: silent on purpose.
	pass

func on_player_damaged() -> void:
	if animator: animator.trigger_damage()

func on_player_land(intensity: float = 1.0) -> void:
	if animator: animator.trigger_land(intensity)

func on_ammo_empty() -> void:
	if animator: animator.set_empty(true)

func on_reload_complete() -> void:
	if animator: animator.set_empty(false)

func on_draw() -> void:
	if animator: animator.remnant_equip()
