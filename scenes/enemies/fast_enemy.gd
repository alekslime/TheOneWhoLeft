extends CharacterBody3D

# --- STATS ---
@export var max_health: float = 45.0
@export var move_speed: float = 13   # was 25 (x0.7 from the spawner = ~9, player runs 11)
@export var attack_damage: float = 8.0
@export var attack_range: float = 1.8
@export var chase_range: float = 28.0
@export var leap_range: float = 7.0

# --- THE PATTERN (readable, so it can be aimed at) ---
#   1. ORBIT   circle the player in ONE direction for ~2s, drifting closer (smooth, no jitter)
#   2. WINDUP  stop dead and glow orange for 0.4s  <- the tell
#   3. LEAP    one straight committed lunge, no steering
#   4. RECOVER stand still for 0.7s after landing  <- the shot window
const LEAP_SPEED := 17.0
const LEAP_UPWARD := 4.5
const LEAP_COOLDOWN_MIN := 2.5
const LEAP_COOLDOWN_MAX := 4.0
const LEAP_DAMAGE := 15.0
const WINDUP_TIME := 0.4
const RECOVER_TIME := 0.7
const ORBIT_SWITCH_MIN := 1.4
const ORBIT_SWITCH_MAX := 2.4
const ORBIT_ACCEL := 60.0        # how fast velocity turns toward where it wants to go (no instant jitter)
var leap_cooldown_timer := 0.0
var is_leaping := false
var leap_time := 0.0
var leap_hit := false
var lunge_dir := Vector3.ZERO
var action_timer := 0.0
var orbit_dir := 1.0
var orbit_timer := 0.0

# --- STATE ---
var current_health: float
var player: CharacterBody3D = null
var is_dead: bool = false

# --- HIT FLASH ---
var flash_timer := 0.0
const FLASH_DURATION := 0.08
var windup_material: StandardMaterial3D = null
var flash_material: StandardMaterial3D = null

# --- STAGGER ---
# Angels stagger easily — they're unraveling, not tough
var stagger_timer := 0.0
const STAGGER_DURATION := 0.18
const STAGGER_THRESHOLD := 12.0
var damage_accumulator := 0.0
var is_staggered := false

const GRAVITY = 24.0

# --- ANIMATION ---
# Loaded by path, so it works even before Godot has registered the class name.
const ModelScript = preload("res://enemies/enemy_model.gd")
const RUN_CLIP_SPEED := 7.1      # m/s the run covers at normal speed (stops foot sliding)
# Pieces of the one jump-attack clip: [start time, playback speed]
const CLIP_CROUCH := [0.05, 1.0]     # wind-up
const CLIP_AIR := [0.55, 2.6]        # flight
const CLIP_LAND := [1.55, 2.0]       # slam and stand up
const CLIP_SWIPE := [1.35, 1.2]      # close-range attack
const DEATH_SPEED := 1.6
const CORPSE_TIME := 2.4
var _shown_state: State = State.IDLE
var _swing_time := 0.0

# --- NODES ---
@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var model: ModelScript = $Model
var meshes: Array = []           # every mesh on the character, for the glow and the hit flash
@onready var hit_sound: AudioStreamPlayer = $HitSound
@onready var death_sound: AudioStreamPlayer = $DeathSound
@onready var attack_timer: Timer = $AttackTimer

@export var health_pickup_scene: PackedScene

enum State { IDLE, CHASE, WINDUP, LEAP, RECOVER, ATTACK, DEAD }
var state: State = State.IDLE


func _ready() -> void:
	add_to_group("enemies")
	current_health = max_health
	player = get_tree().get_first_node_in_group("player")
	attack_timer.timeout.connect(_on_attack_timer_timeout)
	attack_timer.start()
	leap_cooldown_timer = randf_range(0.5, LEAP_COOLDOWN_MAX)
	orbit_dir = 1.0 if randf() > 0.5 else -1.0
	orbit_timer = randf_range(ORBIT_SWITCH_MIN, ORBIT_SWITCH_MAX)
	meshes = model.find_children("*", "MeshInstance3D", true, false)
	flash_material = StandardMaterial3D.new()
	windup_material = StandardMaterial3D.new()
	windup_material.albedo_color = Color(1.0, 0.45, 0.1)
	windup_material.emission_enabled = true
	windup_material.emission = Color(1.0, 0.5, 0.1)
	windup_material.emission_energy_multiplier = 3.0
	# Angels flash cold blue — not red. They're not evil, just broken.
	flash_material.albedo_color = Color(0.3, 0.4, 1.0)
	flash_material.emission_enabled = true
	flash_material.emission = Color(0.4, 0.5, 1.0)
	flash_material.emission_energy_multiplier = 2.0


