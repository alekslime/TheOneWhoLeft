extends CanvasLayer

# --- STATE ---
var is_paused := false

const GameSettings := preload("res://scripts/game_settings.gd")
const MenuKit := preload("res://menus/menu_kit.gd")
const PLACES := {
	"THE TITLE": "res://menus/TitleMenu.tscn",
}

# --- NODES ---
@onready var root: Control = $Control
@onready var overlay: ColorRect = $Control/Overlay
@onready var panel: Control = $Control/Panel
@onready var title: Label = $Control/Panel/Title
@onready var button_list: Control = $Control/Panel/VBoxContainer
@onready var btn_resume: Button = $Control/Panel/VBoxContainer/Resume
@onready var btn_restart: Button = $Control/Panel/VBoxContainer/Restart
var btn_controls: Button
var btn_checkpoint: Button      # back to the last one; only there when there is one
@onready var btn_settings: Button = $Control/Panel/VBoxContainer/Settings
@onready var btn_quit: Button = $Control/Panel/VBoxContainer/Quit

# Settings panel
@onready var settings_panel: Control = $Control/Panel/SettingsPanel
@onready var btn_settings_back: Button = $Control/Panel/SettingsPanel/Back
var controls_panel: VBoxContainer

# Tween for smooth open/close
var tween: Tween = null


func _ready() -> void:
	visible = true          # the level has this node hidden; only $Control should be toggled
	layer = 20              # over the story's lines and its black curtain, whatever the level says
	root.visible = false
	btn_checkpoint = Button.new()
	btn_checkpoint.name = "Checkpoint"
	btn_restart.add_sibling(btn_checkpoint)
	button_list.move_child(btn_checkpoint, btn_restart.get_index())
	btn_checkpoint.pressed.connect(_reload)
	btn_controls = Button.new()
	btn_controls.name = "Controls"
	btn_settings.add_sibling(btn_controls)
	btn_controls.pressed.connect(func(): _show_page(controls_panel, controls_panel.get_child(-1)))
	_connect_buttons()
	_apply_style()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings.call_deferred()


func _load_settings() -> void:
	GameSettings.load_all()
	GameSettings.apply_all(get_tree())
	MenuKit.settings(settings_panel)
	settings_panel.add_theme_constant_override("separation", 5)
	settings_panel.move_child(btn_settings_back, -1)


func _apply_style() -> void:
	overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	panel.custom_minimum_size = Vector2(420, 0)
	panel.add_theme_constant_override("separation", 26)

	MenuKit.text_style(title, 92)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = MenuKit.ink("PAUSED")

	var labels := ["RESUME", "LAST CHECKPOINT", "RESTART", "SETTINGS", "CONTROLS", "QUIT"]
	var buttons := [btn_resume, btn_checkpoint, btn_restart, btn_settings, btn_controls, btn_quit]
	for i in buttons.size():
		buttons[i].text = MenuKit.ink(labels[i])
		_style_button(buttons[i])
	# The title has the list of chapters.
	var here: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	for place in PLACES:
		if PLACES[place] == here:
			continue
		var travel := Button.new()
		travel.name = "Travel" + place.to_pascal_case()
		travel.text = MenuKit.ink("GO TO " + place)
		travel.pressed.connect(_travel.bind(PLACES[place]))
		_style_button(travel)
		button_list.add_child(travel)
		button_list.move_child(travel, btn_settings.get_index())
	btn_settings_back.text = MenuKit.ink("BACK")
	_style_button(btn_settings_back)

	controls_panel = VBoxContainer.new()
	controls_panel.visible = false
	controls_panel.custom_minimum_size = Vector2(760, 0)
	settings_panel.add_sibling(controls_panel)
	MenuKit.controls(controls_panel)
	var back := Button.new()
	back.text = MenuKit.ink("BACK")
	back.pressed.connect(_show_page.bind(button_list, btn_controls))
	_style_button(back)
	controls_panel.add_child(back)


# Bare bone-white text; the option you're on turns red and gets a claw mark.
func _style_button(btn: Button, font_size: int = 46) -> void:
	btn.custom_minimum_size = Vector2(320, 56)
	MenuKit.button_style(btn, font_size)
	btn.focus_entered.connect(btn.queue_redraw)
	btn.focus_exited.connect(btn.queue_redraw)
	btn.draw.connect(_draw_mark.bind(btn, font_size))


func _draw_mark(btn: Button, font_size: int) -> void:
	if not btn.has_focus():
		return
	var half: float = MenuKit.FONT.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
	var mid := btn.size * 0.5
	for side in [-1.0, 1.0]:
		var x: float = mid.x + side * (half + 30.0)
		for i in 3:     # three scratches
			var at := Vector2(x + side * i * 9.0, mid.y)
			btn.draw_line(at + Vector2(6, -16), at + Vector2(-6, 16), Color.BLACK, 7.0)
			btn.draw_line(at + Vector2(6, -16), at + Vector2(-6, 16), MenuKit.BLOOD, 3.0)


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


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if settings_panel and settings_panel.visible:
			_on_settings_back()
		elif controls_panel.visible:
			_show_page(button_list, btn_controls)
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
	_show_page(button_list, btn_resume)
	var level := get_tree().current_scene as StoryLevel
	btn_checkpoint.visible = level != null and level.has_checkpoint()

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
	GameManager.reset_time()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	get_tree().reload_current_scene()


func _travel(scene: String) -> void:
	StoryLevel.checkpoint = {}
	get_tree().paused = false
	GameManager.reset_time()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	get_tree().change_scene_to_file(scene)


func _show_page(page: Control, focus: Button) -> void:
	for p in [button_list, settings_panel, controls_panel]:
		p.visible = p == page
	title.visible = page == button_list
	focus.grab_focus.call_deferred()


func _on_settings() -> void:
	_show_page(settings_panel, btn_settings_back)


func _on_settings_back() -> void:
	GameSettings.save()
	_show_page(button_list, btn_settings)


func _on_quit() -> void:
	GameSettings.save()
	get_tree().quit()
