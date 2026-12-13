extends CanvasLayer

# Wave counter, enemies-left, kill count and a centre banner.
# Lives as a child of the WaveSpawner node and reads its state.

const FONT_PATH := "res://assets/font/DeadSecretary.ttf"
const TEXT_COLOR := Color(0.92, 0.92, 0.92, 1.0)
const ACCENT_COLOR := Color(0.9, 0.15, 0.1, 1.0)

const SpawnerScript := preload("res://scripts/wave_spawner.gd")

var spawner = null
var wave_label: Label
var enemies_label: Label
var kills_label: Label
var banner_label: Label
var subtitle_label: Label
var countdown_label: Label
var score_label: Label
var rank_label: Label
var style_bar_bg: ColorRect
var style_bar_fill: ColorRect
var bonus_label: Label
var style_meter = null
var _bonus_feed: Array = []     # [text, seconds_left]

const RANK_COLORS: Array = [
	Color(0.6, 0.6, 0.65), Color(0.4, 0.7, 1.0), Color(0.4, 1.0, 0.5),
	Color(1.0, 0.85, 0.2), Color(1.0, 0.5, 0.1), Color(1.0, 0.15, 0.15),
]
var _banner_tween: Tween = null


func _ready() -> void:
	layer = 2
	spawner = get_parent()
	_build_ui()

	if spawner:
		spawner.wave_started.connect(_on_wave_started)
		spawner.wave_cleared.connect(_on_wave_cleared)
	GameManager.kills_changed.connect(_on_kills_changed)
	_on_kills_changed(GameManager.kills)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	wave_label = _make_label(root, 36, Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	wave_label.offset_top = 16.0
	wave_label.offset_bottom = 66.0

	enemies_label = _make_label(root, 20, Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	enemies_label.offset_top = 66.0
	enemies_label.offset_bottom = 96.0

	kills_label = _make_label(root, 24, Control.PRESET_TOP_RIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	kills_label.offset_left = -300.0
	kills_label.offset_right = -24.0
	kills_label.offset_top = 20.0
	kills_label.offset_bottom = 56.0

	banner_label = _make_label(root, 72, Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	banner_label.offset_top = 180.0
	banner_label.offset_bottom = 280.0
	banner_label.add_theme_color_override("font_color", ACCENT_COLOR)
	banner_label.modulate.a = 0.0

	countdown_label = _make_label(root, 28, Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	countdown_label.offset_top = 280.0
	countdown_label.offset_bottom = 330.0

	# One line under the banner (hall subtitles). Sits below the countdown.
	subtitle_label = _make_label(root, 30, Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	subtitle_label.offset_top = 340.0
	subtitle_label.offset_bottom = 390.0
	subtitle_label.modulate.a = 0.0

	# --- Style meter (top right, under the kill counter) ---
	score_label = _make_label(root, 20, Control.PRESET_TOP_RIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	score_label.offset_left = -300.0
	score_label.offset_right = -24.0
	score_label.offset_top = 56.0
	score_label.offset_bottom = 86.0

	rank_label = _make_label(root, 72, Control.PRESET_TOP_RIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	rank_label.offset_left = -300.0
	rank_label.offset_right = -24.0
	rank_label.offset_top = 90.0
	rank_label.offset_bottom = 180.0

	style_bar_bg = ColorRect.new()
	style_bar_bg.color = Color(0, 0, 0, 0.6)
	style_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_bar_bg.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	style_bar_bg.offset_left = -204.0
	style_bar_bg.offset_right = -24.0
	style_bar_bg.offset_top = 184.0
	style_bar_bg.offset_bottom = 194.0
	root.add_child(style_bar_bg)
	style_bar_fill = ColorRect.new()
	style_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_bar_fill.size = Vector2(0, 10)
	style_bar_bg.add_child(style_bar_fill)

	bonus_label = _make_label(root, 18, Control.PRESET_TOP_RIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	bonus_label.offset_left = -300.0
	bonus_label.offset_right = -24.0
	bonus_label.offset_top = 202.0
	bonus_label.offset_bottom = 330.0


func _make_label(parent: Control, size: int, preset: int, align: int) -> Label:
	var l := Label.new()
	l.set_anchors_preset(preset)
	l.horizontal_alignment = align as HorizontalAlignment
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", TEXT_COLOR)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	var font = load(FONT_PATH)
	if font:
		l.add_theme_font_override("font", font)
	parent.add_child(l)
	return l


func _process(delta: float) -> void:
	if spawner == null:
		return
	_update_style(delta)

	var shown_wave: int = int(spawner.wave)
	if spawner.state == SpawnerScript.State.WAITING:
		shown_wave += 1
		wave_label.text = "WAVE %d" % shown_wave
		enemies_label.text = ""
		if spawner.hold_waves:
			countdown_label.text = spawner.hold_message
		else:
			countdown_label.text = "NEXT WAVE IN %d" % int(ceil(maxf(spawner.time_left, 0.0)))
	elif spawner.state == SpawnerScript.State.ACTIVE:
		wave_label.text = "WAVE %d" % shown_wave
		enemies_label.text = "ENEMIES: %d" % (spawner.alive_count + spawner.to_spawn_count)
		if spawner.debug_log:
			enemies_label.text += "   (spawned %d, alive %d, failed %d)" % [spawner.spawned_this_wave, spawner.alive_count, spawner.spawn_failures]
		countdown_label.text = ""
	else:
		countdown_label.text = ""


func _on_kills_changed(kills: int) -> void:
	kills_label.text = "KILLS: %d" % kills


func _on_wave_started(wave: int, _count: int) -> void:
	_show_banner("WAVE %d" % wave, ACCENT_COLOR)


func _on_wave_cleared(_wave: int) -> void:
	_show_banner("WAVE CLEARED", TEXT_COLOR)


# Big centre text, used by the arena for hall names and doors.
func announce(text: String, sub: String = "") -> void:
	_show_banner(text, ACCENT_COLOR, sub)


func _show_banner(text: String, color: Color, sub: String = "") -> void:
	banner_label.text = text
	banner_label.add_theme_color_override("font_color", color)
	subtitle_label.text = sub
	if _banner_tween:
		_banner_tween.kill()
	banner_label.modulate.a = 1.0
	subtitle_label.modulate.a = 1.0 if sub != "" else 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_interval(3.0 if sub != "" else 1.2)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.8)
	_banner_tween.parallel().tween_property(subtitle_label, "modulate:a", 0.0, 0.8)


func _update_style(delta: float) -> void:
	if style_meter == null:
		style_meter = spawner.get_node_or_null("StyleMeter")
		if style_meter:
			style_meter.bonus.connect(_on_bonus)
	score_label.text = "SCORE: %d" % GameManager.score
	if style_meter == null:
		return

	var rank_color: Color = RANK_COLORS[style_meter.rank]
	rank_label.text = style_meter.get_rank_name()
	rank_label.add_theme_color_override("font_color", rank_color)
	rank_label.modulate.a = 0.35 + 0.65 * clampf(style_meter.style / 20.0, 0.0, 1.0)
	style_bar_fill.color = rank_color
	var bar_width: float = style_bar_bg.size.x
	var within_rank: float = fmod(style_meter.style, 100.0 / 6.0) / (100.0 / 6.0)
	style_bar_fill.size = Vector2(bar_width * within_rank, 10.0)

	# Bonus feed: newest at the top, fades after a moment.
	for entry in _bonus_feed:
		entry[1] -= delta
	_bonus_feed = _bonus_feed.filter(func(e): return e[1] > 0.0)
	var lines: Array = []
	for i in range(_bonus_feed.size() - 1, -1, -1):
		lines.append(_bonus_feed[i][0])
	bonus_label.text = "\n".join(lines)


func _on_bonus(text: String) -> void:
	for entry in _bonus_feed:
		if entry[0] == text:
			entry[1] = 1.6
			return
	_bonus_feed.append([text, 1.6])
	if _bonus_feed.size() > 6:
		_bonus_feed.pop_front()
