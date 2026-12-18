extends Control
# The end of the road: black, the last words, the butterfly, then back to the title screen.
# The words are the ones that close the README.

const SERIF := preload("res://assets/font/OldStandard-Bold.ttf")
const LOGO := preload("res://docs/branding/Logo1-negative.png")
const BONE := Color(0.95, 0.91, 0.84)
const INK := Color8(13, 14, 18)
const TITLE := "res://menus/TitleMenu.tscn"
const LINES := [
	"You did come home. You locked your door, and they lived behind it.",
	"Then it was winter, and they were quiet, and you were glad of the quiet.",
	"She is still playing. She has you walk up the path, and open the door.",
	"You always leave. She always starts again.",
	"You were not blind because you could not see.",
	"You were blind because you chose not to look.",
]

var _line: Label
var _logo: TextureRect


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)

	_line = Label.new()
	_line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line.add_theme_font_override("font", SERIF)
	_line.add_theme_font_size_override("font_size", 46)
	_line.add_theme_color_override("font_color", BONE)
	_line.modulate.a = 0.0
	add_child(_line)

	_logo = TextureRect.new()
	_logo.texture = LOGO
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.set_anchors_and_offsets_preset(PRESET_CENTER)
	_logo.offset_left = -380.0
	_logo.offset_right = 380.0
	_logo.offset_top = -380.0
	_logo.offset_bottom = 380.0
	_logo.modulate.a = 0.0
	add_child(_logo)
	_play()


func _play() -> void:
	await get_tree().create_timer(1.5).timeout
	for text in LINES:
		_line.text = text
		var t := create_tween()
		t.tween_property(_line, "modulate:a", 1.0, 1.2)
		t.tween_interval(3.2)
		t.tween_property(_line, "modulate:a", 0.0, 1.0)
		t.tween_interval(0.6)
		await t.finished
	var bg_fade := create_tween()
	bg_fade.tween_property(get_child(0), "color", INK, 2.0)
	await create_tween().tween_property(_logo, "modulate:a", 1.0, 2.0).finished
	await get_tree().create_timer(5.0).timeout
	await create_tween().tween_property(self, "modulate:a", 0.0, 1.5).finished
	get_tree().change_scene_to_file(TITLE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		get_tree().change_scene_to_file(TITLE)
