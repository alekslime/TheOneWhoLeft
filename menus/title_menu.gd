extends Control
# The title screen: the butterfly, and the way in. Everything is built here in code.
# BEGIN starts the story in the House; CHAPTERS jumps straight to one of the three places.

const FONT := preload("res://assets/font/DeadSecretary.ttf")
const LOGO := preload("res://docs/branding/Logo1-negative.png")
const BONE := Color(0.92, 0.89, 0.82)
const BLOOD := Color(0.9, 0.12, 0.08)
const INK := Color8(13, 14, 18)          # the logo's own background
const CHAPTERS := {
	"THE HOUSE": "res://scenes/levels/house.tscn",
	"HELL": "res://scenes/player/test_level.tscn",
	"HEAVEN": "res://scenes/levels/heaven.tscn",
}

var _main: VBoxContainer
var _chapters: VBoxContainer
var _curtain: ColorRect


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = false
	Engine.time_scale = 1.0
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = INK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 120)
	add_child(row)

	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(760, 760)
	logo.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(logo)

	var menus := Control.new()
	menus.custom_minimum_size = Vector2(460, 0)
	row.add_child(menus)
	_main = _column(menus)
	_chapters = _column(menus)

	_button(_main, "BEGIN", _go.bind(CHAPTERS["THE HOUSE"]))
	_button(_main, "CHAPTERS", _show.bind(true))
	_button(_main, "QUIT", get_tree().quit)
	for chapter in CHAPTERS:
		_button(_chapters, chapter, _go.bind(CHAPTERS[chapter]))
	_button(_chapters, "BACK", _show.bind(false))

	_curtain = ColorRect.new()
	_curtain.color = Color.BLACK
	_curtain.mouse_filter = MOUSE_FILTER_IGNORE
	_curtain.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_curtain)
	create_tween().tween_property(_curtain, "color:a", 0.0, 1.6)
	_show(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _chapters.visible:
		_show(false)
		get_viewport().set_input_as_handled()


func _show(chapters: bool) -> void:
	_main.visible = not chapters
	_chapters.visible = chapters
	var first: Button = (_chapters if chapters else _main).get_child(0)
	first.grab_focus.call_deferred()


func _go(scene: String) -> void:
	_main.visible = false
	_chapters.visible = false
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


func _button(parent: Control, text: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_font_override("font", FONT)
	btn.add_theme_font_size_override("font_size", 64)
	btn.add_theme_color_override("font_color", BONE)
	btn.add_theme_color_override("font_outline_color", Color.BLACK)
	btn.add_theme_constant_override("outline_size", 10)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(state, BLOOD)
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.mouse_entered.connect(btn.grab_focus)
	btn.pressed.connect(action)
	parent.add_child(btn)
	return btn
