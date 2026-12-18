extends CanvasLayer

# --- STATE ---
var is_paused := false

const GameSettings := preload("res://scripts/game_settings.gd")
const FONT := preload("res://assets/font/DeadSecretary.ttf")
const BONE := Color(0.92, 0.89, 0.82)
const PLACES := {
	"THE TITLE": "res://menus/TitleMenu.tscn",
}
const BLOOD := Color(0.9, 0.12, 0.08)

# --- NODES ---
@onready var root: Control = $Control
@onready var overlay: ColorRect = $Control/Overlay
@onready var panel: Control = $Control/Panel
@onready var title: Label = $Control/Panel/Title
@onready var button_list: Control = $Control/Panel/VBoxContainer
@onready var btn_resume: Button = $Control/Panel/VBoxContainer/Resume
@onready var btn_restart: Button = $Control/Panel/VBoxContainer/Restart
var btn_checkpoint: Button      # back to the last one; only there when there is one
@onready var btn_settings: Button = $Control/Panel/VBoxContainer/Settings
@onready var btn_quit: Button = $Control/Panel/VBoxContainer/Quit

# Settings panel
@onready var settings_panel: Control = $Control/Panel/SettingsPanel
@onready var btn_settings_back: Button = $Control/Panel/SettingsPanel/Back
@onready var sensitivity_slider: HSlider = $Control/Panel/SettingsPanel/SensitivitySlider
@onready var sensitivity_label: Label = $Control/Panel/SettingsPanel/SensitivityLabel

# Tween for smooth open/close
var tween: Tween = null


func _ready() -> void:
	visible = true          # the level has this node hidden; only $Control should be toggled
	root.visible = false
	btn_checkpoint = Button.new()
	btn_checkpoint.name = "Checkpoint"
	btn_checkpoint.text = "LAST CHECKPOINT"
	btn_restart.add_sibling(btn_checkpoint)
	button_list.move_child(btn_checkpoint, btn_restart.get_index())
	btn_checkpoint.pressed.connect(_reload)
	_connect_buttons()
	_apply_style()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings.call_deferred()


func _load_settings() -> void:
	GameSettings.load_all()
	GameSettings.apply_all(get_tree())
	sensitivity_slider.set_value_no_signal(GameSettings.values["sensitivity"])
	_show_sensitivity()
	_add_slider("volume", 0.0, 1.0, 0.05, func(v): return "VOLUME: %d%%" % roundi(v * 100.0))
	_add_slider("fov", 70.0, 110.0, 1.0, func(v): return "FIELD OF VIEW: %d" % v)
	_add_slider("resolution", 0.4, 1.0, 0.1, func(v): return "3D RESOLUTION: %d%%%s" % [roundi(v * 100.0), "  (SLOWER)" if v > 0.55 else ""])
	_add_slider("shake", 0.0, 1.0, 0.1, func(v): return "SCREEN SHAKE: %d%%" % roundi(v * 100.0))
	_add_toggle("fullscreen", "FULLSCREEN")
	_add_toggle("low_graphics", "LOW GRAPHICS")


