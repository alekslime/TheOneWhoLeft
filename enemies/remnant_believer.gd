class_name RemnantBeliever
extends BaseEnemy

# Fast human melee enemy. Occasionally drops health on death.
@export var health_drop_chance: float = 0.25   # 25% chance
@export var health_drop_amount: float = 20.0   # how much HP it restores

# Loaded by path, so it works even before Godot has registered the class name.
const ModelScript = preload("res://enemies/enemy_model.gd")

# --- Animation tuning ---
const RUN_CLIP_SPEED := 3.2      # m/s the run clip covers at this model size (stops foot sliding)
const STOP_DISTANCE := 1.35      # stands and swipes from here instead of pushing into the camera
const ATTACK_START := 0.0        # the arm goes up; the swipe lands with the damage
const ATTACK_ANIM_SPEED := 1.3
const WINDUP := 0.3              # long enough to see, short enough to be afraid of
const DEATH_ANIM_SPEED := 1.5

@onready var model: ModelScript = $Model
var _swing_time: float = 0.0

func _ready() -> void:
	super()
	max_health = 75.0
	current_health = max_health
	move_speed = 7.5            # fast — closes distance quickly
	attack_damage = 12.0
	attack_range = 1.4
	attack_cooldown = 0.8       # attacks frequently
	windup = WINDUP
	rage_on_kill = 25.0
	corpse_time = 2.6           # long enough to see the death animation

func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or not player:
		return
	_swing_time -= delta
	if _reeling > 0.0:
		model.play("idle", 0.3)
		return
	model.face(Blink.spot(player))
	if _swing_time > 0.0:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	if _active and speed > 0.5:
		model.play("run", clampf(speed / RUN_CLIP_SPEED, 0.8, 2.2))
	else:
		model.play("idle")

func _update_navigation() -> void:
	if player and not Blink.lost and global_position.distance_to(player.global_position) <= STOP_DISTANCE:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	super()

func _do_attack() -> void:
	super()
	_swing_time = attack_cooldown
	model.play("attack", ATTACK_ANIM_SPEED, ATTACK_START)

func die() -> void:
	if is_dead:
		return
	model.play("death", DEATH_ANIM_SPEED)
	super()  # handles rage, sound, cleanup
	_try_drop_health()

func _try_drop_health() -> void:
	if randf() <= health_drop_chance:
		if player and player.has_method("heal"):
			player.heal(health_drop_amount)
		else:
			# Fallback: call take_damage with negative if heal doesn't exist yet
			if player and player.has_method("take_damage"):
				# We'll add heal() to player later — skip drop silently for now
				pass
