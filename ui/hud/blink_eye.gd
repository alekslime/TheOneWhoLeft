extends Control
# The eye over the dash shards: open when you can blink, shut while your eyes are, then slowly
# opening again. Red while the next hit is certain (blink.gd). Under it, for a moment, the name of
# the gun you just raised and what E does with it.

const UI := preload("res://ui/hud/occult_ui.gd")
const AT := Vector2(0, -122)
const WIDE := 38.0
const HIGH := 17.0
const NAME_TIME := 2.6

var _player: CharacterBody3D
var _open := 1.0
var _flash := 0.0
var _named := 0.0
var _name := ""
var _alt := ""
var _drawn: Array = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if _player == null or _player.get("blink") == null:
			_player = null
			return
		_player.weapon_manager.weapon_switched.connect(func(w, _i): _show_gun(w))
	visible = not _player.calm and not _player.is_dead
	var blink: Blink = _player.blink
	var to := 0.0 if Blink.shut else 0.12 + 0.88 * blink.ready_in()
	if to >= 1.0 and _open < 0.995:
		_flash = 1.0
	_open = move_toward(_open, to, delta * 9.0)
	_flash = move_toward(_flash, 0.0, delta * 2.5)
	_named = maxf(_named - delta, 0.0)
	# Drawing it costs half a millisecond: only when it would look different.
	var look := [snappedf(_open, 0.02), snappedf(_flash, 0.05), snappedf(minf(_named, 0.5), 0.05), snappedf(minf(blink.sure, 0.8), 0.05), _name, UI.light]
	if look != _drawn:
		_drawn = look
		queue_redraw()


func _show_gun(w: BaseWeapon) -> void:
	_name = w.weapon_name.to_upper()
	_alt = preload("res://menus/menu_kit.gd").keys("{alt_fire}   ") + w.alt_name if w.alt_name != "" else ""
	_named = NAME_TIME


func _draw() -> void:
	if _player == null:
		return
	var ink: Color = UI.outline() if UI.light else Color(0, 0, 0, 0.9)
	var bone: Color = Color.WHITE if UI.light else UI.BONE
	var sure: float = clampf(_player.blink.sure / Blink.SURE, 0.0, 1.0)
	var ready: bool = _open >= 0.99
	var line := bone if ready else Color(bone, 0.5)
	line = line.lerp(UI.BLOOD, minf(sure * 3.0, 1.0)).lerp(Color.WHITE, _flash)
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 17:
		var k := i / 8.0 - 1.0
		var arch := cos(k * PI / 2.0)
		top.append(AT + Vector2(k * WIDE, HIGH * 0.35 - arch * (HIGH * 1.35 * _open - HIGH * 0.35 * (1.0 - _open))))
		low.append(AT + Vector2(k * WIDE, HIGH * 0.35 + arch * HIGH * 0.7))
	var white := top.duplicate()
	var back := low.duplicate()
	back.reverse()
	white.append_array(back)
	if _open > 0.1:
		draw_colored_polygon(white, Color(ink, 0.55))
		var iris := HIGH * 0.62 * smoothstep(0.1, 0.8, _open)
		draw_circle(AT + Vector2(0, 1), iris, line)
		draw_circle(AT + Vector2(0, 1), iris * 0.45, Color.BLACK)
	for edge in [top, low]:
		draw_polyline(edge, ink, 6.0, true)
		draw_polyline(edge, line, 2.0, true)
	for i in 5:                                  # lashes
		var k := (i - 2) * 0.36
		var from: Vector2 = low[clampi(roundi((k + 1.0) * 8.0), 0, 16)]
		draw_line(from, from + Vector2(k * 7.0, 6.0 - absf(k) * 2.0), line, 2.0, true)
	if _named > 0.0:
		var a := clampf(_named * 2.0, 0.0, 1.0)
		_text(_name, -158.0, 24, Color(bone, a), Color(ink, a))
		_text(_alt, -186.0, 19, Color(bone, a * 0.75), Color(ink, a))


func _text(t: String, y: float, s: int, c: Color, ink: Color) -> void:
	var f := UI.font()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	draw_string_outline(f, Vector2(-w / 2.0, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 6, ink)
	draw_string(f, Vector2(-w / 2.0, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)
