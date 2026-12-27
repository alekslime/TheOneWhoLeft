extends Control
# The title screen: the butterfly, and the way in. Everything is built here in code.
# CONTINUE (when there is a save) goes back to the last level and checkpoint reached, even after
# the game was closed (story/story_save.gd). BEGIN starts the story over in the House, CHAPTERS jumps to any place in it (story/chapters.gd) and
# ENDLESS is the wave arenas. NAMES comes once you have found one (story/hidden_name.gd).

const MenuKit := preload("res://menus/menu_kit.gd")
const LOGO := preload("res://docs/branding/Logo1-negative.png")
const INK := Color8(13, 14, 18)          # the logo's own background
const Places := preload("res://scripts/story/chapters.gd")
const GameSettings := preload("res://scripts/game_settings.gd")
const StorySave := preload("res://scripts/story/story_save.gd")

var _main: VBoxContainer
var _chapters: VBoxContainer
var _endless: VBoxContainer
var _settings: VBoxContainer
var _controls: VBoxContainer
var _names: VBoxContainer
var _pages: Array = []
var _logo: TextureRect
var _curtain: ColorRect


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = false
	GameManager.reset_time()
	GameSettings.load_all()
	GameSettings.apply_all(get_tree())
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = INK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 80)
	add_child(row)

	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(760, 760)
	logo.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(logo)
	_logo = logo

	var menus := Control.new()
	menus.custom_minimum_size = Vector2(620, 0)
	row.add_child(menus)
	_main = _column(menus)
	_chapters = _column(menus)
	_endless = _column(menus)
	_settings = _column(menus)
	_controls = _column(menus)
	_names = _column(menus)
	_pages = [_main, _chapters, _endless, _settings, _controls, _names]

	var saved := StorySave.read()
	if not saved.is_empty():
		_button(_main, "CONTINUE", _continue.bind(saved))
	_button(_main, "BEGIN", _begin)
	_button(_main, "CHAPTERS", _show.bind(_chapters))
	_button(_main, "ENDLESS", _show.bind(_endless))
	if MenuKit.Names.count() > 0:
		_button(_main, "NAMES", _show.bind(_names))
	_button(_main, "SETTINGS", _show.bind(_settings))
	_button(_main, "CONTROLS", _show.bind(_controls))
	_button(_main, "QUIT", get_tree().quit)
	MenuKit.settings(_settings)
	_settings.add_theme_constant_override("separation", 6)
	_button(_settings, "BACK", func(): GameSettings.save(); _show(_main), 42)
	MenuKit.controls(_controls)
	_button(_controls, "BACK", _show.bind(_main), 42)
	MenuKit.names(_names)
	_button(_names, "BACK", _show.bind(_main), 42)
	_main.add_theme_constant_override("separation", 6)
	for page in [[_chapters, Places.STORY, 42], [_endless, Places.ENDLESS, 64]]:
		for place in page[1]:
			_button(page[0], place, _go.bind(page[1][place]), page[2])
		_button(page[0], "BACK", _show.bind(_main), page[2])
	_chapters.add_theme_constant_override("separation", 8)

	_curtain = ColorRect.new()
	_curtain.color = Color.BLACK
	_curtain.mouse_filter = MOUSE_FILTER_IGNORE
	_curtain.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_curtain)
	create_tween().tween_property(_curtain, "color:a", 0.0, 1.6)
	_show(_main)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _main.visible:
		if _settings.visible:
			GameSettings.save()
		_show(_main)
		get_viewport().set_input_as_handled()


func _show(page: VBoxContainer) -> void:
	for p in _pages:
		p.visible = p == page
	var first: Control = page.get_child(0)
	if not first is Button:                 # a page to read, or sliders: BACK
		first = page.get_child(-1)
	first.grab_focus.call_deferred()


func _begin() -> void:
	StorySave.clear()
	_go(Places.STORY["THE HOUSE"])


func _continue(saved: Dictionary) -> void:
	_go(saved["scene"], saved["checkpoint"])


func _go(scene: String, checkpoint := {}) -> void:
	StoryLevel.checkpoint = checkpoint
	for page in _pages:
		page.visible = false
	_curtain.mouse_filter = MOUSE_FILTER_STOP
	await create_tween().tween_property(_curtain, "color:a", 1.0, 0.8).finished
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	get_tree().change_scene_to_file(scene)


func _column(parent: Control) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	parent.add_child(col)
	return col


func _button(parent: Control, text: String, action: Callable, size := 64) -> Button:
	var btn := Button.new()
	btn.text = MenuKit.ink(text)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	MenuKit.button_style(btn, size)
	btn.pressed.connect(action)
	parent.add_child(btn)
	return btn
