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
var countdown_label: Label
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


func _process(_delta: float) -> void:
	if spawner == null:
		return

	var shown_wave: int = int(spawner.wave)
	if spawner.state == SpawnerScript.State.WAITING:
		shown_wave += 1
		wave_label.text = "WAVE %d" % shown_wave
		enemies_label.text = ""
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


func _show_banner(text: String, color: Color) -> void:
	banner_label.text = text
	banner_label.add_theme_color_override("font_color", color)
	if _banner_tween:
		_banner_tween.kill()
	banner_label.modulate.a = 1.0
	_banner_tween = create_tween()
	_banner_tween.tween_interval(1.2)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.8)
