extends Node3D
# ================================================================
# MELEE SYSTEM
# Attach to a Node3D called "MeleeSystem" as child of Camera3D
# Add an input action "melee" mapped to F in Project Settings
# ================================================================

const MELEE_RANGE := 2.2
const MELEE_DAMAGE_FIRST := 35.0     # first hit
const MELEE_DAMAGE_SECOND := 60.0    # second hit / finisher
const EXECUTE_THRESHOLD := 0.30      # below 30% HP = one hit kill
const COMBO_WINDOW := 0.55           # seconds to land second hit after first
const MELEE_COOLDOWN := 0.6          # cooldown after full combo

var combo_step := 0                  # 0 = ready, 1 = first hit landed, waiting for second
var combo_timer := 0.0
var cooldown_timer := 0.0
var is_attacking := false
var attack_timer := 0.0
const ATTACK_DURATION := 0.18        # how long the lunge/animation takes

# --- PARRY: punching an enemy projectile sends it back ---
const PARRY_RANGE := 4.0
const PARRY_CONE := 0.5              # dot product with look direction (0.5 = within 60 degrees)
const PARRY_DAMAGE := 60.0

var player: CharacterBody3D = null
var camera: Camera3D = null

# Hand punch offset — drives the hand forward on attack
var punch_offset := 0.0
const PUNCH_AMOUNT := 0.12
const PUNCH_SPEED := 22.0


func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")
	camera = get_parent()  # this node is child of Camera3D


func _process(delta: float) -> void:
	# Tick timers
	if cooldown_timer > 0.0:
		cooldown_timer -= delta

	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			# Missed the combo window — reset
			combo_step = 0

	if is_attacking:
		attack_timer -= delta
		punch_offset = move_toward(punch_offset, 0.0, delta * PUNCH_SPEED)
		if attack_timer <= 0.0:
			is_attacking = false
	else:
		punch_offset = move_toward(punch_offset, 0.0, delta * PUNCH_SPEED * 0.5)

	# Drive hand forward — find Hand sibling and push it
	var hand = camera.get_node_or_null("Hand")
	if hand:
		hand.position.z -= punch_offset * delta * 60.0

	# Input
	if Input.is_action_just_pressed("melee") and cooldown_timer <= 0.0:
		_do_melee()


func _do_melee() -> void:
	if is_attacking:
		return

	is_attacking = true
	attack_timer = ATTACK_DURATION
	punch_offset = PUNCH_AMOUNT

	# Camera shake
	if player and player.has_method("shake"):
		player.shake(0.04)

	# Punching an incoming projectile parries it
	if _try_parry() or _parry_blow():
		return

	# Find target in front of player
	var target = _get_melee_target()

	if target == null:
		# Whiff — still plays the animation, nothing happens
		_play_whiff()
		if combo_step == 1:
			combo_step = 0
		else:
			combo_timer = COMBO_WINDOW
			combo_step = 1
		return

	GameManager.last_melee_time = Time.get_ticks_msec() / 1000.0

	var target_health = target.get("current_health")
	var target_max = target.get("max_health")

	if target_health == null or target_max == null:
		return

	var health_percent = target_health / target_max

	if health_percent <= EXECUTE_THRESHOLD:
		# EXECUTE — one hit kill regardless of combo step
		_execute(target)
		combo_step = 0
		cooldown_timer = MELEE_COOLDOWN
	elif combo_step == 0:
		# First hit
		_first_hit(target)
		combo_step = 1
		combo_timer = COMBO_WINDOW
	elif combo_step == 1:
		# Second hit — finisher
		_second_hit(target)
		combo_step = 0
		cooldown_timer = MELEE_COOLDOWN


func _first_hit(target: Node) -> void:
	target.take_damage(MELEE_DAMAGE_FIRST)
	_hit_effects(target, false)


func _second_hit(target: Node) -> void:
	target.take_damage(MELEE_DAMAGE_SECOND)
	_hit_effects(target, true)


func _execute(target: Node) -> void:
	# Instant kill — deal massive damage
	target.take_damage(9999.0)
	_hit_effects(target, true)

	# Extra dramatic effects on execute
	if player and player.has_method("shake"):
		player.shake(0.12)

	# Hitstop — longer for execute
	await GameManager.hitstop(0.09)

	# Gold flash — same as fire regen, divine power
	var hud = get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("flash_fire_regen"):
		hud.flash_fire_regen()

	# Rage on execute
	if player and player.has_method("add_rage"):
		player.add_rage(20.0)


func _hit_effects(target: Node, is_kill: bool) -> void:
	# Hitstop
	await GameManager.hitstop(0.07 if is_kill else 0.05)

	# Hitmarker
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		var crosshair = _get_crosshair()
		if crosshair:
			if is_kill:
				crosshair.on_kill()
			else:
				crosshair.on_hit()

	# Rage on hit
	if player and player.has_method("add_rage"):
		player.add_rage(5.0)


