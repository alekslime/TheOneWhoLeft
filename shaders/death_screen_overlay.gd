extends CanvasLayer

const FONT: Font = preload("res://assets/font/DeadSecretary.ttf")
const DEATH_SHADER: Shader = preload("res://shaders/death_screen.gdshader")
const LINES: Array[String] = [
	"YOU DIED",
	"FUCK",
]
const STAT_CAPTIONS: Array[String] = ["WAVE", "KILLS", "TIME", "SCORE"]

static var best_score: int = 0

var fx_material: ShaderMaterial
var title_label: Label
var title_font: FontVariation
var divider: ColorRect
var stat_boxes: Array[Control] = []
var stat_values: Array[Label] = []
var best_label: Label
var restart_label: Label
var cover: ColorRect
var tweens: Array[Tween] = []
var is_active: bool = false
var can_restart: bool = false


func _ready() -> void:
	layer = 10
	visible = false
	_build_ui()


func _build_ui() -> void:
	var fx: ColorRect = ColorRect.new()
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_material = ShaderMaterial.new()
	fx_material.shader = DEATH_SHADER
	fx.material = fx_material
	add_child(fx)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 26)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(column)

	title_font = FontVariation.new()
	title_font.base_font = FONT
	title_label = Label.new()
	title_label.add_theme_font_override("font", title_font)
	title_label.add_theme_font_size_override("font_size", 84)
	title_label.add_theme_color_override("font_color", Color(0.78, 0.1, 0.08))
	title_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title_label.add_theme_constant_override("outline_size", 8)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title_label)

	divider = ColorRect.new()
	divider.color = Color(0.55, 0.05, 0.05, 0.9)
	divider.custom_minimum_size = Vector2(0, 2)
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(divider)

	var stats: HBoxContainer = HBoxContainer.new()
	stats.add_theme_constant_override("separation", 90)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(stats)

	for caption: String in STAT_CAPTIONS:
		var box: VBoxContainer = VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var value: Label = Label.new()
		value.add_theme_font_override("font", FONT)
		value.add_theme_font_size_override("font_size", 48)
		value.add_theme_color_override("font_color", Color(0.88, 0.85, 0.82))
		value.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		value.add_theme_constant_override("outline_size", 4)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var label: Label = Label.new()
		label.text = caption
		label.add_theme_font_override("font", FONT)
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", Color(0.6, 0.45, 0.45))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(value)
		box.add_child(label)
		stats.add_child(box)
		stat_boxes.append(box)
		stat_values.append(value)

	best_label = Label.new()
	best_label.add_theme_font_override("font", FONT)
	best_label.add_theme_font_size_override("font_size", 22)
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(best_label)

	restart_label = Label.new()
	restart_label.text = "PRESS  R  TO TRY AGAIN"
	restart_label.add_theme_font_override("font", FONT)
	restart_label.add_theme_font_size_override("font_size", 20)
	restart_label.add_theme_color_override("font_color", Color(0.7, 0.62, 0.62))
	restart_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(restart_label)

	cover = ColorRect.new()
	cover.color = Color(0, 0, 0, 0)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cover)


func show_death() -> void:
	if is_active:
		return
	visible = true
	is_active = true
	can_restart = false
	_populate()
	_play_sequence()


func _populate() -> void:
	title_label.text = String(LINES.pick_random())
	stat_values[0].text = str(maxi(GameManager.wave, 1))
	stat_values[1].text = str(GameManager.kills)
	stat_values[2].text = GameManager.get_time_string()
	stat_values[3].text = str(GameManager.score)

	if best_score <= 0:
		best_label.text = ""
	elif GameManager.score > best_score:
		best_label.text = "NEW BEST"
		best_label.add_theme_color_override("font_color", Color(0.85, 0.15, 0.1))
	else:
		best_label.text = "BEST  %d" % best_score
		best_label.add_theme_color_override("font_color", Color(0.5, 0.4, 0.4))
	best_score = maxi(best_score, GameManager.score)


func _play_sequence() -> void:
	_kill_tweens()
	fx_material.set_shader_parameter("fade", 0.0)
	fx_material.set_shader_parameter("lids", 0.0)
	title_font.spacing_glyph = 48
	title_label.modulate.a = 0.0
	divider.modulate.a = 0.0
	divider.custom_minimum_size.x = 0.0
	best_label.modulate.a = 0.0
	restart_label.modulate.a = 0.0
	cover.color.a = 0.0
	for box: Control in stat_boxes:
		box.modulate.a = 0.0

	var fade_tween: Tween = _new_tween()
	fade_tween.tween_property(fx_material, "shader_parameter/fade", 1.0, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var lids_tween: Tween = _new_tween()
	lids_tween.tween_property(fx_material, "shader_parameter/lids", 1.0, 1.9).set_delay(0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var title_tween: Tween = _new_tween()
	title_tween.set_parallel(true)
	title_tween.tween_property(title_label, "modulate:a", 1.0, 1.4).set_delay(2.5)
	title_tween.tween_property(title_font, "spacing_glyph", 6, 3.2).set_delay(2.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var divider_tween: Tween = _new_tween()
	divider_tween.set_parallel(true)
	divider_tween.tween_property(divider, "modulate:a", 1.0, 0.4).set_delay(3.3)
	divider_tween.tween_property(divider, "custom_minimum_size:x", 460.0, 0.9).set_delay(3.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var stats_tween: Tween = _new_tween()
	stats_tween.set_parallel(true)
	for i: int in stat_boxes.size():
		stats_tween.tween_property(stat_boxes[i], "modulate:a", 1.0, 0.6).set_delay(3.6 + i * 0.18)
	stats_tween.tween_property(best_label, "modulate:a", 1.0, 0.6).set_delay(4.5)

	var prompt_tween: Tween = _new_tween()
	prompt_tween.tween_interval(4.7)
	prompt_tween.tween_property(restart_label, "modulate:a", 1.0, 0.6)
	prompt_tween.tween_callback(_start_prompt_pulse)

	var gate_tween: Tween = _new_tween()
	gate_tween.tween_interval(2.6)
	gate_tween.tween_callback(func() -> void: can_restart = true)


func _start_prompt_pulse() -> void:
	var pulse: Tween = _new_tween().set_loops()
	pulse.tween_property(restart_label, "modulate:a", 0.35, 1.1).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(restart_label, "modulate:a", 1.0, 1.1).set_trans(Tween.TRANS_SINE)


func _new_tween() -> Tween:
	var tween: Tween = create_tween()
	tweens.append(tween)
	return tween


func _kill_tweens() -> void:
	for tween: Tween in tweens:
		if tween and tween.is_valid():
			tween.kill()
	tweens.clear()


func _process(_delta: float) -> void:
	if is_active and can_restart and Input.is_action_just_pressed("restart"):
		_do_restart()


func _do_restart() -> void:
	is_active = false
	can_restart = false
	_kill_tweens()
	var tween: Tween = create_tween()
	tween.tween_property(cover, "color:a", 1.0, 0.35)
	await tween.finished
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func hide_death() -> void:
	visible = false
	is_active = false
	can_restart = false
	_kill_tweens()
