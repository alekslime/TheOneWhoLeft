extends CanvasLayer
# The fighting part of the HUD in a story level: how well it is going (style_meter.gd) in the top
# right corner, and the health of whatever is in the group "boss" along the top. Both are only there
# while there is something to show. Added by story_level.gd.
#
# A boss is any node in the group with boss_title() and boss_left() (0..1), and optionally
# boss_marks(); or an enemy with the meta "boss_title".

const UI := preload("res://ui/hud/occult_ui.gd")
const Meter := preload("res://scripts/style_meter.gd")
const WIDTH := 760.0
const RANK_COLORS: Array = [Color(0.6, 0.6, 0.65), Color(0.75, 0.8, 0.9), Color(0.95, 0.9, 0.75),
		Color(1.0, 0.8, 0.3), Color(1.0, 0.45, 0.1), Color(1.0, 0.12, 0.1)]

var meter: Node
var boss: Node = null

var _style: Control
var _rank: Label
var _bar: ColorRect
var _feed: Label
var _feed_left := 0.0
var _last_rank := -1
var _boss_box: Control
var _boss_name: Label
var _fill: ColorRect
var _ghost: ColorRect
var _marks: Array = []
var _shown := 0.0
var _look := 0.0


func _ready() -> void:
	layer = 2
	meter = Meter.new()
	meter.name = "StyleMeter"
	# In the story health lies on the floor between fights as well: a kill gives a little less.
	meter.heal_on_kill = 2.0
	meter.heal_close_bonus = 2.0
	meter.heal_melee_bonus = 6.0
	meter.heal_per_rank = 0.6
	add_child(meter)
	meter.bonus.connect(func(t):
		_feed.text = t if _feed_left <= 0.3 or _feed.text == t else _feed.text.get_slice("\n", 0) + "\n" + t
		_feed_left = 1.5)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_style = UI.group(root, 1.0, 0.0)
	UI.plate(_style, Rect2(-250, 40, 150, 84))
	_rank = UI.label(_style, Rect2(-250, 36, 150, 78), 60)
	_rank.pivot_offset = Vector2(75, 39)
	_bar = _rect(_style, Vector2(-240, 112), Vector2(0, 5), UI.BONE)
	_feed = UI.label(_style, Rect2(-420, 132, 320, 70), 25, HORIZONTAL_ALIGNMENT_RIGHT)
	_feed.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_style.modulate.a = 0.0

	_boss_box = UI.group(root, 0.5, 0.0)
	UI.art(_boss_box, "thorn_star_small", Vector2(-WIDTH / 2 - 44, 74), Vector2(34, 40))
	UI.art(_boss_box, "thorn_star_small", Vector2(WIDTH / 2 + 10, 74), Vector2(34, 40))
	UI.plate(_boss_box, Rect2(-WIDTH / 2, 80, WIDTH, 28))
	_ghost = _rect(_boss_box, Vector2(-WIDTH / 2 + 5, 85), Vector2(WIDTH - 10, 18), Color(0.95, 0.85, 0.7, 0.8))
	_fill = _rect(_boss_box, Vector2(-WIDTH / 2 + 5, 85), Vector2(WIDTH - 10, 18), UI.BLOOD)
	_boss_name = UI.label(_boss_box, Rect2(-WIDTH / 2, 34, WIDTH, 44), 34)
	_boss_box.modulate.a = 0.0


func _rect(parent: Control, at: Vector2, size: Vector2, c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = at
	r.size = size
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		_find_boss()
	_show_boss(delta)
	_show_style(delta)


func _find_boss() -> void:
	var now: Node = null
	for b in get_tree().get_nodes_in_group("boss"):
		if b.get("is_dead") != true:
			now = b
			break
	if now == boss:
		return
	boss = now
	for m in _marks:
		m.queue_free()
	_marks.clear()
	if boss == null:
		return
	_boss_name.text = boss.boss_title() if boss.has_method("boss_title") else str(boss.get_meta("boss_title", ""))
	_shown = 0.0
	_ghost.size.x = 0.0
	for at in boss.boss_marks() if boss.has_method("boss_marks") else []:
		_marks.append(_rect(_boss_box, Vector2(-WIDTH / 2 + 5 + (WIDTH - 10) * at - 1.5, 85), Vector2(3, 18), UI.BONE))


func _show_boss(delta: float) -> void:
	var on := boss != null and is_instance_valid(boss)
	_boss_box.modulate.a = move_toward(_boss_box.modulate.a, 1.0 if on else 0.0, delta * 1.5)
	_boss_box.visible = _boss_box.modulate.a > 0.0
	if not on:
		return
	var left: float = boss.boss_left() if boss.has_method("boss_left") else boss.current_health / boss.max_health
	_shown = move_toward(_shown, clampf(left, 0.0, 1.0), delta * (0.9 if left > _shown else 4.0))
	_fill.size.x = (WIDTH - 10.0) * _shown
	_ghost.size.x = maxf(move_toward(_ghost.size.x, _fill.size.x, delta * 160.0), _fill.size.x)


func _show_style(delta: float) -> void:
	var on: bool = meter.style > 0.5
	_style.modulate.a = move_toward(_style.modulate.a, 1.0 if on else 0.0, delta * (5.0 if on else 1.2))
	_style.visible = _style.modulate.a > 0.0
	_feed_left -= delta
	if not _style.visible and meter.rank == _last_rank:
		return
	if meter.rank != _last_rank:
		if meter.rank > _last_rank:
			_rank.scale = Vector2.ONE * 1.6
			create_tween().tween_property(_rank, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
		_last_rank = meter.rank
		_rank.text = meter.get_rank_name()
		_rank.add_theme_color_override("font_color", RANK_COLORS[meter.rank])
		_bar.color = RANK_COLORS[meter.rank]
	_bar.size.x = 130.0 * (fmod(meter.style, Meter.RANK_STEP) / Meter.RANK_STEP if meter.style < 100.0 else 1.0)
	_feed.modulate.a = clampf(_feed_left * 2.0, 0.0, 1.0)