func _try_parry() -> bool:
	if camera == null:
		return false
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var best = null
	var best_dist: float = PARRY_RANGE
	for p in get_tree().get_nodes_in_group("enemy_projectile"):
		if not is_instance_valid(p) or p.get("parried") == true:
			continue
		var to_p: Vector3 = p.global_position - origin
		var d: float = to_p.length()
		if d > best_dist:
			continue
		if d > 0.01 and forward.dot(to_p / d) < PARRY_CONE:
			continue
		best = p
		best_dist = d
	if best == null:
		return false

	best.parry(_parry_direction(origin, forward), PARRY_DAMAGE)
	if GameManager.juice:
		GameManager.juice.play("parry", -2.0, 1.15, 0.05)
	GameManager.register_parry()

	# Feedback
	if player and player.has_method("shake"):
		player.shake(0.1)
	if player and player.has_method("add_rage"):
		player.add_rage(15.0)
	var hud = get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("flash_crit"):
		hud.flash_crit()
	cooldown_timer = 0.15
	_hitstop(0.07)
	return true


# Punching someone whose blow is already raised knocks it aside, and leaves them open.
const BLOW_REACH := 3.2
const BLOW_DAMAGE := 25.0

func _parry_blow() -> bool:
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var best: Node3D = null
	var best_dist := BLOW_REACH
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.has_method("is_striking") or not e.is_striking():
			continue
		var to_e: Vector3 = e.global_position + Vector3.UP * 0.3 - origin
		var d := to_e.length()
		if d < best_dist and forward.dot(to_e / maxf(d, 0.01)) > PARRY_CONE:
			best = e
			best_dist = d
	if best == null:
		return false
	best.parried(1.6)
	GameManager.last_melee_time = Time.get_ticks_msec() / 1000.0
	best.take_damage(BLOW_DAMAGE)
	GameManager.register_parry()
	if GameManager.juice:
		GameManager.juice.play("parry", 0.0, 1.0, 0.05)
		GameManager.juice.enemy_hit(best, best.global_position + Vector3.UP * 0.4, forward, BLOW_DAMAGE, true, 1.4)
		GameManager.juice.muzzle(origin + forward * 1.1, forward, 0.9, Color(0.75, 0.9, 1.0))
	player.shake(0.14)
	player.add_rage(12.0)
	var hud = get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("flash_crit"):
		hud.flash_crit()
	cooldown_timer = 0.15
	combo_step = 0
	_hitstop(0.09)
	return true


# Sends the projectile at the enemy you are looking at (with some aim assist), else straight ahead.
func _parry_direction(origin: Vector3, forward: Vector3) -> Vector3:
	var best_dir: Vector3 = forward
	var best_dot: float = 0.8
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("is_dead") == true:
			continue
		var to_e: Vector3 = (e.global_position + Vector3(0, 0.9, 0)) - origin
		var d: float = to_e.length()
		if d < 0.5 or d > 70.0:
			continue
		var dot: float = forward.dot(to_e / d)
		if dot > best_dot:
			best_dot = dot
			best_dir = to_e / d
	return best_dir


func _hitstop(duration: float) -> void:
	GameManager.hitstop(duration)


# A swing that hits nothing. A child AudioStreamPlayer named WhiffSound wins if there is one;
# otherwise a short whoosh is made once, in code: noise through a low-pass that opens and closes.
static var _whoosh: AudioStreamWAV

func _play_whiff() -> void:
	var whiff := get_node_or_null("WhiffSound") as AudioStreamPlayer
	if whiff == null:
		whiff = AudioStreamPlayer.new()
		whiff.name = "WhiffSound"
		whiff.stream = _make_whoosh()
		whiff.volume_db = -10.0
		add_child(whiff)
	whiff.pitch_scale = randf_range(0.9, 1.12)
	whiff.play()


static func _make_whoosh() -> AudioStreamWAV:
	if _whoosh:
		return _whoosh
	const RATE := 22050
	const LENGTH := 0.2
	var n := int(RATE * LENGTH)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var low := 0.0
	for i in n:
		var t := float(i) / n
		var swell := sin(PI * pow(t, 0.6))              # quick rise, longer tail
		var cutoff := 0.04 + 0.22 * swell               # brighter in the middle of the swing
		low += (rng.randf_range(-1.0, 1.0) - low) * cutoff
		data.encode_s16(i * 2, int(clampf(low * swell * 2.2, -1.0, 1.0) * 32767.0))
	_whoosh = AudioStreamWAV.new()
	_whoosh.format = AudioStreamWAV.FORMAT_16_BITS
	_whoosh.mix_rate = RATE
	_whoosh.data = data
	return _whoosh


func _get_melee_target() -> Node:
	if camera == null:
		return null

	# Raycast from camera center
	var space = player.get_world_3d().direct_space_state
	var origin = camera.global_position
	var direction = -camera.global_transform.basis.z
	var end = origin + direction * MELEE_RANGE

	var query = PhysicsRayQueryParameters3D.create(origin, end)
	query.exclude = [player.get_rid()]
	query.collision_mask = 0xFFFFFFFF

	var result = space.intersect_ray(query)
	if result.is_empty():
		return null

	var collider = result.collider
	if collider and collider.has_method("take_damage"):
		return collider

	# Check parent too — hitbox might be child of enemy
	if collider and collider.get_parent() and collider.get_parent().has_method("take_damage"):
		return collider.get_parent()

	return null


func _get_crosshair() -> Node:
	var hud = get_tree().get_first_node_in_group("hud")
	if hud:
		for child in hud.get_children():
			if child.has_method("on_hit"):
				return child
	return null
