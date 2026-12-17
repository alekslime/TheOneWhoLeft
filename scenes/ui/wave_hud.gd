extends CanvasLayer

# Wave counter, enemies-left, kill count and a centre banner.
# Lives as a child of the WaveSpawner node and reads its state.

const FONT_PATH := "res://assets/font/DeadSecretary.ttf"
const TEXT_COLOR := Color(0.92, 0.92, 0.92, 1.0)
const ACCENT_COLOR := Color(0.9, 0.15, 0.1, 1.0)

const SpawnerScript := preload("res://scripts/wave_spawner.gd")
const UI := preload("res://ui/hud/occult_ui.gd")

var spawner = null
var wave_label: Label
var enemies_label: Label
var kills_label: Label
var banner_label: Label
var subtitle_label: Label
var countdown_label: Label
var score_label: Label
var rank_label: Label
var rank_frame: TextureRect
var _last_rank := 0
var style_bar_bg: ColorRect
var style_bar_fill: ColorRect
var bonus_label: Label
var timer_label: Label
var progress_clip: Control
var progress_fill: ColorRect
var bonus_plate: Panel
var dagger: TextureRect
var _wave_total := 0
var _boss_marks: Array = []      # notches on the bar, for bosses with phases
var _progress := 0.0
var _dagger_y := 186.0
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

	# ---------- top centre: wave plate, enemies progress, run timer ----------
	var top := UI.group(root, 0.5, 0.0)
	UI.art(top, "thorn_star_flourish", Vector2(-355, 8), Vector2(215, 147))
	UI.art(top, "thorn_star_flourish", Vector2(140, 8), Vector2(215, 147), true)
	UI.plate(top, Rect2(-145, 40, 290, 70))
	wave_label = UI.label(top, Rect2(-145, 40, 290, 70), 50)

	UI.plate(top, Rect2(-100, 118, 200, 36))
	UI.art(top, "thorn_star_small", Vector2(-134, 119), Vector2(30, 34))
	UI.art(top, "thorn_star_small", Vector2(104, 119), Vector2(30, 34))
	enemies_label = UI.label(top, Rect2(-100, 118, 200, 36), 28)

	UI.art(top, "thorn_star_small", Vector2(-252, 163), Vector2(30, 36))
	UI.art(top, "thorn_star_small", Vector2(222, 163), Vector2(30, 36))
	UI.plate(top, Rect2(-225, 166, 450, 34))
	progress_clip = Control.new()
	progress_clip.clip_contents = true
	progress_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_clip.position = Vector2(-221, 170)
	progress_clip.size = Vector2(442, 26)
	top.add_child(progress_clip)
	progress_fill = ColorRect.new()
	progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_fill.color = UI.BLOOD
	progress_fill.size = Vector2(0, 26)
	progress_clip.add_child(progress_fill)
	var shade := ColorRect.new()                     # darker lower half gives the bar some depth
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top = -11
	shade.offset_bottom = 0
	progress_fill.add_child(shade)

	UI.plate(top, Rect2(-100, 214, 200, 52))
	UI.art(top, "thorn_star_small", Vector2(-136, 221), Vector2(32, 38))
	UI.art(top, "thorn_star_small", Vector2(104, 221), Vector2(32, 38))
	timer_label = UI.label(top, Rect2(-100, 214, 200, 52), 38)

	# ---------- top right: kills, one style plate (rank / score / meter), newest bonus ----------
	var tr := UI.group(root, 1.0, 0.0)
	UI.art(tr, "thorn_star_flourish", Vector2(-399, 53), Vector2(107, 73))
	UI.plate(tr, Rect2(-297, 62, 185, 56))
	UI.art(tr, "thorn_star_small", Vector2(-120, 66), Vector2(28, 32))
	kills_label = UI.label(tr, Rect2(-297, 62, 185, 56), 32)
	kills_label.pivot_offset = Vector2(92, 28)

	UI.plate(tr, Rect2(-297, 126, 185, 62))
	rank_frame = UI.art(tr, "rank_frame", Vector2(-293, 128), Vector2(78, 58))      # engraved frame around the letter
	rank_label = UI.label(tr, Rect2(-293, 128, 78, 58), 44, HORIZONTAL_ALIGNMENT_CENTER, UI.BONE)   # ivory, whatever the rank
	rank_label.pivot_offset = Vector2(39, 29)
	score_label = UI.label(tr, Rect2(-212, 130, 96, 28), 22, HORIZONTAL_ALIGNMENT_RIGHT)
	style_bar_bg = ColorRect.new()
	style_bar_bg.color = Color(1, 1, 1, 0.12)
	style_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_bar_bg.position = Vector2(-212, 166)
	style_bar_bg.size = Vector2(96, 8)
	tr.add_child(style_bar_bg)
	style_bar_fill = ColorRect.new()
	style_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_bar_fill.size = Vector2(0, 8)
	style_bar_bg.add_child(style_bar_fill)

	dagger = UI.art(tr, "dagger_cross", Vector2(-234, 186), Vector2(60, 71))
	bonus_plate = UI.plate(tr, Rect2(-297, 194, 185, 40))
	bonus_plate.modulate.a = 0.0
	bonus_label = UI.label(bonus_plate, Rect2(0, 0, 185, 40), 24)

	# ---------- centre text (screen pixels, below the top plates) ----------
	countdown_label = _make_label(root, 28, Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	countdown_label.offset_top = 235.0
	countdown_label.offset_bottom = 275.0

	banner_label = _make_label(root, 64, Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	banner_label.offset_top = 300.0
	banner_label.offset_bottom = 400.0
	banner_label.add_theme_color_override("font_color", ACCENT_COLOR)
	banner_label.modulate.a = 0.0

	# One line under the banner (hall subtitles).
	subtitle_label = _make_label(root, 30, Control.PRESET_TOP_WIDE, HORIZONTAL_ALIGNMENT_CENTER)
	subtitle_label.offset_top = 405.0
	subtitle_label.offset_bottom = 455.0
	subtitle_label.modulate.a = 0.0


func _make_label(parent: Control, size: int, preset: int, align: int) -> Label:
	var l := Label.new()
	l.set_anchors_preset(preset)
	l.horizontal_alignment = align as HorizontalAlignment
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", TEXT_COLOR)
	l.add_theme_color_override("font_outline_color", UI.outline())
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_font_override("font", UI.font())
	parent.add_child(l)
	return l


func _process(delta: float) -> void:
	if spawner == null:
		return
	_update_style(delta)

	# Total run time.
	var secs := int(GameManager.time_elapsed)
	if secs >= 3600:
		timer_label.text = "%d:%02d:%02d" % [secs / 3600, (secs / 60) % 60, secs % 60]
	else:
		timer_label.text = "%02d:%02d" % [secs / 60, secs % 60]

	var target := 0.0
	var shown_wave: int = int(spawner.wave)
	if spawner.state == SpawnerScript.State.WAITING:
		shown_wave += 1
		wave_label.text = "WAVE %02d" % shown_wave
		enemies_label.add_theme_font_size_override("font_size", 21)
		progress_fill.color = UI.BLOOD_DARK
		if spawner.hold_waves:
			enemies_label.text = "-"
			countdown_label.text = spawner.hold_message
		else:
			enemies_label.text = "NEXT WAVE  %d" % int(ceil(maxf(spawner.time_left, 0.0)))
			countdown_label.text = ""
			target = 1.0 - clampf(spawner.time_left / maxf(spawner.intermission_time, 0.5), 0.0, 1.0)
	elif spawner.state == SpawnerScript.State.ACTIVE:
		wave_label.text = "WAVE %02d" % shown_wave
		var remaining: int = spawner.alive_count + spawner.to_spawn_count
		var total: int = maxi(_wave_total, remaining)
		var done: int = total - remaining
		enemies_label.add_theme_font_size_override("font_size", 28)
		progress_fill.color = UI.BLOOD
		enemies_label.text = "%d / %d" % [done, total]
		target = float(done) / float(maxi(total, 1))
		countdown_label.text = ""
		if is_instance_valid(spawner.boss):      # the bar shows the boss's health instead
			enemies_label.add_theme_font_size_override("font_size", 21)
			enemies_label.text = spawner.wave_title
			target = clampf(spawner.boss.current_health / spawner.boss.max_health, 0.0, 1.0)
			if _boss_marks.is_empty() and "marks" in spawner.boss:
				_mark_bar(spawner.boss.marks)
	else:
		countdown_label.text = ""

	_progress = lerpf(_progress, target, minf(delta * 6.0, 1.0))
	progress_fill.size.x = progress_clip.size.x * clampf(_progress, 0.0, 1.0)

	# The dagger hangs from the bonus plate while there is one, from the kills plate otherwise.
	var has_bonus := not _bonus_feed.is_empty()
	bonus_plate.modulate.a = move_toward(bonus_plate.modulate.a, 1.0 if has_bonus else 0.0, delta * 6.0)
	_dagger_y = lerpf(_dagger_y, 232.0 if has_bonus else 186.0, minf(delta * 10.0, 1.0))
	dagger.position.y = _dagger_y


func _on_kills_changed(kills: int) -> void:
	kills_label.text = "KILLS: %02d" % kills
	if kills > 0:
		var tw := create_tween()
		kills_label.scale = Vector2(1.18, 1.18)
		tw.tween_property(kills_label, "scale", Vector2.ONE, 0.2)


func _mark_bar(at: Array) -> void:
	for x in at:
		var notch := ColorRect.new()
		notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		notch.color = UI.BONE
		notch.position = Vector2(progress_clip.size.x * x - 1.5, 0)
		notch.size = Vector2(3, progress_clip.size.y)
		progress_clip.add_child(notch)
		_boss_marks.append(notch)


func _on_wave_started(wave: int, count: int) -> void:
	_wave_total = count
	for notch in _boss_marks:
		notch.queue_free()
	_boss_marks.clear()
	if spawner.wave_title != "":
		_show_banner(spawner.wave_title, ACCENT_COLOR, spawner.wave_subtitle)
	else:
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
	score_label.text = "%d" % GameManager.score
	if style_meter == null:
		return

	var rank_color: Color = RANK_COLORS[style_meter.rank]
	rank_label.text = style_meter.get_rank_name()
	rank_label.modulate.a = 0.8 + 0.2 * clampf(style_meter.style / 20.0, 0.0, 1.0)
	if style_meter.rank != _last_rank:
		if style_meter.rank > _last_rank:      # rank up: the letter thumps in
			rank_label.scale = Vector2(1.35, 1.35)
			create_tween().tween_property(rank_label, "scale", Vector2.ONE, 0.25)
		_last_rank = style_meter.rank
	style_bar_fill.color = rank_color
	var bar_width: float = style_bar_bg.size.x
	var within_rank: float = fmod(style_meter.style, 100.0 / 6.0) / (100.0 / 6.0)
	style_bar_fill.size = Vector2(bar_width * within_rank, 10.0)

	# Bonus feed: newest at the top, fades after a moment.
	for entry in _bonus_feed:
		entry[1] -= delta
	_bonus_feed = _bonus_feed.filter(func(e): return e[1] > 0.0)
	if not _bonus_feed.is_empty():
		bonus_label.text = str(_bonus_feed[_bonus_feed.size() - 1][0])


func _on_bonus(text: String) -> void:
	bonus_label.text = text
	for entry in _bonus_feed:
		if entry[0] == text:
			entry[1] = 1.6
			return
	_bonus_feed.append([text, 1.6])
	if _bonus_feed.size() > 6:
		_bonus_feed.pop_front()
