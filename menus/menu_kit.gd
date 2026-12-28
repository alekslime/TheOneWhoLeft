extends RefCounted
# What the title screen and the pause menu share: the look of their text, the sounds, and the pages for
# settings, controls and names.

const GameSettings := preload("res://scripts/game_settings.gd")
const Names := preload("res://scripts/story/story_names.gd")
const Places := preload("res://scripts/story/chapters.gd")
const FONT := preload("res://assets/font/DeadSecretary.ttf")
const BONE := Color(0.92, 0.89, 0.82)
const BLOOD := Color(0.9, 0.12, 0.08)
const CONTROLS := [                  # {action} is the key it is on
	["MOVE", "{move_forward} {move_left} {move_back} {move_right}"], ["JUMP", "{jump}"], ["DASH", "{dash}"],
	["SLIDE, OR SLAM FROM THE AIR", "{slide}"], ["SHOOT", "{attack}"], ["THE GUN'S SECOND FIRE", "{alt_fire}"],
	["RELOAD", "{reload}"], ["CHANGE GUN", "1 - 4, WHEEL"], ["PUNCH, OR KNOCK A RAISED ARM ASIDE", "{melee}"],
	["SHUT YOUR EYES", "HOLD {blink}"], ["RAGE, WHEN IT IS FULL", "{rage}"],
]


static func text_style(node: Control, size: int, color := BONE) -> void:
	node.add_theme_font_override("font", FONT)
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	node.add_theme_color_override("font_outline_color", Color.BLACK)
	node.add_theme_constant_override("outline_size", 10)


# The font's capitals have long strokes that run through the letters before them; its small letters are
# plain capitals. So: one flourish to open with, and the rest easy to read.
static func ink(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1).to_lower()


# Bare text that turns red under you, and ticks.
static func button_style(btn: Button, size: int) -> void:
	text_style(btn, size)
	for state in ["font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]:
		btn.add_theme_color_override(state, BLOOD)
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.mouse_entered.connect(btn.grab_focus)
	btn.focus_entered.connect(sound.bind(btn, "ui_move", -14.0))
	btn.pressed.connect(sound.bind(btn, "ui_pick", -7.0))


# Outlives the menu it came from: the button may load another scene.
static func sound(from: Node, what: String, db: float) -> void:
	if not from.is_inside_tree():
		return
	var a := AudioStreamPlayer.new()
	a.stream = load("res://assets/sounds/made/%s.ogg" % what)
	a.volume_db = db
	a.process_mode = Node.PROCESS_MODE_ALWAYS
	a.finished.connect(a.queue_free)
	from.get_tree().root.add_child(a)
	a.play()


static func label(parent: Node, text: String, size: int, color := BONE) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_style(l, size, color)
	parent.add_child(l)
	return l


# "HOLD {blink}" -> "HOLD Q", whatever the key is called on this keyboard.
static func keys(text: String) -> String:
	for action: StringName in InputMap.get_actions():
		var mark := "{%s}" % action
		if mark not in text:
			continue
		var called := "?"
		for e in InputMap.action_get_events(action):
			if e is InputEventKey:
				var code: Key = e.keycode
				if e.physical_keycode:
					code = DisplayServer.keyboard_get_label_from_physical(e.physical_keycode) if DisplayServer.get_name() != "headless" else e.physical_keycode
				called = OS.get_keycode_string(code).to_upper()
				break
			if e is InputEventMouseButton:
				called = {MOUSE_BUTTON_LEFT: "LEFT CLICK", MOUSE_BUTTON_RIGHT: "RIGHT CLICK", MOUSE_BUTTON_MIDDLE: "MIDDLE CLICK"}.get(e.button_index, "MOUSE")
				break
		text = text.replace(mark, called)
	return text


# Every option, a row each.
static func settings(parent: Container) -> void:
	# (all small letters, see ink)
	_slider(parent, "difficulty", 0.0, 2.0, 1.0, func(v): return "DIFFICULTY: %s" % GameSettings.DIFFICULTY[roundi(v)])
	_slider(parent, "sensitivity", 0.0004, 0.004, 0.0001, func(v): return "MOUSE SENSITIVITY: %d%%" % roundi(v / GameSettings.DEFAULTS["sensitivity"] * 100.0))
	_slider(parent, "volume", 0.0, 1.0, 0.05, func(v): return "VOLUME: %d%%" % roundi(v * 100.0))
	_slider(parent, "music", 0.0, 1.0, 0.05, func(v): return "MUSIC: %d%%" % roundi(v * 100.0))
	_slider(parent, "fov", 70.0, 110.0, 1.0, func(v): return "FIELD OF VIEW: %d" % v)
	_slider(parent, "resolution", 0.4, 1.0, 0.1, func(v): return "3D RESOLUTION: %d%%%s" % [roundi(v * 100.0), "  (SLOWER)" if v > 0.55 else ""])
	_slider(parent, "shake", 0.0, 1.0, 0.1, func(v): return "SCREEN SHAKE: %d%%" % roundi(v * 100.0))
	_toggle(parent, "fullscreen", "FULLSCREEN")
	_toggle(parent, "low_graphics", "LOW GRAPHICS")


static func _slider(parent: Container, key: String, low: float, high: float, step: float, text: Callable) -> void:
	var l := label(parent, "", 28)
	var slider := HSlider.new()
	slider.name = key
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.custom_minimum_size = Vector2(420, 0)
	_slider_style(slider)
	slider.set_value_no_signal(GameSettings.values[key])
	l.text = text.call(slider.value).to_lower()
	slider.focus_entered.connect(l.add_theme_color_override.bind("font_color", BLOOD))
	slider.focus_exited.connect(l.add_theme_color_override.bind("font_color", BONE))
	slider.mouse_entered.connect(slider.grab_focus)
	slider.value_changed.connect(func(v: float):
		GameSettings.change(key, v, slider.get_tree())
		l.text = text.call(v).to_lower())
	parent.add_child(slider)


static func _toggle(parent: Container, key: String, caption: String) -> void:
	var btn := Button.new()
	btn.name = key
	button_style(btn, 28)
	var show_state := func(): btn.text = ("%s: %s" % [caption, "ON" if GameSettings.values[key] else "OFF"]).to_lower()
	show_state.call()
	btn.pressed.connect(func():
		GameSettings.change(key, not GameSettings.values[key], btn.get_tree())
		show_state.call())
	parent.add_child(btn)


static func _slider_style(slider: HSlider) -> void:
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


static func controls(parent: Container) -> void:
	for row in CONTROLS:
		_pair(parent, row[0], keys(row[1]), 26, BLOOD)


# The names, and where the missing ones are.
static func names(parent: Container) -> void:
	for who: String in Names.ALL:
		var place := ""
		for title: String in Places.STORY:
			if Places.STORY[title].get_file().get_basename() == Names.ALL[who]:
				place = title
		var known: bool = Names.has(who)
		_pair(parent, place, who if known else "- - -", 30, BLOOD if known else Color(BONE, 0.35))


static func _pair(parent: Container, left: String, right: String, size: int, color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	parent.add_child(row)
	label(row, left.to_lower(), size).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(row.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label(row, right.to_lower(), size, color)
