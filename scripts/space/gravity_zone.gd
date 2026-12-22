class_name GravityZone
extends Area3D
# Changes which way is up for the player while they are inside it. The player turns smoothly to
# the new up (player.gd, "GRAVITY FRAME"). Zones stack: the one entered last wins.
#
#   DIRECTION  up is this node's +Y. Rotate the zone to make a wall or the ceiling the floor.
#   CYLINDER   walk on the inside of a tube around this node's Y axis (up points to the axis).
#              With `inward` off you walk on the outside of a pillar instead.
#   SPHERE     the same around a point: the inside of a hollow ball, or a tiny planet.
#
# TURNING (DIRECTION only): with `spin` set, up keeps turning round `spin_axis` while the player is
# inside, so a square corridor rolls over as you walk it and you fall onto each wall in turn. With
# `turn_every` set it turns in sudden steps of `turn_step` degrees instead: the room tips over.
#
# Enemies keep normal gravity: put fights for these spaces where enemies stand normally, or give
# them flyers/turrets.

enum Mode { DIRECTION, CYLINDER, SPHERE }

@export var mode: Mode = Mode.DIRECTION
@export var inward := true
## Optional: pulls only once this fight is won.
@export var after: Encounter
## Degrees a second that up turns while the player is inside (DIRECTION only).
@export var spin := 0.0
## The axis it turns round, in this node's space.
@export var spin_axis := Vector3(0, 0, 1)
## Seconds between sudden turns; 0 = turn smoothly at `spin`.
@export var turn_every := 0.0
@export var turn_step := 90.0
## A knock on the screen at each sudden turn.
@export_range(0.0, 1.0) var turn_jolt := 0.4

var angle := 0.0                      # degrees turned so far
var _inside := 0
var _clock := 0.0


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	if after:
		monitoring = false
		after.cleared.connect(set.bind("monitoring", true))
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if turn_every > 0.0:
		_clock += delta
		if _clock >= turn_every:
			_clock = 0.0
			angle = fmod(angle + turn_step, 360.0)
			if turn_jolt > 0.0:
				SpaceFX.jolt(self, turn_jolt)
	else:
		angle = fmod(angle + spin * delta, 360.0)


func _turned() -> Basis:
	if is_zero_approx(angle) or spin_axis.is_zero_approx():
		return global_basis
	return global_basis * Basis(spin_axis.normalized(), deg_to_rad(angle))


func up_at(p: Vector3) -> Vector3:
	match mode:
		Mode.CYLINDER:
			var axis := global_basis.y.normalized()
			var d := p - global_position
			d -= axis * d.dot(axis)
			if d.length() < 0.01:
				return axis
			return (-d if inward else d).normalized()
		Mode.SPHERE:
			var d := p - global_position
			if d.length() < 0.01:
				return global_basis.y.normalized()
			return (-d if inward else d).normalized()
	return _turned().y.normalized()


func _on_enter(body: Node3D) -> void:
	if body.has_method("enter_gravity_zone"):
		body.enter_gravity_zone(self)
		_inside += 1
		set_physics_process(mode == Mode.DIRECTION and (spin != 0.0 or turn_every > 0.0))


func _on_exit(body: Node3D) -> void:
	if body.has_method("exit_gravity_zone"):
		body.exit_gravity_zone(self)
		_inside = maxi(_inside - 1, 0)
		set_physics_process(_inside > 0 and mode == Mode.DIRECTION and (spin != 0.0 or turn_every > 0.0))


# For checkpoints (story_level.gd).
func checkpoint_state() -> Variant:
	return [monitoring, angle]


func restore_checkpoint(was: Variant) -> void:
	if was is bool:                      # saved before zones could turn
		monitoring = was
		return
	monitoring = was[0]
	angle = was[1]
