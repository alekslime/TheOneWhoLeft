class_name WarpZone
extends Area3D
# Somewhere space is sick. While the player is inside, the picture ripples, turns and bulges,
# strongest at this node's origin and fading toward `reach` metres from it. Put one where a trick
# is about to happen, or around a room that should feel wrong before anything in it moves.
#
# Costs nothing to render beyond the retro screen it already runs through (see SpaceFX).

@export_range(0.0, 2.0) var warp := 0.5
@export_range(-3.0, 3.0) var swirl := 0.0
## Above 0 pulls the middle of the picture away; below 0 swells it toward you.
@export_range(-1.0, 1.0) var pinch := 0.0
@export_range(0.0, 0.1) var split := 0.01
## At this distance from the origin it has faded out. 0 = the same everywhere inside.
@export var reach := 0.0
## Slowly breathes in and out, this many times a second. 0 = steady.
@export var breathe := 0.0
## A knock on the screen as you walk in (0 = none).
@export_range(0.0, 1.0) var jolt_on_enter := 0.0

var _player: Node3D = null
var _t := 0.0


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	set_physics_process(false)


func _on_enter(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	_player = body
	set_physics_process(true)
	if jolt_on_enter > 0.0:
		SpaceFX.jolt(self, jolt_on_enter)


func _on_exit(body: Node3D) -> void:
	if body != _player:
		return
	_player = null
	set_physics_process(false)
	SpaceFX.release(self)


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_t += delta
	var k := 1.0
	if reach > 0.0:
		k = 1.0 - smoothstep(0.0, reach, _player.global_position.distance_to(global_position))
	if breathe > 0.0:
		k *= 0.55 + 0.45 * sin(_t * TAU * breathe)
	SpaceFX.hold(self, {"warp": warp * k, "swirl": swirl * k, "pinch": pinch * k, "split": split * k})


func _exit_tree() -> void:
	SpaceFX.release(self)
