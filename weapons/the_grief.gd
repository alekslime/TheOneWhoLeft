extends BaseWeapon

# THE GRIEF: shotgun. Brutal up close, falls off with distance. Pellets punch through
# enemies (not walls), and every pellet shoves what it hits. E lets both barrels go at once, and the
# floor with them: it throws you backward, so aim it down and you fly.

@export var range: float = 60.0
@export var pellet_count: int = 10
@export var pellet_spread: float = 0.065
@export var pierce_count: int = 2
@export var bullet_trace_scene: PackedScene   # unused now (tracers come from GunJuice), kept so the scene still loads

const FALLOFF_NEAR: float = 4.0      # full bonus damage inside this distance
const FALLOFF_FAR: float = 28.0      # minimum damage beyond this distance
const DAMAGE_NEAR_MULT: float = 1.35
const DAMAGE_FAR_MULT: float = 0.45

var muzzle_flash = null
var fire_point: Node3D = null
var animator = null

func _ready() -> void:
	weapon_name = "The Grief"
	damage = 20.0
	head_multiplier = 1.6
	unseen_multiplier = 2.5
	alt_name = "BOTH BARRELS"
	alt_cost = 2
	fire_rate = 0.75
	magazine_size = 6
	reload_time = 2.0
	super()
	sight_rear = Vector3(0.0, 0.084, 0.0)
	sight_front = Vector3(0.0, 0.086, -0.8)
	ads_distance = 0.18      # eye just in front of the red wrap on the stock
	if has_node("FirePoint"): fire_point = $FirePoint
	if has_node("FirePoint/MuzzleFlash"): muzzle_flash = $FirePoint/MuzzleFlash
	if has_node("FireSound"): fire_sound = $FireSound
	if has_node("ReloadSound"): reload_sound = $ReloadSound
	if has_node("EmptySound"): empty_sound = $EmptySound
	if has_node("WeaponAnimator"): animator = $WeaponAnimator
	if has_node("CockSound"): cock_sound = $CockSound
	if fire_sound:
		fire_sound.stream = load("res://assets/audio/weapons/shotgun_shot.mp3")
		fire_sound.volume_db = -2.0
	if reload_sound:
		reload_sound.stream = load("res://assets/audio/weapons/reload.mp3")
		reload_sound.volume_db = -3.0
	if cock_sound:
		cock_sound.stream = load("res://assets/audio/weapons/shotgun_pump.mp3")
		cock_sound.volume_db = -5.0
	if empty_sound:
		empty_sound.stream = load("res://assets/audio/weapons/gun_empty_click.mp3")
		empty_sound.volume_db = -8.0
	on_reload_start.connect(func():
		_play_reload_sound()
		if animator: animator.grief_reload()
	)
	# The model's sling hangs across the view. Hidden here so saving the scene can't bring it back.
	var strap := find_child("belt_low", true, false) as Node3D
	if strap: strap.visible = false
	if animator: animator.grief_equip()

const BOTH_KICK: float = 15.0          # m/s, away from where you point it
const BOTH_SPREAD: float = 1.7
var _both: bool = false

func _alt() -> void:
	_both = true
	_fire()
	_after_fire()
	_after_fire()
	_both = false
	fire_timer.start(fire_rate * 1.5)
	if player and "velocity" in player:
		var back: Vector3 = get_camera().global_transform.basis.z
		player.velocity += back * BOTH_KICK
		if back.y > 0.35 and player.is_on_floor():
			player.velocity += player.up_direction * 3.0

func _fire() -> void:
	current_ammo -= alt_cost if _both else 1
	can_fire = false
	fire_timer.start()
	if animator: animator.grief_fire()
	if fire_sound and fire_sound.stream:
		fire_sound.pitch_scale = randf_range(0.93, 1.0)
		fire_sound.play()
	_play_cock_delayed()
	var cam := get_camera()
	if cam:
		var space: PhysicsDirectSpaceState3D = cam.get_world_3d().direct_space_state
		var forward: Vector3 = -cam.global_transform.basis.z
		var right: Vector3 = cam.global_transform.basis.x
		var up: Vector3 = cam.global_transform.basis.y
		var player_node = get_tree().get_first_node_in_group("player")
		var spread: float = pellet_spread * (BOTH_SPREAD if _both else 1.0)
		var any_hit := false
		for i in range(pellet_count * (2 if _both else 1)):
			# Pellet 0 flies dead centre so a point-blank shot always connects.
			var sx: float = 0.0 if i == 0 else randf_range(-spread, spread)
			var sy: float = 0.0 if i == 0 else randf_range(-spread, spread)
			var direction: Vector3 = (forward + right * sx + up * sy).normalized()
			var from: Vector3 = cam.global_position
			var end: Vector3 = from + direction * range
			var exclude: Array = []
			if player_node: exclude.append(player_node)
			var to: Vector3 = end
			var path: Array = []
			var hits_remaining: int = pierce_count
			while hits_remaining > 0:
				var query := PhysicsRayQueryParameters3D.create(from, to)
				query.exclude = exclude
				var result: Dictionary = cast(space, query)
				direction = result["dir"]          # a portal on the way may have turned it
				to = query.to
				path.append_array(result["path"])
				if not result.has("collider"):
					break
				var hit = result["collider"]
				var hit_pos: Vector3 = result["position"]
				end = hit_pos
				if hit.has_method("take_damage"):
					var dist: float = cam.global_position.distance_to(hit_pos)
					var fall: float = clampf(remap(dist, FALLOFF_NEAR, FALLOFF_FAR, DAMAGE_NEAR_MULT, DAMAGE_FAR_MULT),
						DAMAGE_FAR_MULT, DAMAGE_NEAR_MULT)
					_apply_hit(hit, hit_pos, result["normal"], direction, damage * fall)
					any_hit = true
					exclude.append(hit)
					from = hit_pos + direction * 0.1
					hits_remaining -= 1
				else:
					_apply_hit(hit, hit_pos, result["normal"], direction)   # wall: sparks, and the pellet stops here
					break
			_tracer(end, path)
		if any_hit:
			do_shake(0.3)
	if muzzle_flash:
		muzzle_flash.restart()
		muzzle_flash.emitting = true
	ammo_changed.emit(current_ammo, magazine_size)
	on_fire.emit()
	if current_ammo <= 0:
		on_empty.emit()
		if empty_sound: empty_sound.play()

func _play_cock_delayed() -> void:
	await get_tree().create_timer(0.3).timeout
	if cock_sound and visible:     # not if you switched away meanwhile
		cock_sound.pitch_scale = randf_range(0.95, 1.05)
		cock_sound.play()

func on_draw() -> void:
	if animator: animator.grief_equip()