# A label and a slider for one setting, placed above BACK. `text` turns the value into the label.
func _add_slider(key: String, low: float, high: float, step: float, text: Callable) -> void:
	var label := Label.new()
	_style_text(label, 30, BONE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var slider := HSlider.new()
	slider.name = key
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	_style_slider(slider)
	slider.set_value_no_signal(GameSettings.values[key])
	label.text = text.call(slider.value)
	slider.value_changed.connect(func(v: float):
		GameSettings.change(key, v, get_tree())
		label.text = text.call(v))
	_add_row(label)
	_add_row(slider)


func _add_toggle(key: String, caption: String) -> void:
	var btn := Button.new()
	btn.name = key
	_style_button(btn, 30)
	var show_state := func(): btn.text = "%s: %s" % [caption, "ON" if GameSettings.values[key] else "OFF"]
	show_state.call()
	btn.pressed.connect(func():
		GameSettings.change(key, not GameSettings.values[key], get_tree())
		show_state.call()
		btn.queue_redraw())
	_add_row(btn)


func _add_row(node: Control) -> void:
	settings_panel.add_child(node)
	settings_panel.move_child(node, btn_settings_back.get_index())


func _apply_style() -> void:
	overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	panel.custom_minimum_size = Vector2(420, 0)
	panel.add_theme_constant_override("separation", 26)

	_style_text(title, 92, BONE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = "PAUSED"

	var labels := ["RESUME", "RESTART", "SETTINGS", "QUIT"]
	var buttons := [btn_resume, btn_checkpoint, btn_restart, btn_settings, btn_quit]
	for i in buttons.size():
		buttons[i].text = labels[i]
		_style_button(buttons[i])
	# The title has the list of chapters.
	var here: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	for place in PLACES:
		if PLACES[place] == here:
			continue
		var travel := Button.new()
		travel.name = "Travel" + place.to_pascal_case()
		travel.text = "GO TO " + place
		travel.pressed.connect(_travel.bind(PLACES[place]))
		_style_button(travel)
		button_list.add_child(travel)
		button_list.move_child(travel, btn_settings.get_index())
	btn_settings_back.text = "BACK"
	_style_button(btn_settings_back)

	_style_text(sensitivity_label, 30, BONE)
	sensitivity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_slider(sensitivity_slider)


func _style_text(node: Control, size: int, color: Color) -> void:
	node.add_theme_font_override("font", FONT)
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	node.add_theme_color_override("font_outline_color", Color.BLACK)
	node.add_theme_constant_override("outline_size", 10)


# Bare bone-white text; the option you're on turns red and gets a claw mark.
func _style_button(btn: Button, font_size: int = 46) -> void:
	btn.custom_minimum_size = Vector2(320, 56)
	_style_text(btn, font_size, BONE)
	for state in ["font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]:
		btn.add_theme_color_override(state, BLOOD)
	for state in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.mouse_entered.connect(btn.grab_focus)
	btn.focus_entered.connect(btn.queue_redraw)
	btn.focus_exited.connect(btn.queue_redraw)
	btn.draw.connect(_draw_mark.bind(btn, font_size))


func _draw_mark(btn: Button, font_size: int) -> void:
	if not btn.has_focus():
		return
	var half: float = FONT.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
	var mid := btn.size * 0.5
	for side in [-1.0, 1.0]:
		var x: float = mid.x + side * (half + 30.0)
		for i in 3:     # three scratches
			var at := Vector2(x + side * i * 9.0, mid.y)
			btn.draw_line(at + Vector2(6, -16), at + Vector2(-6, 16), Color.BLACK, 7.0)
			btn.draw_line(at + Vector2(6, -16), at + Vector2(-6, 16), BLOOD, 3.0)


func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(BONE, 0.35)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	var filled: StyleBoxFlat = track.duplicate()
	filled.bg_color = BLOOD
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	var knob := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	for y in 22:
		for x in 22:
			var d := absf(x - 10.5) + absf(y - 10.5)
			if d <= 11.0:
				knob.set_pixel(x, y, BONE if d <= 8.0 else Color.BLACK)
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(icon, ImageTexture.create_from_image(knob))


func _connect_buttons() -> void:
	if btn_resume:
		btn_resume.pressed.connect(_on_resume)
	else:
		push_warning("PauseMenu: btn_resume not found")
	if btn_restart:
		btn_restart.pressed.connect(_on_restart)
	else:
		push_warning("PauseMenu: btn_restart not found")
	if btn_settings:
		btn_settings.pressed.connect(_on_settings)
	else:
		push_warning("PauseMenu: btn_settings not found")
	if btn_quit:
		btn_quit.pressed.connect(_on_quit)
	else:
		push_warning("PauseMenu: btn_quit not found")
	if btn_settings_back:
		btn_settings_back.pressed.connect(_on_settings_back)
	else:
		push_warning("PauseMenu: btn_settings_back not found")
	if sensitivity_slider:
		sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	else:
		push_warning("PauseMenu: sensitivity_slider not found")


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if settings_panel and settings_panel.visible:
			_on_settings_back()
		else:
			toggle_pause()


func toggle_pause() -> void:
	is_paused = !is_paused
	if is_paused:
		_open()
	else:
		_close()


func _open() -> void:
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	root.visible = true
	settings_panel.visible = false
	button_list.visible = true
	var level := get_tree().current_scene as StoryLevel
	btn_checkpoint.visible = level != null and level.has_checkpoint()
	btn_resume.grab_focus.call_deferred()

	# Animate panel sliding in
	panel.modulate.a = 0.0
	panel.position.y += 20.0
	if tween:
		tween.kill()
	tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(panel, "modulate:a", 1.0, 0.18)
	tween.tween_property(panel, "position:y", panel.position.y - 20.0, 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(overlay, "color:a", 0.82, 0.2)


func _close() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if tween:
		tween.kill()
	tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(panel, "modulate:a", 0.0, 0.12)
	tween.tween_property(overlay, "color:a", 0.0, 0.12)
	await tween.finished
	root.visible = false


func _on_resume() -> void:
	is_paused = false
	_close()


func _on_restart() -> void:
	StoryLevel.checkpoint = {}      # from the very beginning
	_reload()


func _reload() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	get_tree().reload_current_scene()


func _travel(scene: String) -> void:
	StoryLevel.checkpoint = {}
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	get_tree().change_scene_to_file(scene)


func _on_settings() -> void:
	button_list.visible = false
	settings_panel.visible = true
	btn_settings_back.grab_focus.call_deferred()


func _on_settings_back() -> void:
	GameSettings.save()
	settings_panel.visible = false
	button_list.visible = true
	btn_settings.grab_focus.call_deferred()


func _on_quit() -> void:
	GameSettings.save()
	get_tree().quit()


func _on_sensitivity_changed(value: float) -> void:
	GameSettings.change("sensitivity", value, get_tree())
	_show_sensitivity()


# 100% = the default speed, easier to read than the raw number.
func _show_sensitivity() -> void:
	sensitivity_label.text = "MOUSE SENSITIVITY: %d%%" % roundi(sensitivity_slider.value / GameSettings.DEFAULTS["sensitivity"] * 100.0)
