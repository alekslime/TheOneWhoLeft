extends CharacterBody3D

# --- NODES ---
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var hud = get_tree().get_first_node_in_group("hud")
@onready var body_shape: CollisionShape3D = $CollisionShape3D
@onready var footstep_sound: AudioStreamPlayer = $FootstepSound
@onready var rage_activate_sound: AudioStreamPlayer = $RageActivateSound
@onready var rage_breathing_sound: AudioStreamPlayer = $RageBreathingSound
@onready var hit_sound: AudioStreamPlayer = $HitSound
@onready var death_sound: AudioStreamPlayer = $DeathSound

var weapon_manager = null
var footstep_timer := 0.0
var _step_db := 0.0
var is_dead := false
var current_audio_pitch := 1.0

# --- HEALTH ---
var max_health: float = 100.0
var current_health: float = 100.0

# --- SPEED ---
const RUN_SPEED := 11.0
const CROUCH_SPEED := 5.5
const JUMP_VELOCITY := 10.0
const GRAVITY := 42.0   # heavier, shorter hang time
const MAX_FALL_SPEED := 70.0
const DEATH_CAM_HEIGHT := 0.2

# --- ACCELERATION ---
const ACCEL_GROUND := 90.0
const FRICTION := 150.0   # stops fast, no sliding
const AIR_ACCEL := 35.0   # less air steering
const OVERSPEED_DECAY := 45.0    # how fast extra speed (from dash/slide) bleeds off on the ground
const OVERSPEED_STEER := 4.0     # how fast you can turn while carrying extra speed
const COYOTE_TIME := 0.10
const JUMP_BUFFER := 0.12

# --- DASH ---
const MAX_DASHES := 3
const DASH_SPEED := 28.0
const DASH_TIME := 0.14
const DASH_EXIT_SPEED := 12.0
const DASH_RECHARGE := 1.1      # seconds per charge (charges refill one after another)
var dash_timers: Array = []      # one entry per used charge; only the first one counts down
var is_dashing := false
var dash_timer := 0.0
var dash_dir := Vector3.ZERO
var last_dash_time := -10.0

# --- SLIDE ---
const SLIDE_SPEED := 15.0
const SLIDE_DECEL := 14.0
const SLIDE_END_SPEED := 5.0
const SLIDE_COOLDOWN := 0.5
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 0.9
const CROUCH_HEAD_Y := 0.0
var is_sliding := false
var is_crouched := false
var slide_dir := Vector3.ZERO
var slide_speed := 0.0
var slide_cooldown := 0.0

# --- SLAM ---
const SLAM_SPEED := 45.0
const SLAM_RADIUS := 7.0
const SLAM_DAMAGE := 90.0
const SLAM_BOUNCE_WINDOW := 0.3
var is_slamming := false
var slam_jump_timer := 0.0
var last_slam_time := -10.0

# --- GUN RECOIL (view kick that recovers quickly) ---
const RECOIL_RECOVERY := 14.0
var recoil_pitch := 0.0
var recoil_roll := 0.0

var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var fov_kick := 0.0
var default_head_y := 0.65
var _was_grounded := true
var _capsule: CapsuleShape3D = null

# --- MOUSE LOOK ---
var MOUSE_SENSITIVITY = 0.0012
var pitch := 0.0

# --- CAMERA BOB ---
const BOB_FREQUENCY = 7.5
const BOB_AMPLITUDE = 0.04
var bob_timer := 0.0
var default_camera_y := 0.0

# --- CAMERA FOV ---
var base_fov: float = 90.0      # set from the Settings menu
const FOV_SPEED_BONUS = 3.0   # extra FOV at dash speed
const FOV_SMOOTH = 18.0   # tighter, less soft
const FOV_ADS_MULTIPLIER := 0.65
var is_ads := false
var space_fov := 0.0            # above 0 a space trick sets the view angle (DollyZone)

# --- STATE ---
var current_speed := RUN_SPEED

# --- CALM (story places: a slow walk, no weapons, no dash, slide, jump or rage) ---
const CALM_SPEED := 3.6
var calm := false

