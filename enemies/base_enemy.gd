class_name BaseEnemy
extends CharacterBody3D

# --- Stats (override in child scripts) ---
@export var max_health: float = 100.0
@export var move_speed: float = 5.0
@export var attack_damage: float = 10.0
@export var attack_range: float = 1.5
@export var attack_cooldown: float = 1.0
@export var gives_rage: bool = true
@export var rage_on_kill: float = 25.0
@export var windup: float = 0.0          # seconds a blow is raised before it falls
@export var corpse_time: float = 0.6    # how long the body stays after dying

# --- Activation LOD: skip navigation + move_and_slide entirely when the
# player is far away, instead of every enemy doing full physics every tick
# regardless of relevance. Distance is only checked periodically (not every
# frame) since even a cheap distance_to() adds up across many enemies.
@export var activation_range: float = 45.0
@export var range_check_interval: float = 0.5

# --- Nodes (assigned in _ready) ---
@onready var nav_agent: NavigationAgent3D = get_node_or_null("NavigationAgent3D")
@onready var hit_sound: AudioStreamPlayer3D = $HitSound
@onready var death_sound: AudioStreamPlayer3D = $DeathSound
@onready var attack_area: Area3D = $AttackArea

# --- State ---
var current_health: float
var is_dead: bool = false
var player: Node3D = null
var attack_timer: float = 0.0
var _raised: float = 0.0            # seconds until the raised blow falls (0 = none)
var _reeling: float = 0.0           # seconds it cannot act, after a parried blow
var _active: bool = true
var _range_check_timer: float = 0.0
const GRAVITY: float = 25.0

# Straight-line chasers get pinned against cover. If we barely moved for a moment, slide
# along the obstacle for a bit instead of pushing into it.
var _last_pos: Vector3 = Vector3.ZERO
var _stuck_time: float = 0.0
var _sidestep_time: float = 0.0
var _sidestep_dir: Vector3 = Vector3.ZERO


func _ready() -> void:
	current_health = max_health
	add_to_group("enemies")
	player = get_tree().get_first_node_in_group("player")
	if player:
		_active = global_position.distance_to(player.global_position) <= activation_range


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if not player:
		return

	# Cheap periodic check instead of a distance_to() every single tick.
	_range_check_timer -= delta
	if _range_check_timer <= 0.0:
		_range_check_timer = range_check_interval
		_active = global_position.distance_to(player.global_position) <= activation_range

	if not _active:
		return # too far to matter yet -- skip navigation and move_and_slide entirely

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	attack_timer -= delta
	if _reeling > 0.0:
		_reeling -= delta
		velocity.x = move_toward(velocity.x, 0.0, 40.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 40.0 * delta)
	elif _raised > 0.0:
		velocity.x *= 0.8                # it commits: a step back is enough
		velocity.z *= 0.8
		_raised -= delta
		if _raised <= 0.0:
			_raised = 0.0
			_strike()
	else:
		_update_navigation()
		_try_attack()
	move_and_slide()
	_check_stuck(delta)


func _update_navigation() -> void:
	if not player:
		return
	var to: Vector3 = Blink.spot(player) - global_position
	if Blink.lost and Vector2(to.x, to.z).length() < 1.0:      # nobody there
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var dir := to.normalized()
	if _sidestep_time > 0.0:
		dir = (dir * 0.25 + _sidestep_dir).normalized()
	velocity.x = dir.x * move_speed
	velocity.z = dir.z * move_speed


func _check_stuck(delta: float) -> void:
	_sidestep_time = maxf(_sidestep_time - delta, 0.0)
	var moved: float = Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length()
	_last_pos = global_position
	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0.0
	if moved < move_speed * delta * 0.25 and to_player.length() > attack_range * 1.6:
		_stuck_time += delta
	else:
		_stuck_time = 0.0
	if _stuck_time > 0.35 and _sidestep_time <= 0.0:
		_stuck_time = 0.0
		_sidestep_time = randf_range(0.7, 1.2)
		var side: float = 1.0 if randf() < 0.5 else -1.0
		var wall_normal := Vector3.ZERO
		for i in get_slide_collision_count():
			var col := get_slide_collision(i)
			if not (col.get_collider() is CharacterBody3D):    # steer around walls and cover, not other enemies
				wall_normal = col.get_normal()
				break
		if wall_normal != Vector3.ZERO:
			var tangent := Vector3(-wall_normal.z, 0.0, wall_normal.x).normalized()
			side = 1.0 if tangent.dot(to_player) >= 0.0 else -1.0
			_sidestep_dir = tangent * side
		else:
			_sidestep_dir = Vector3(-to_player.z, 0.0, to_player.x).normalized() * side


func _try_attack() -> void:
	if not player or attack_timer > 0.0 or Blink.lost:
		return
	if global_position.distance_to(player.global_position) <= attack_range:
		attack_timer = attack_cooldown
		_do_attack()


# Raises the blow; it falls `windup` seconds later, if you are still there. A punch before that
# knocks it aside (melee_system.gd).
func _do_attack() -> void:
	_raised = maxf(windup, 0.001)
	if windup > 0.0 and GameManager.juice:
		var far := global_position.distance_to(player.global_position)
		GameManager.juice.play("swing", -5.0 - far, 1.0, 0.1)


func _strike() -> void:
	if player.has_method("take_damage") and not Blink.lost \
			and global_position.distance_to(player.global_position) <= attack_range * 1.35:
		player.take_damage(attack_damage, global_position)


func is_striking() -> bool:
	return _raised > 0.0 and not is_dead


# The blow was knocked aside.
func parried(seconds: float) -> void:
	_raised = 0.0
	_reeling = seconds
	attack_timer = maxf(attack_timer, seconds + 0.2)


func take_damage(amount: float) -> void:
	if is_dead or Ward.stops(self):
		return
	current_health -= amount
	if hit_sound and not hit_sound.playing:
		hit_sound.pitch_scale = randf_range(0.9, 1.1)
		hit_sound.play()
	if current_health <= 0:
		die()


func die() -> void:
	if is_dead:
		return
	is_dead = true
	GameManager.register_kill()

	if gives_rage and player and player.has_method("add_rage"):
		player.add_rage(rage_on_kill)
	if death_sound:
		death_sound.play()
	$CollisionShape3D.set_deferred("disabled", true)

	# A short freeze on a kill, at most once per FREEZE_COOLDOWN_TIME
	if GameManager.freeze_cooldown <= 0.0:
		GameManager.freeze_cooldown = GameManager.FREEZE_COOLDOWN_TIME
		await GameManager.hitstop(0.06)

	await get_tree().create_timer(corpse_time).timeout
	queue_free()
