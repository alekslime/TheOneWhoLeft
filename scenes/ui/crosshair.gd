extends Control

# --- SETTINGS ---
const LINE_LENGTH := 10.0
const LINE_THICKNESS := 2.0
const GAP := 5.0
const COLOR_DEFAULT := Color(1.0, 1.0, 1.0, 0.85)
const COLOR_ENEMY := Color(1.0, 0.27, 0.0, 0.95)  # ember orange on enemy
const COLOR_LIGHT := Color(0.08, 0.06, 0.05, 0.9)  # in Heaven, where white would vanish
const UI := preload("res://ui/hud/occult_ui.gd")
const COLOR_CRIT := Color(1.0, 1.0, 1.0, 1.0)

var spread := 0.0          # 0 = tight, 1 = fully spread
var on_enemy := false
var crit_flash := 0.0      # 0-1, decays quickly
var _drawn: Array = []

@onready var player = get_tree().get_first_node_in_group("player")

func _ready() -> void:
	# An 80 px box exactly around the middle of the screen, which is where the shots go.
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -40.0
	offset_top = -40.0
	offset_right = 40.0
	offset_bottom = 40.0
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	var target_spread := 0.0
	if player:
		var vel = Vector3(player.velocity.x, 0, player.velocity.z)
		if vel.length() > 1.0:
			target_spread = 0.4
		if player.is_raging:
			target_spread = 0.7
	spread = lerp(spread, target_spread, minf(delta * 12.0, 1.0))
	crit_flash = move_toward(crit_flash, 0.0, delta * 6.0)
	_check_enemy_aim()
	var look := [snappedf(spread, 0.02), crit_flash, on_enemy, UI.light]
	if look != _drawn:
		_drawn = look
		queue_redraw()

func _check_enemy_aim() -> void:
	if not player:
		return
	var camera = player.get_node_or_null("Head/Camera3D")
	if not camera:
		return
	var space = player.get_world_3d().direct_space_state
	var origin = camera.global_position
	var target = origin + (-camera.global_transform.basis.z * 50.0)
	var query = PhysicsRayQueryParameters3D.create(origin, target)
	query.exclude = [player.get_rid()]
	var result = space.intersect_ray(query)
	on_enemy = result.has("collider") and result["collider"].is_in_group("enemies")

func trigger_crit() -> void:
	crit_flash = 1.0

func trigger_shoot() -> void:
	spread = min(spread + 0.3, 1.5)

func _draw() -> void:
	var center := size / 2.0
	var current_gap = GAP + spread * 8.0
	var color := COLOR_ENEMY if on_enemy else (COLOR_LIGHT if UI.light else COLOR_DEFAULT)
	if crit_flash > 0.0:
		color = color.lerp(COLOR_CRIT, crit_flash)

	# Top
	draw_line(
		center + Vector2(0, -current_gap),
		center + Vector2(0, -current_gap - LINE_LENGTH),
		color, LINE_THICKNESS, true)
	# Bottom
	draw_line(
		center + Vector2(0, current_gap),
		center + Vector2(0, current_gap + LINE_LENGTH),
		color, LINE_THICKNESS, true)
	# Left
	draw_line(
		center + Vector2(-current_gap, 0),
		center + Vector2(-current_gap - LINE_LENGTH, 0),
		color, LINE_THICKNESS, true)
	# Right
	draw_line(
		center + Vector2(current_gap, 0),
		center + Vector2(current_gap + LINE_LENGTH, 0),
		color, LINE_THICKNESS, true)
