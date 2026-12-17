extends Control

# The rage meter. Opens as rage builds, blinks, watches the nearest enemy,
# flinches when you're hit and stares red when rage is ready.

const UI := preload("res://ui/hud/occult_ui.gd")
const SCALE := 0.5
const CENTRE := Vector2(112, 330)        # from the top-left corner of the screen
const PUPILS := [Vector2(170, 160), Vector2(171, 166), Vector2(169, 153), Vector2(171, 159), Vector2(170, 154)]

var player: Node
var frames: Array = []
var eye: TextureRect
var mat: ShaderMaterial
var prompt: Label

var shown := 1
var step_timer := 0.0
var blink_timer := 3.0
var blink := 0.0
var look := Vector2.ZERO
var glance := Vector2.ZERO
var glance_timer := 0.0
var pop := 0.0
var t := 0.0
var last_hp := -1.0
var last_kills := 0
var was_raging := false
var iris := 0.0                       # 0..1, how red the iris is


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in range(1, 6):
		frames.append(load("res://ui/hud/eye_%d.png" % i))
	eye = TextureRect.new()
	eye.mouse_filter = MOUSE_FILTER_IGNORE
	eye.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	eye.texture = frames[0]
	mat = ShaderMaterial.new()
	mat.shader = load("res://ui/hud/rage_eye.gdshader")
	mat.set_shader_parameter("light", 1.0 if UI.light else 0.0)
	eye.material = mat
	add_child(eye)
	eye.size = eye.texture.get_size()
	eye.pivot_offset = eye.size * 0.5

	prompt = Label.new()
	prompt.text = "PRESS G"
	prompt.add_theme_font_override("font", load("res://assets/font/OldStandard-Bold.ttf"))
	prompt.add_theme_font_size_override("font_size", 34)
	prompt.add_theme_color_override("font_outline_color", UI.outline() if UI.light else Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 8)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.position = CENTRE + Vector2(-120, 78)
	prompt.size = Vector2(240, 40)
	prompt.visible = false
	add_child(prompt)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		return
	t += delta
	var raging: bool = player.is_raging
	var rage: float = player.rage
	if raging:
		rage = player.rage_timer / player.RAGE_DURATION * 100.0
	var ready: bool = not raging and rage >= 100.0

	var target := 5
	if not raging and not ready:
		target = 1 + clampi(int(rage / 25.0), 0, 3)     # closed, then opening in steps
	elif raging and rage < 25.0:
		target = 5 if fmod(t, 0.3) < 0.18 else 4        # running out

	if last_hp >= 0.0 and player.current_health < last_hp:
		blink = 0.22                                     # flinch
	last_hp = player.current_health
	if GameManager.kills > last_kills:
		pop = maxf(pop, 0.5)
	last_kills = GameManager.kills
	if raging and not was_raging:
		pop = 1.5
		blink = 0.0
	was_raging = raging

	step_timer -= delta
	if ready and shown != 5:
		shown = 5
	if step_timer <= 0.0 and shown != target:
		shown += signi(target - shown)
		step_timer = 0.06

	blink_timer -= delta
	if blink_timer <= 0.0:
		blink_timer = randf_range(2.0, 5.5)
		if not ready and not raging:
			blink = 0.12
	blink = maxf(blink - delta, 0.0)
	var frame := 1 if (blink > 0.0 and not ready and not raging) else shown

	look = look.lerp(_where_to_look(delta), minf(delta * 12.0, 1.0))
	eye.texture = frames[frame - 1]
	mat.set_shader_parameter("pupil", PUPILS[frame - 1])
	var openness := clampf((frame - 1) / 3.0, 0.0, 1.0)
	mat.set_shader_parameter("shift", Vector2(look.x * 34.0, look.y * 10.0) * openness)

	pop = move_toward(pop, 0.0, delta * 3.0)
	var throb := 0.0
	var jitter := Vector2.ZERO
	var tint := Color.WHITE
	if ready or raging:
		throb = 0.05 * sin(t * (14.0 if raging else 7.0))
		jitter = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (3.5 if raging else 1.5)
		# Keep the white of the eye white: a pink wash killed the contrast with the red iris.
		tint = Color.WHITE.lerp(Color(1.0, 0.82, 0.8), 0.5 + 0.5 * sin(t * 7.0))
	# Red iris: fades in when rage is ready, stays through the rage, fades out after.
	iris = move_toward(iris, 1.0 if (ready or raging) else 0.0, delta * 6.0)
	mat.set_shader_parameter("rage_iris", iris)
	mat.set_shader_parameter("iris_glow", 1.0 + 0.25 * sin(t * (14.0 if raging else 7.0)) * iris)
	eye.scale = Vector2.ONE * SCALE * (1.0 + throb + pop * 0.12 + sin(t * 1.7) * 0.012)
	eye.position = CENTRE - eye.size * 0.5 + jitter
	eye.modulate = tint
	prompt.visible = ready
	prompt.modulate.a = 0.7 + 0.3 * sin(t * 9.0)
	queue_redraw()


# -1..1 on each axis: toward the nearest living enemy, or random glances when alone.
func _where_to_look(delta: float) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam:
		var best: Node3D = null
		var best_d := 30.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.get("is_dead") == true:
				continue
			var d: float = cam.global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
		if best:
			var local: Vector3 = cam.global_transform.basis.inverse() * (best.global_position - cam.global_position)
			return Vector2(clampf(atan2(local.x, -local.z) / 0.8, -1.0, 1.0),
					clampf(-local.y / maxf(best_d, 1.0) * 2.0, -1.0, 1.0))
	glance_timer -= delta
	if glance_timer <= 0.0:
		glance_timer = randf_range(0.6, 2.2)
		glance = Vector2(randf_range(-0.8, 0.8), randf_range(-0.5, 0.5))
	return glance


func _draw() -> void:
	if eye == null or not (was_raging or prompt.visible):
		return
	for i in 5:     # soft red glow behind the open eye
		draw_circle(CENTRE, 100.0 + i * 9.0 + sin(t * 7.0) * 5.0, Color(1.0, 1.0, 1.0, 0.05) if UI.light else Color(1.0, 0.05, 0.0, 0.07))
