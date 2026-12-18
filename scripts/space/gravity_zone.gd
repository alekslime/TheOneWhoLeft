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
# Enemies keep normal gravity: put fights for these spaces where enemies stand normally, or give
# them flyers/turrets.

enum Mode { DIRECTION, CYLINDER, SPHERE }

@export var mode: Mode = Mode.DIRECTION
@export var inward := true
## Optional: pulls only once this fight is won.
@export var after: Encounter


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	if after:
		monitoring = false
		after.cleared.connect(set.bind("monitoring", true))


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
	return global_basis.y.normalized()


func _on_enter(body: Node3D) -> void:
	if body.has_method("enter_gravity_zone"):
		body.enter_gravity_zone(self)


func _on_exit(body: Node3D) -> void:
	if body.has_method("exit_gravity_zone"):
		body.exit_gravity_zone(self)


# For checkpoints (story_level.gd).
func checkpoint_state() -> Variant:
	return monitoring


func restore_checkpoint(was_on: Variant) -> void:
	monitoring = was_on
