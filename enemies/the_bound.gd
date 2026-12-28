class_name TheBound
extends BaseEnemy

# Heavy tank. Only STUNNED by Hollow Round (not extra damage).
# Slow, relentless, takes reduced damage from everything else.

@export var damage_reduction: float = 0.35     # takes 35% of all non-Hollow damage
@export var stun_duration: float = 2.5         # how long Hollow Round stuns it
@export var stun_speed_mult: float = 0.0       # 0 = fully frozen during stun

var is_stunned: bool = false

# Loaded by path, so it works even before Godot has registered the class name.
const ModelScript = preload("res://enemies/enemy_model.gd")
const WALK_CLIP_SPEED := 4.2     # m/s the run clip covers at this model size (stops foot sliding)
const IRON := Color(0.16, 0.15, 0.16)

@onready var model: ModelScript = $Model
var _swing_time: float = 0.0

func _ready() -> void:
	super()
	max_health = 280.0
	current_health = max_health
	move_speed = 3.0            # slow and heavy
	attack_damage = 30.0        # hits very hard
	attack_range = 2.0
	attack_cooldown = 2.0
	windup = 0.6                # a step back is enough, if you see it
	rage_on_kill = 25.0
	corpse_time = 2.6           # long enough to see the death animation
	_add_chains()

func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or not player:
		return
	if is_stunned:
		model.play("idle", 0.15)
		return
	_swing_time -= delta
	if _reeling > 0.0:
		model.play("idle", 0.2)
		return
	model.face(Blink.spot(player))
	if _swing_time > 0.0:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	if _active and speed > 0.3:
		model.play("run", clampf(speed / WALK_CLIP_SPEED, 0.45, 1.5))
	else:
		model.play("idle")

func _do_attack() -> void:
	super()
	_swing_time = 1.1
	model.play("attack", 0.8, 0.0)

func die() -> void:
	if is_dead:
		return
	model.play("death", 1.1)
	super()

# Iron bands round the chest, hung from the spine so they move with it.
func _add_chains() -> void:
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	var skeleton: Skeleton3D = found[0]
	var spine: int = -1
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).ends_with("Spine2"):
			spine = i
	if spine == -1:
		return
	var hook := BoneAttachment3D.new()
	skeleton.add_child(hook)
	hook.bone_idx = spine
	var iron := StandardMaterial3D.new()
	iron.albedo_color = IRON
	iron.metallic = 0.3
	iron.roughness = 0.5
	# size in metres, whatever scale the skeleton was imported at
	var unit: float = 1.0 / hook.global_transform.basis.get_scale().x
	for band in [[0.02, 0.5], [-0.13, -0.45], [-0.26, 0.1]]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.3
		ring.outer_radius = 0.37
		ring.rings = 14
		ring.ring_segments = 6
		var mi := MeshInstance3D.new()
		mi.mesh = ring
		mi.material_override = iron
		hook.add_child(mi)
		mi.scale = Vector3(1.0, 1.0, 0.8) * unit
		mi.position = Vector3(0.0, float(band[0]) * unit, 0.0)
		mi.rotation.z = float(band[1])

func _update_navigation() -> void:
	if is_stunned:
		velocity.x = 0
		velocity.z = 0
		return
	super()

func take_damage(amount: float, source: String = "") -> void:
	if is_dead or Ward.stops(self):
		return
	if source == "hollow_round":
		# Full damage + stun — no reduction
		current_health -= amount
		_apply_stun()
	else:
		# All other weapons — reduced damage, no stun
		current_health -= amount * damage_reduction
	if hit_sound and not hit_sound.playing:
		hit_sound.pitch_scale = randf_range(0.85, 1.0)  # lower pitch — heavier
		hit_sound.play()
	if current_health <= 0:
		die()

func _apply_stun() -> void:
	if is_stunned:
		return  # don't stack stuns
	is_stunned = true
	_raised = 0.0
	# Visual feedback — flash white or tint blue (placeholder)
	await get_tree().create_timer(stun_duration).timeout
	if not is_dead:
		is_stunned = false
