extends CanvasLayer
# What the story puts on the screen: lines of text, a black curtain, and the eye that opens
# while you look at something.

const SERIF := preload("res://assets/font/OldStandard-Bold.ttf")
const SCRAWL := preload("res://assets/font/DeadSecretary.ttf")
const BONE := Color(0.95, 0.91, 0.84)
const BLOOD := Color(0.85, 0.06, 0.04)

var gaze: float = 0.0                # 0 = nothing to see, 1 = fully seen

var _curtain: ColorRect
var _line: Label
var _eye: TextureRect
var _note: Label
var _noting: Tween
var _eyes: Array = []
var _queue: Array = []               # [text, seconds, spoken by the god?]
var _busy: bool = false


func _init() -> void:
	layer = 5
	_curtain = ColorRect.new()
	_curtain.color = Color.BLACK
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)

	_line = Label.new()
	_line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_line.offset_top = 700.0
	_line.offset_bottom = -90.0
	_line.offset_left = 260.0
	_line.offset_right = -260.0
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_line.add_theme_constant_override("outline_size", 12)
	_line.modulate.a = 0.0
	add_child(_line)

	_note = Label.new()
	_note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_note.offset_top = 54.0
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.add_theme_font_override("font", SERIF)
	_note.add_theme_font_size_override("font_size", 28)
	_note.add_theme_color_override("font_color", BONE)
	_note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_note.add_theme_constant_override("outline_size", 8)
	_note.modulate.a = 0.0
	add_child(_note)

	for i in 5:
		_eyes.append(load("res://ui/hud/eye_%d.png" % (i + 1)))
	_eye = TextureRect.new()
	_eye.set_anchors_preset(Control.PRESET_CENTER)
	_eye.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_eye.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_eye.offset_left = -45.0
	_eye.offset_right = 45.0
	_eye.offset_top = 115.0              # under what you look at, not over it
	_eye.offset_bottom = 205.0
	_eye.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eye.modulate.a = 0.0
	add_child(_eye)


func _process(delta: float) -> void:
	_eye.texture = _eyes[clampi(int(gaze * 5.0), 0, 4)]
	_eye.modulate.a = move_toward(_eye.modulate.a, 0.85 if gaze > 0.02 else 0.0, delta * 4.0)


# Queues a line. `god` makes it red and scrawled.
func say(text: String, seconds: float = 3.2, god: bool = false) -> void:
	_queue.append([text, seconds, god])
	if not _busy:
		_run()


# A few small words at the top, at once, whatever is being said below.
func note(text: String, seconds := 1.6) -> void:
	_note.text = text
	if _noting:
		_noting.kill()
	_noting = create_tween()
	var t := _noting
	t.tween_property(_note, "modulate:a", 0.8, 0.3)
	t.tween_interval(seconds)
	t.tween_property(_note, "modulate:a", 0.0, 0.8)


func is_talking() -> bool:
	return _busy


# Forgets what has not been said yet.
func hush() -> void:
	_queue.clear()


func _run() -> void:
	_busy = true
	while not _queue.is_empty():
		var next: Array = _queue.pop_front()
		_line.text = next[0]
		_line.add_theme_font_override("font", SCRAWL if next[2] else SERIF)
		_line.add_theme_font_size_override("font_size", 96 if next[2] else 42)
		_line.add_theme_color_override("font_color", BLOOD if next[2] else BONE)
		var t := create_tween()
		t.tween_property(_line, "modulate:a", 1.0, 0.08 if next[2] else 0.5)
		t.tween_interval(next[1])
		t.tween_property(_line, "modulate:a", 0.0, 0.6)
		t.tween_interval(0.2)
		await t.finished
	_busy = false


# 1 = black, 0 = clear.
# Hidden while fully clear: a transparent full-screen rect still costs a blend every frame.
func curtain(to: float, seconds: float) -> Tween:
	_curtain.visible = true
	var t := create_tween()
	t.tween_property(_curtain, "color:a", to, seconds)
	if to <= 0.0:
		t.tween_callback(func(): _curtain.visible = false)
	return t