# --- WARY (story levels between fights: dread pace, gun lowered, no dash, slide or slam; see story/pace.gd) ---
const WARY_SPEED := 5.0
const WARY_GUN_DROP := Vector3(0.02, -0.14, 0.06)   # how far the lowered gun hangs
const WARY_GUN_TILT := -0.5                          # radians, muzzle toward the floor
var wary := false
var _gun_rest := Transform3D()
var _gun_tween: Tween

# --- SCREEN SHAKE ---
const SHAKE_DECAY = 5.0
var shake_intensity := 0.0
var shake_scale: float = 1.0    # set from the Settings menu

# --- LANDING BOB ---
var was_in_air := false
var land_bob_timer := 0.0
const LAND_BOB_DURATION := 0.18
const LAND_BOB_AMOUNT := 0.12   # heavier landing

# --- RAGE ---
const RAGE_PER_KILL = 25.0
const RAGE_PER_DAMAGE = 0.8
const RAGE_DURATION = 8.0
const RAGE_SPEED_MULTIPLIER = 1.25
const RAGE_DAMAGE_MULTIPLIER = 1.5
var rage := 0.0
var is_raging := false
var rage_timer := 0.0
var rage_vignette_alpha := 0.0
var gore_ads := false

# --- BLINK (blink.gd): eyes shut, nothing can see you ---
var blink: Blink

# --- SENSES (senses.gd): what being hurt, dashing, sliding and landing sound and look like ---
const Senses := preload("res://scenes/player/senses.gd")
var senses: Node

const STEP_HEIGHT := 0.4

# --- GRAVITY FRAME ---
# Which way is up for the player. Identity = normal (+Y). GravityZones and Portals change it; all the
# movement code below runs in this frame, so jumping, dashing, sliding and slamming work on any wall.
const GRAVITY_TURN_SPEED := 5.0           # radians per second when up changes smoothly
var grav_frame := Basis()
var default_up := Vector3.UP              # up when no GravityZone holds the player
var _grav_zones: Array = []

# Slow motion is the player's; it must not outlive them into the next scene.
func _exit_tree() -> void:
	GameManager.reset_time()


func _ready() -> void:
	weapon_manager = $Head/Camera3D/WeaponHolder
	if weapon_manager == null:
		push_error("WeaponHolder not found!")
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	default_camera_y = camera.position.y
	default_head_y = head.position.y
	_step_db = footstep_sound.volume_db
	if body_shape and body_shape.shape is CapsuleShape3D:
		_capsule = (body_shape.shape as CapsuleShape3D).duplicate()
		body_shape.shape = _capsule
	_update_dash_hud()
	_gun_rest = weapon_manager.transform
	blink = Blink.new()
	blink.name = "Blink"
	add_child(blink)
	senses = Senses.new()
	senses.name = "Senses"
	add_child(senses)


# Between fights in a story level: walk, gun down. A fight sets it back (story/pace.gd).
func set_wary(on: bool) -> void:
	if on == wary:
		return
	wary = on
	if _gun_tween:
		_gun_tween.kill()
	var to := _gun_rest
	if on:
		to = Transform3D(_gun_rest.basis.rotated(Vector3.RIGHT, WARY_GUN_TILT), _gun_rest.origin + WARY_GUN_DROP)
	_gun_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT if on else Tween.EASE_OUT)
	_gun_tween.tween_property(weapon_manager, "transform", to, 1.1 if on else 0.18)


func set_calm(on: bool) -> void:
	calm = on
	weapon_manager.visible = not on
	weapon_manager.set_process_input(not on)
	$Head/Camera3D/Hand.visible = not on
	$Head/Camera3D/MeleeSystem.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


func _input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventMouseMotion:
		rotate_object_local(Vector3.UP, -event.relative.x * MOUSE_SENSITIVITY)
		pitch = clamp(pitch - event.relative.y * MOUSE_SENSITIVITY, -1.4, 1.4)
		head.rotation.x = pitch
	if event.is_action_pressed("ui_cancel"):
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


const AUDIO_PITCH_EASE := 5.0   # per real second

# GameManager owns the time scale; the player's sounds follow its slow motion.
func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	current_audio_pitch = lerpf(current_audio_pitch, GameManager.slowmo_target, 1.0 - exp(-AUDIO_PITCH_EASE * real))
	rage_breathing_sound.pitch_scale = current_audio_pitch
	rage_activate_sound.pitch_scale = current_audio_pitch