func _physics_process(delta: float) -> void:
	if is_dead:
		_handle_gravity(delta)      # a kill mid-leap still falls to the floor
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	_handle_gravity(delta)
	_handle_stagger(delta)
	_handle_leap_cooldown(delta)
	if not is_staggered:
		_update_state(delta)
		_handle_state(delta)
	_handle_flash(delta)
	move_and_slide()
	_animate(delta)


func _set_look(material: Material) -> void:
	for m in meshes:
		m.material_override = material


func _animate(delta: float) -> void:
	_swing_time -= delta
	var changed := state != _shown_state
	_shown_state = state
	if player == null:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	# Run the way it's actually moving while circling; otherwise face the player.
	if state == State.CHASE and speed > 1.0 and not is_staggered:
		model.face(model.global_position + Vector3(velocity.x, 0.0, velocity.z))
	elif state != State.LEAP:
		model.face(Blink.spot(player))
	match state:
		State.WINDUP:
			if changed:
				model.play("leap", CLIP_CROUCH[1], CLIP_CROUCH[0])
		State.LEAP:
			if changed:
				model.face(model.global_position + lunge_dir)
				model.play("leap", CLIP_AIR[1], CLIP_AIR[0])
		State.RECOVER:
			if changed:
				model.play("leap", CLIP_LAND[1], CLIP_LAND[0])
		_:
			if _swing_time > 0.0:
				return
			if state == State.CHASE and speed > 0.5:
				model.play("run", clampf(speed / RUN_CLIP_SPEED, 0.7, 1.8))
			else:
				model.play("idle")


func _handle_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta


func _handle_stagger(delta: float) -> void:
	if is_staggered:
		stagger_timer -= delta
		var away = (global_position - player.global_position).normalized()
		velocity.x = away.x * 4.0
		velocity.z = away.z * 4.0
		if stagger_timer <= 0:
			is_staggered = false


func _handle_leap_cooldown(delta: float) -> void:
	if leap_cooldown_timer > 0.0:
		leap_cooldown_timer -= delta


func _start_windup() -> void:
	state = State.WINDUP
	action_timer = WINDUP_TIME
	leap_cooldown_timer = randf_range(LEAP_COOLDOWN_MIN, LEAP_COOLDOWN_MAX)
	_set_look(windup_material)
	if GameManager.juice and global_position.distance_to(player.global_position) < 20.0:
		GameManager.juice.play("snarl", -6.0, 1.0, 0.08)


func _commit_lunge() -> void:
	# Aim once, then fly straight. No steering: you can read it and sidestep it.
	var target: Vector3 = Blink.last_seen if Blink.lost else player.global_position + player.velocity * 0.12
	lunge_dir = target - global_position
	lunge_dir.y = 0.0
	lunge_dir = lunge_dir.normalized()
	velocity.x = lunge_dir.x * LEAP_SPEED
	velocity.z = lunge_dir.z * LEAP_SPEED
	velocity.y = LEAP_UPWARD
	is_leaping = true
	leap_time = 0.0
	leap_hit = false
	state = State.LEAP
	_set_look(null)


func _land() -> void:
	is_leaping = false
	velocity.x = 0.0
	velocity.z = 0.0
	state = State.RECOVER
	action_timer = RECOVER_TIME


func _update_state(delta: float) -> void:
	if player == null:
		state = State.IDLE
		return
	match state:
		State.WINDUP:
			action_timer -= delta
			if action_timer <= 0.0:
				_commit_lunge()
			return
		State.LEAP:
			return    # runs until it lands (see _handle_state)
		State.RECOVER:
			action_timer -= delta
			if action_timer <= 0.0:
				state = State.CHASE
			return
	var dist = global_position.distance_to(Blink.spot(player))
	if Blink.lost:
		state = State.CHASE if dist > 2.0 else State.IDLE      # it circles where you were
		return
	if dist <= attack_range:
		state = State.ATTACK
	elif dist <= chase_range:
		if dist <= leap_range and leap_cooldown_timer <= 0.0 and is_on_floor():
			_start_windup()
			return
		state = State.CHASE
	else:
		state = State.IDLE


func _handle_state(delta: float) -> void:
	match state:
		State.IDLE:
			velocity.x = move_toward(velocity.x, 0, move_speed)
			velocity.z = move_toward(velocity.z, 0, move_speed)
		State.CHASE:
			_chase(delta)
		State.WINDUP, State.RECOVER:
			velocity.x = move_toward(velocity.x, 0, 80.0 * delta)
			velocity.z = move_toward(velocity.z, 0, 80.0 * delta)
			_face_player()
		State.LEAP:
			leap_time += delta
			if not leap_hit and global_position.distance_to(player.global_position) <= attack_range * 1.4:
				leap_hit = true
				player.take_damage(LEAP_DAMAGE, global_position)
				if player.has_method("shake"):
					player.shake(0.12)
			if (leap_time > 0.12 and is_on_floor()) or leap_time > 1.2:
				_land()
		State.ATTACK:
			velocity.x = move_toward(velocity.x, 0, move_speed * 2)
			velocity.z = move_toward(velocity.z, 0, move_speed * 2)
			_face_player()


