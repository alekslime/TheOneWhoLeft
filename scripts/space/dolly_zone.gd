class_name DollyZone
extends Area3D
# The dolly zoom. While the player walks toward `focus`, the view angle changes so that `focus`
# keeps the size it had when they stepped in: the thing ahead never gets closer, and the walls
# around it stretch away. With a negative `strength` it goes the other way: the end rushes at you
# and the corridor folds up behind it.
#
#   strength  1 = the focus keeps its size exactly; 0.5 half of that; -1 the reverse.
#
# Only the camera's angle changes (player.gd `space_fov`), so it costs nothing to draw. It does not
# touch movement: the corridor is as long as it is.

@export var focus: Node3D
@export_range(-2.0, 2.0) var strength := 1.0
@export var min_fov := 28.0
@export var max_fov := 150.0
## A knock on the screen as you walk in (0 = none).
@export_range(0.0, 1.0) var jolt_on_enter := 0.0

var _player: Node3D = null
var _start := 1.0                    # distance to the focus when the player came in


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	set_physics_process(false)


func _on_enter(body: Node3D) -> void:
	if not body.is_in_group("player") or body.get("space_fov") == null:
		return
	_player = body
	_start = maxf(_distance(), 0.5)
	set_physics_process(true)
	if jolt_on_enter > 0.0:
		SpaceFX.jolt(self, jolt_on_enter)


func _on_exit(body: Node3D) -> void:
	if body != _player:
		return
	_player.set("space_fov", 0.0)
	_player = null
	set_physics_process(false)


func _distance() -> float:
	var at: Vector3 = focus.global_position if focus else global_position
	var cam: Node3D = _player.get("camera")
	return (cam.global_position if cam else _player.global_position).distance_to(at)


func _physics_process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var base: float = _player.get("base_fov")
	var ratio := maxf(_distance(), 0.3) / _start
	var t := tan(deg_to_rad(base) * 0.5) * pow(ratio, -strength)
	_player.set("space_fov", clampf(rad_to_deg(2.0 * atan(t)), min_fov, max_fov))


func _exit_tree() -> void:
	if _player and is_instance_valid(_player):
		_player.set("space_fov", 0.0)