func _physics_process(delta: float) -> void:
	_update_gravity_frame(delta)
	velocity = grav_frame.inverse() * velocity      # into the gravity frame: y is up from here on
	_physics_local(delta)
	velocity = grav_frame * velocity


func _physics_local(delta: float) -> void:
	if is_dead:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = maxf(velocity.y - GRAVITY * delta, -MAX_FALL_SPEED)
		_move()
		return
	_tick_timers(delta)

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish_dir := (_yaw_basis() * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if calm:
		_handle_gravity(delta)
		_handle_movement(delta, wish_dir)
		_handle_camera(delta)
		_handle_footsteps(delta)
		_move()
		return

	if not wary:
		_handle_dash_input(wish_dir)
		_handle_slide_input(wish_dir)
		_handle_slam_input()

	if is_dashing:
		_process_dash(delta)
	else:
		_handle_gravity(delta)
		if is_sliding:
			_process_slide(delta, wish_dir)
		else:
			_handle_movement(delta, wish_dir)
		_handle_jump()

	_handle_crouch_state(delta)
	_handle_camera(delta)
	_handle_rage(delta)
	_handle_footsteps(delta)
	_handle_ads_input()
	if weapon_manager:
		weapon_manager.handle_input(delta)
	_move()
	_after_move(wish_dir)


func _tick_timers(delta: float) -> void:
	if is_on_floor():
		coyote_timer = COYOTE_TIME
	else:
		coyote_timer -= delta
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = JUMP_BUFFER
	else:
		jump_buffer_timer -= delta
	slide_cooldown -= delta
	slam_jump_timer -= delta

	# Dash charges refill one after another.
	if not dash_timers.is_empty():
		dash_timers[0] -= delta
		if dash_timers[0] <= 0.0:
			dash_timers.pop_front()
		_update_dash_hud()


func _handle_gravity(delta: float) -> void:
	if is_slamming:
		velocity.y = -SLAM_SPEED
		return
	if not is_on_floor():
		velocity.y = maxf(velocity.y - GRAVITY * delta, -MAX_FALL_SPEED)


func _handle_jump() -> void:
	if jump_buffer_timer > 0.0 and (is_on_floor() or coyote_timer > 0.0):
		var jump_v := JUMP_VELOCITY
		if slam_jump_timer > 0.0:
			jump_v *= 1.6          # slam bounce: jump right after landing a slam
			slam_jump_timer = 0.0
		velocity.y = jump_v
		senses.jump()
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		if is_sliding:
			_end_slide()           # slide-jump keeps your speed
			velocity.x *= 1.08
			velocity.z *= 1.08


func _handle_movement(delta: float, wish_dir: Vector3) -> void:
	var rage_boost := RAGE_SPEED_MULTIPLIER if is_raging else 1.0
	var target_speed := (CROUCH_SPEED if is_crouched else RUN_SPEED) * rage_boost
	if calm:
		target_speed = CALM_SPEED
	elif wary:
		target_speed = minf(target_speed, WARY_SPEED)
	current_speed = target_speed
	var horiz := Vector3(velocity.x, 0.0, velocity.z)

	if is_on_floor():
		if wish_dir != Vector3.ZERO:
			if horiz.length() <= target_speed * 1.02:
				horiz = horiz.move_toward(wish_dir * target_speed, ACCEL_GROUND * delta)
			else:
				# Carrying extra speed (dash / slide / hop): steer it, bleed it off slowly.
				var spd := maxf(horiz.length() - OVERSPEED_DECAY * delta, target_speed)
				var dir := horiz.normalized().lerp(wish_dir, clampf(OVERSPEED_STEER * delta, 0.0, 1.0))
				horiz = dir.normalized() * spd
		else:
			horiz = horiz.move_toward(Vector3.ZERO, FRICTION * delta)
	else:
		# Air control: you can add speed toward where you want to go, but your momentum is kept.
		if wish_dir != Vector3.ZERO:
			var along := horiz.dot(wish_dir)
			var add := clampf(target_speed - along, 0.0, AIR_ACCEL * delta)
			horiz += wish_dir * add

	velocity.x = horiz.x
	velocity.z = horiz.z


# ── DASH ─────────────────────────────────────────────────────────────────────

func _handle_dash_input(wish_dir: Vector3) -> void:
	if not Input.is_action_just_pressed("dash") or is_dashing:
		return
	if dash_timers.size() >= MAX_DASHES:
		return
	var dir := wish_dir if wish_dir != Vector3.ZERO else -_yaw_basis().z
	dir.y = 0.0
	dash_dir = dir.normalized()
	is_dashing = true
	dash_timer = DASH_TIME
	dash_timers.append(DASH_RECHARGE)
	last_dash_time = Time.get_ticks_msec() / 1000.0
	fov_kick = 7.0
	shake(0.05)
	senses.dash()
	if is_sliding:
		_end_slide()
	is_slamming = false
	_update_dash_hud()


func _process_dash(delta: float) -> void:
	dash_timer -= delta
	velocity = dash_dir * DASH_SPEED       # horizontal burst, you are invulnerable while it lasts
	if dash_timer <= 0.0:
		is_dashing = false
		velocity.x = dash_dir.x * DASH_EXIT_SPEED
		velocity.z = dash_dir.z * DASH_EXIT_SPEED


func _update_dash_hud() -> void:
	if hud == null or not hud.has_method("update_dash_charges"):
		return
	var charges: int = MAX_DASHES - dash_timers.size()
	var arr: Array = []
	for i in MAX_DASHES:
		if i < charges:
			arr.append(0.0)
		else:
			arr.append(dash_timers[i - charges])
	hud.update_dash_charges(charges, arr, DASH_RECHARGE)


# ── SLIDE ────────────────────────────────────────────────────────────────────

func _handle_slide_input(wish_dir: Vector3) -> void:
	if Input.is_action_just_pressed("slide") and is_on_floor():
		_start_slide(wish_dir)


func _start_slide(wish_dir: Vector3) -> void:
	if is_sliding or is_dashing or slide_cooldown > 0.0:
		return
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if horiz.length() > 2.0:
		slide_dir = horiz.normalized()
	elif wish_dir != Vector3.ZERO:
		slide_dir = wish_dir
	else:
		slide_dir = -_yaw_basis().z
		slide_dir.y = 0.0
		slide_dir = slide_dir.normalized()
	slide_speed = maxf(horiz.length(), SLIDE_SPEED)
	is_sliding = true
	shake(0.03)
	senses.slide(true)


func _process_slide(delta: float, wish_dir: Vector3) -> void:
	if not is_on_floor() or not Input.is_action_pressed("slide") or slide_speed < SLIDE_END_SPEED:
		_end_slide()
		return
	if wish_dir != Vector3.ZERO:
		slide_dir = slide_dir.lerp(wish_dir, clampf(2.5 * delta, 0.0, 1.0)).normalized()
	slide_speed = maxf(slide_speed - SLIDE_DECEL * delta, 0.0)
	velocity.x = slide_dir.x * slide_speed
	velocity.z = slide_dir.z * slide_speed


func _end_slide() -> void:
	if is_sliding:
		senses.slide(false)
		is_sliding = false
		slide_cooldown = SLIDE_COOLDOWN


func _handle_crouch_state(delta: float) -> void:
	if is_sliding and not is_crouched:
		_set_crouched(true)
	elif not is_sliding and is_crouched:
		# Only stand up if there is room above you.
		if not test_move(global_transform, grav_frame.y * (STAND_HEIGHT - CROUCH_HEIGHT)):
			_set_crouched(false)
	var target_y := CROUCH_HEAD_Y if is_crouched else default_head_y
	head.position.y = lerpf(head.position.y, target_y, clampf(delta * 14.0, 0.0, 1.0))


func _set_crouched(value: bool) -> void:
	is_crouched = value
	if _capsule == null:
		return
	if value:
		_capsule.height = CROUCH_HEIGHT
		body_shape.position.y = -(STAND_HEIGHT - CROUCH_HEIGHT) / 2.0
	else:
		_capsule.height = STAND_HEIGHT
		body_shape.position.y = 0.0


# ── SLAM ─────────────────────────────────────────────────────────────────────

func _handle_slam_input() -> void:
	if Input.is_action_just_pressed("slide") and not is_on_floor() and not is_slamming and not is_dashing:
		is_slamming = true
		velocity.x *= 0.2
		velocity.z *= 0.2
		velocity.y = -SLAM_SPEED


func _after_move(wish_dir: Vector3) -> void:
	var grounded := is_on_floor()
	if is_slamming and grounded:
		_slam_impact()
	elif grounded and not _was_grounded:
		# Landed while holding the slide key: slide straight away.
		if Input.is_action_pressed("slide") and not is_slamming:
			_start_slide(wish_dir)
	_was_grounded = grounded


func _slam_impact() -> void:
	is_slamming = false
	last_slam_time = Time.get_ticks_msec() / 1000.0
	slam_jump_timer = SLAM_BOUNCE_WINDOW
	shake(0.22)
	senses.slam()
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("is_dead") == true:
			continue
		var d: float = global_position.distance_to(e.global_position)
		if d <= SLAM_RADIUS and e.has_method("take_damage"):
			e.take_damage(SLAM_DAMAGE * (1.0 - 0.5 * (d / SLAM_RADIUS)))
	if hud and hud.has_method("flash_crit"):
		hud.flash_crit()


func _handle_camera(delta: float) -> void:
	_handle_recoil(delta)
	_handle_camera_bob(delta)
	_handle_camera_fov(delta)
	_handle_screen_shake(delta)
	_handle_landing_bob(delta)


# Called by weapons when they fire: kicks the view up and tilts it slightly.
func kick(pitch_deg: float, roll_deg: float = 0.0) -> void:
	recoil_pitch = clampf(recoil_pitch + deg_to_rad(pitch_deg), 0.0, deg_to_rad(8.0))
	recoil_roll += deg_to_rad(roll_deg)


func _handle_recoil(delta: float) -> void:
	var t := clampf(delta * RECOIL_RECOVERY, 0.0, 1.0)
	recoil_pitch = lerpf(recoil_pitch, 0.0, t)
	recoil_roll = lerpf(recoil_roll, 0.0, t)
	camera.rotation.x = recoil_pitch
	camera.rotation.z = recoil_roll


func _handle_camera_bob(delta: float) -> void:
	var horizontal_velocity = Vector3(velocity.x, 0, velocity.z)
	var speed = horizontal_velocity.length()
	if is_on_floor() and speed > 0.5 and not is_sliding and not is_dashing:
		bob_timer += delta * BOB_FREQUENCY * (0.8 if calm else 1.0)
		camera.position.y = default_camera_y + sin(bob_timer) * BOB_AMPLITUDE
	else:
		bob_timer = 0.0
		camera.position.y = lerp(camera.position.y, default_camera_y, minf(delta * 10.0, 1.0))


func _handle_camera_fov(delta: float) -> void:
	var target_fov: float
	fov_kick = lerpf(fov_kick, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	if is_ads:
		target_fov = base_fov * FOV_ADS_MULTIPLIER
	else:
		var horiz_speed := Vector3(velocity.x, 0.0, velocity.z).length()
		var speed_t := clampf((horiz_speed - RUN_SPEED) / (DASH_SPEED - RUN_SPEED), 0.0, 1.0)
		target_fov = base_fov + speed_t * FOV_SPEED_BONUS + fov_kick
		if space_fov > 0.0:
			target_fov = space_fov + fov_kick
	camera.fov = lerp(camera.fov, target_fov, clampf(delta * FOV_SMOOTH, 0.0, 1.0))



# `from`: where it came from, for the mark on the HUD that points that way.
# `always`: reaches you even with your eyes shut (the Hostess).
func take_damage(amount: float, from := Vector3.INF, always := false) -> void:
	if is_dead or is_dashing or (Blink.hidden and not always):
		return   # nothing touches you in a dash, or while your eyes are shut
	current_health -= amount * GameManager.damage_taken
	shake(0.06)
	senses.hurt(amount, from)
	if weapon_manager and weapon_manager.current_weapon:
		if weapon_manager.current_weapon.has_method("on_player_damaged"):
			weapon_manager.current_weapon.on_player_damaged()
	if hit_sound and not hit_sound.playing:
		hit_sound.pitch_scale = randf_range(0.9, 1.1)
		hit_sound.play()
	if hud:
		hud.update_health(current_health, max_health)
		hud.flash_damage()
	if current_health <= 0:
		die()


func die() -> void:
	if is_dead:
		return
	is_dead = true
	current_health = 0
	GameManager.reset_time()
	velocity.x = 0.0
	velocity.z = 0.0
	if death_sound:
		death_sound.play()
	if hud:
		hud.update_health(0, max_health)
		hud.show_death_screen()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if weapon_manager and weapon_manager.current_weapon:
		weapon_manager.current_weapon.can_fire = false
	footstep_sound.stop()
	rage_breathing_sound.stop()
	_drop_camera()


func _drop_camera() -> void:
	var holder: Node3D = camera.get_node_or_null("WeaponHolder") as Node3D
	if holder:
		holder.visible = false
	var hand: Node3D = camera.get_node_or_null("Hand") as Node3D
	if hand:
		hand.visible = false

	var from: Vector3 = head.global_position
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var origin_to_floor: float = STAND_HEIGHT * 0.5
	if is_on_floor() and not hit.is_empty():
		origin_to_floor = global_position.y - (hit["position"] as Vector3).y
	var rest_y: float = DEATH_CAM_HEIGHT - origin_to_floor
	var side: float = 1.0 if randf() < 0.5 else -1.0

	var tween: Tween = create_tween()
	tween.tween_property(head, "position:y", rest_y, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(head, "rotation:x", 0.1, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(camera, "rotation:z", side * deg_to_rad(78.0), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(camera, "position", Vector3(0.0, default_camera_y, 0.0), 0.3)
	tween.parallel().tween_property(self, "rotation:y", rotation.y + side * 0.5, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(head, "position:y", rest_y + 0.12, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(head, "position:y", rest_y, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func shake(intensity: float) -> void:
	shake_intensity = intensity * shake_scale


func _handle_screen_shake(delta: float) -> void:
	if shake_intensity > 0:
		shake_intensity = lerp(shake_intensity, 0.0, minf(SHAKE_DECAY * delta, 1.0))
		camera.position.x = randf_range(-shake_intensity, shake_intensity)
		camera.position.y = default_camera_y + randf_range(-shake_intensity, shake_intensity)
	else:
		camera.position.x = lerp(camera.position.x, 0.0, minf(delta * 10.0, 1.0))


func _handle_landing_bob(delta: float) -> void:
	var on_floor = is_on_floor()
	if was_in_air and on_floor:
		land_bob_timer = LAND_BOB_DURATION
		senses.land()
		shake(0.02)
		if weapon_manager and weapon_manager.current_weapon:
			if weapon_manager.current_weapon.has_method("on_player_land"):
				weapon_manager.current_weapon.on_player_land(1.0)
	was_in_air = not on_floor
	if land_bob_timer > 0:
		land_bob_timer -= delta
		var t = 1.0 - (land_bob_timer / LAND_BOB_DURATION)
		var bob = sin(t * PI) * LAND_BOB_AMOUNT
		camera.position.y = default_camera_y - bob


func _handle_footsteps(delta: float) -> void:
	var on_floor = is_on_floor()
	var speed = Vector3(velocity.x, 0, velocity.z).length()
	if on_floor and speed > 1.0 and not is_sliding and not is_dashing:
		var interval = 0.56 if calm else (0.46 if wary else 0.3)
		footstep_timer -= delta
		if footstep_timer <= 0:
			footstep_sound.pitch_scale = current_audio_pitch * randf_range(0.88, 1.1)
			footstep_sound.volume_db = _step_db + randf_range(-2.5, 0.5) - (5.0 if calm or wary else 0.0)
			footstep_sound.play()
			footstep_timer = interval
	else:
		footstep_timer = 0.1


func add_rage(amount: float) -> void:
	rage = min(rage + amount, 100.0)
	if hud:
		hud.update_rage(rage)


func _activate_rage() -> void:
	is_raging = true
	rage_timer = RAGE_DURATION
	shake(0.08)
	if hud:
		hud.flash_damage()
	rage_activate_sound.play()
	rage_breathing_sound.play()
	GameManager.set_slowmo(0.4)


func _handle_rage(delta: float) -> void:
	if Input.is_action_just_pressed("rage") and rage >= 100.0 and not is_raging:
		_activate_rage()
	if is_raging:
		rage_timer -= delta / Engine.time_scale
		rage_vignette_alpha = 0.2 + sin(rage_timer * 4.0) * 0.08
		if hud:
			hud.set_rage_vignette(rage_vignette_alpha)
			hud.update_rage(rage_timer / RAGE_DURATION * 100.0)
		if rage_timer <= 0:
			is_raging = false
			rage = 0.0
			rage_vignette_alpha = 0.0
			rage_breathing_sound.stop()
			GameManager.set_slowmo(1.0)
			if hud:
				hud.set_rage_vignette(0.0)
				hud.update_rage(0.0)


func heal(amount: float) -> void:
	if is_dead:
		return
	current_health = min(current_health + amount, max_health)
	if hud:
		hud.update_health(current_health, max_health)
		hud.flash_heal()

func _handle_ads_input() -> void:
	if gore_ads:
		is_ads = true
		return
	var wm = weapon_manager
	if not wm or not wm.get("current_weapon"):
		return
	var weapon = wm.current_weapon
	if weapon.weapon_name == "The Flame":
		return
	if Input.is_action_just_pressed("ads"):
		is_ads = true
		weapon.start_ads()
	elif Input.is_action_just_released("ads"):
		is_ads = false
		weapon.stop_ads()
	if is_ads and not Input.is_action_pressed("ads"):
		is_ads = false
		weapon.stop_ads()

func _handle_step_climb() -> void:
	if is_on_floor():
		return
	if not test_move(global_transform, grav_frame.y * STEP_HEIGHT):
		velocity.y = 4.0


# ── GRAVITY FRAME ────────────────────────────────────────────────────────────

# The body's facing, seen from inside the gravity frame (a pure yaw).
func _yaw_basis() -> Basis:
	return grav_frame.inverse() * global_transform.basis


func _move() -> void:
	velocity = grav_frame * velocity
	up_direction = grav_frame.y
	move_and_slide()
	velocity = grav_frame.inverse() * velocity


func gravity_up() -> Vector3:
	for i in range(_grav_zones.size() - 1, -1, -1):
		var z = _grav_zones[i]
		if is_instance_valid(z):
			return z.up_at(global_position)
	return default_up


func enter_gravity_zone(zone: Node) -> void:
	if not _grav_zones.has(zone):
		_grav_zones.append(zone)


func exit_gravity_zone(zone: Node) -> void:
	_grav_zones.erase(zone)


# Turn up toward gravity_up(), around the middle of the body so a flip feels like rolling over.
func _update_gravity_frame(delta: float) -> void:
	var target := gravity_up().normalized()
	var up := grav_frame.y
	var angle := up.angle_to(target)
	if angle < 0.0005:
		return
	var axis := up.cross(target)
	if axis.length() < 0.0001:                   # exactly upside down: roll over sideways
		axis = grav_frame.x
	var step := minf(angle, GRAVITY_TURN_SPEED * delta * (1.0 + angle))
	_rotate_frame(Basis(axis.normalized(), step))


func _rotate_frame(r: Basis) -> void:
	var pivot := global_position + grav_frame.y * 0.9
	grav_frame = (r * grav_frame).orthonormalized()
	global_transform = Transform3D((r * global_transform.basis).orthonormalized(), pivot + r * (global_position - pivot))


# Called by a Portal or LoopTrigger: move the player through `m` (no scale), keeping momentum.
# `up`, if given, is the way up once through (where a trick leaves a gravity zone for good).
func pass_through(m: Transform3D, up := Vector3.ZERO) -> void:
	var r := m.basis.orthonormalized()
	var was_up := gravity_up()
	global_transform = Transform3D((r * global_transform.basis).orthonormalized(), m * global_position)
	velocity = r * velocity
	grav_frame = (r * grav_frame).orthonormalized()
	# Inside a gravity zone the up you stand by is the zone's: carry that one, not the old default.
	default_up = (r * (was_up if not _grav_zones.is_empty() else default_up)).normalized()
	if up != Vector3.ZERO:
		default_up = up.normalized()
	reset_physics_interpolation()