# Circle the player in one direction, closing in slowly. Direction only flips every ~2s,
# and velocity eases toward the new heading, so the swap is visible instead of a twitch.
func _chase(delta: float) -> void:
	orbit_timer -= delta
	if orbit_timer <= 0.0:
		orbit_timer = randf_range(ORBIT_SWITCH_MIN, ORBIT_SWITCH_MAX)
		orbit_dir = -orbit_dir
	var to_p: Vector3 = Blink.spot(player) - global_position
	to_p.y = 0.0
	var dist: float = to_p.length()
	var radial: Vector3 = to_p.normalized()
	var tangent: Vector3 = Vector3(-radial.z, 0.0, radial.x) * orbit_dir
	var radial_w: float = 1.0 if dist > 12.0 else (0.45 if dist > 8.0 else 0.25)
	var tangent_w: float = 0.25 if dist > 12.0 else 0.9
	var speed: float = move_speed if dist > 12.0 else move_speed * 0.8
	var desired: Vector3 = (radial * radial_w + tangent * tangent_w).normalized() * speed
	var v := Vector2(velocity.x, velocity.z).move_toward(Vector2(desired.x, desired.z), ORBIT_ACCEL * delta)
	velocity.x = v.x
	velocity.z = v.y
	_face_player()


func _face_player() -> void:
	if player == null:
		return
	var at := Blink.spot(player)
	if Vector2(at.x - global_position.x, at.z - global_position.z).length() > 0.05:
		look_at(Vector3(at.x, global_position.y, at.z), Vector3.UP)


func _on_attack_timer_timeout() -> void:
	if state == State.ATTACK and player != null:
		player.take_damage(attack_damage, global_position)
		_swing_time = attack_timer.wait_time
		model.play("leap", CLIP_SWIPE[1], CLIP_SWIPE[0])


# Gathering itself to leap, or in the air: a punch now knocks it out of it (melee_system.gd).
func is_striking() -> bool:
	return not is_dead and state in [State.WINDUP, State.LEAP]


func parried(seconds: float) -> void:
	is_leaping = false
	leap_hit = true
	velocity = Vector3.ZERO
	_set_look(null)
	state = State.RECOVER
	action_timer = seconds
	leap_cooldown_timer = LEAP_COOLDOWN_MAX


func take_damage(amount: float) -> void:
	if is_dead or Ward.stops(self):
		return
	current_health -= amount
	damage_accumulator += amount
	if damage_accumulator >= STAGGER_THRESHOLD:
		damage_accumulator = 0.0
		is_staggered = true
		stagger_timer = STAGGER_DURATION
		is_leaping = false
		if state == State.WINDUP or state == State.LEAP:
			state = State.CHASE
			_set_look(null)
	_flash_hit()
	hit_sound.play()
	if current_health <= 0:
		die()


func _flash_hit() -> void:
	flash_timer = FLASH_DURATION
	_set_look(flash_material)


func _handle_flash(delta: float) -> void:
	if flash_timer > 0:
		flash_timer -= delta
		if flash_timer <= 0:
			_set_look(windup_material if state == State.WINDUP else null)


func die() -> void:
	is_dead = true
	state = State.DEAD
	collision_layer = 0          # shots and the player pass through the body
	_set_look(null)
	model.play("death", DEATH_SPEED)
	death_sound.play()
	GameManager.register_kill()
	if player:
		player.add_rage(18.0)
	_spawn_death_particles()
	_try_drop_health()
	await get_tree().create_timer(CORPSE_TIME).timeout
	queue_free()


func _try_drop_health() -> void:
	if health_pickup_scene == null:
		return
	GameManager.health_drop_toggle = !GameManager.health_drop_toggle
	if not GameManager.health_drop_toggle:
		return
	var pickup = health_pickup_scene.instantiate()
	pickup.setup(0, global_position)
	GameManager.world().add_child(pickup)


func _spawn_death_particles() -> void:
	var particles = GPUParticles3D.new()
	get_parent().add_child(particles)
	particles.global_position = global_position + Vector3(0, 0.5, 0)
	var material = ParticleProcessMaterial.new()
	material.direction = Vector3(0, 1, 0)
	material.spread = 75.0
	material.initial_velocity_min = 4.0
	material.initial_velocity_max = 10.0
	material.gravity = Vector3(0, -9.8, 0)
	material.scale_min = 0.06
	material.scale_max = 0.18
	# Angels die in cold blue — not red
	material.color = Color(0.3, 0.4, 1.0)
	var mesh_ref = SphereMesh.new()
	mesh_ref.radius = 0.04
	mesh_ref.height = 0.08
	particles.process_material = material
	particles.draw_pass_1 = mesh_ref
	particles.amount = 18
	particles.lifetime = 0.6
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.emitting = true
	await get_tree().create_timer(0.8).timeout
	particles.queue_free()
