extends CanvasLayer

const FONT: Font = preload("res://assets/font/DeadSecretary.ttf")
const DEATH_SHADER: Shader = preload("res://shaders/death_screen.gdshader")
const STAT_CAPTIONS: Array[String] = ["WAVE", "KILLS", "TIME", "SCORE"]

const SAVE_PATH: String = "user://best_score.cfg"

static var best_score: int = 0
static var _best_loaded: bool = false

var fx_material: ShaderMaterial
var content: CenterContainer
var title_label: Label
var stat_captions: Array[Label] = []
var stat_values: Array[Label] = []
var best_label: Label
var restart_label: Label
var tweens: Array[Tween] = []
var is_active: bool = false
var can_restart: bool = false


func _ready() -> void:
	_load_best()
	layer = 10
	visible = false
	_build_ui()


func _make_label(size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("shadow_offset_x", maxi(size / 14, 2))
	label.add_theme_constant_override("shadow_offset_y", maxi(size / 14, 2))
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return label


func _build_ui() -> void:
	var fx: ColorRect = ColorRect.new()
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_material = ShaderMaterial.new()
	fx_material.shader = DEATH_SHADER
	fx.material = fx_material
	add_child(fx)

	content = CenterContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 34)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(column)

	title_label = _make_label(120, Color(0.75, 0.08, 0.06))
	title_label.text = "YOU DIED"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title_label)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 70)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(grid)

	for caption: String in STAT_CAPTIONS:
		var caption_label: Label = _make_label(34, Color(0.55, 0.12, 0.1))
		caption_label.text = caption
		var value_label: Label = _make_label(34, Color(0.85, 0.82, 0.74))
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.custom_minimum_size.x = 180.0
		grid.add_child(caption_label)
		grid.add_child(value_label)
		stat_captions.append(caption_label)
		stat_values.append(value_label)

	best_label = _make_label(28, Color(0.5, 0.4, 0.4))
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(best_label)

	restart_label = _make_label(30, Color(0.7, 0.62, 0.62))
	restart_label.text = "PRESS R TO CONTINUE"
	restart_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(restart_label)


func show_death() -> void:
	if is_active:
		return
	visible = true
	is_active = true
	can_restart = false
	get_tree().call_group("hud", "hide")
	for wave_hud: Node in get_tree().current_scene.find_children("WaveHUD", "CanvasLayer", true, false):
		(wave_hud as CanvasLayer).hide()
	_populate()
	_play_sequence()


# Best score survives closing the game: it is read once from user:// and written
# the moment a run beats it (so a crash or alt-F4 right after dying loses nothing).
static func _load_best() -> void:
	if _best_loaded:
		return
	_best_loaded = true
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_score = maxi(int(cfg.get_value("best", "score", 0)), 0)


static func _save_best() -> void:
	if preload("res://scripts/story/story_save.gd").from_tools():     # a test died, not the player
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("best", "score", best_score)
	var err: Error = cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("Could not save best score (error %d)" % err)


func _populate() -> void:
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
	if GameManager.score > best_score:
		best_score = GameManager.score
		_save_best()


func _set_param(value: float, param: String) -> void:
	fx_material.set_shader_parameter(param, value)


func _set_stepped(value: float, param: String, steps: float) -> void:
	fx_material.set_shader_parameter(param, floorf(value * steps) / steps)


func _play_sequence() -> void:
	_kill_tweens()
	for param: String in ["pixelation", "blur", "blood", "blackout", "static_amt"]:
		fx_material.set_shader_parameter(param, 0.0)
	content.visible = true
	title_label.visible_ratio = 0.0
	best_label.visible_ratio = 0.0
	restart_label.visible = false
	for label: Label in stat_captions:
		label.visible_ratio = 0.0
	for label: Label in stat_values:
		label.visible_ratio = 0.0

	var static_tween: Tween = _new_tween()
	static_tween.tween_callback(_set_param.bind(0.6, "static_amt"))
	static_tween.tween_interval(0.06)
	static_tween.tween_callback(_set_param.bind(0.0, "static_amt"))
	static_tween.tween_interval(0.05)
	static_tween.tween_callback(_set_param.bind(0.35, "static_amt"))
	static_tween.tween_interval(0.05)
	static_tween.tween_callback(_set_param.bind(0.0, "static_amt"))

	var pixel_tween: Tween = _new_tween()
	pixel_tween.tween_method(_set_stepped.bind("pixelation", 5.0), 0.0, 1.0, 1.6).set_delay(0.2)

	var blur_tween: Tween = _new_tween()
	blur_tween.tween_method(_set_param.bind("blur"), 0.0, 1.0, 2.0).set_delay(0.3)

	var blood_tween: Tween = _new_tween()
	blood_tween.tween_method(_set_param.bind("blood"), 0.0, 1.5, 3.4).set_delay(0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	var blackout_tween: Tween = _new_tween()
	blackout_tween.tween_method(_set_stepped.bind("blackout", 6.0), 0.0, 1.0, 1.0).set_delay(4.2)

	var type_tween: Tween = _new_tween()
	type_tween.tween_interval(5.5)
	type_tween.tween_property(title_label, "visible_ratio", 1.0, 0.8)
	type_tween.tween_interval(0.4)
	for i: int in stat_values.size():
		type_tween.tween_property(stat_captions[i], "visible_ratio", 1.0, 0.25)
		type_tween.tween_property(stat_values[i], "visible_ratio", 1.0, 0.3)
	type_tween.tween_property(best_label, "visible_ratio", 1.0, 0.4)
	type_tween.tween_callback(_start_prompt)

	var gate_tween: Tween = _new_tween()
	gate_tween.tween_interval(3.2)
	gate_tween.tween_callback(func() -> void: can_restart = true)


func _start_prompt() -> void:
	restart_label.visible = true
	var blink: Tween = _new_tween().set_loops()
	blink.tween_interval(0.5)
	blink.tween_callback(func() -> void: restart_label.visible = not restart_label.visible)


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
	content.visible = false
	var current: float = float(fx_material.get_shader_parameter("blackout"))
	var tween: Tween = create_tween()
	tween.tween_method(_set_stepped.bind("blackout", 5.0), current, 1.0, 0.3)
	await tween.finished
	GameManager.reset_time()
	get_tree().reload_current_scene()


func hide_death() -> void:
	visible = false
	is_active = false
	can_restart = false
	_kill_tweens()
	get_tree().call_group("hud", "show")
