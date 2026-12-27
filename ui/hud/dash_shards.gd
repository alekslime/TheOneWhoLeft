extends Control

# Dash charges as three torn wing shards: they break off when used, fill back up, and snap when ready.

const BONE := Color(0.92, 0.89, 0.82)
const SPENT := Color(0.35, 0.05, 0.04)
const SHAPE := [Vector2(-4, -24), Vector2(12, -15), Vector2(6, -8), Vector2(13, 0), Vector2(4, 5),
		Vector2(7, 15), Vector2(-6, 24), Vector2(-12, 7), Vector2(-7, 2), Vector2(-13, -9)]
const GAP := 40.0
const UI := preload("res://ui/hud/occult_ui.gd")

var charges := 3
var fill := [1.0, 1.0, 1.0]
var pop := [0.0, 0.0, 0.0]       # flash when a shard comes back
var burst := [0.0, 0.0, 0.0]     # the ghost shard falling away when used
var _drawn: Array = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)


func set_charges(new_charges: int, timers: Array, recharge_time: float) -> void:
	for i in 3:
		if i < new_charges:
			if i >= charges:
				pop[i] = 1.0
			fill[i] = 1.0
		else:
			if i < charges:
				burst[i] = 1.0
			fill[i] = 1.0 - clampf(timers[i] / recharge_time, 0.0, 1.0)
	charges = new_charges


func _process(delta: float) -> void:
	for i in 3:
		pop[i] = move_toward(pop[i], 0.0, delta * 4.0)
		burst[i] = move_toward(burst[i], 0.0, delta * 3.0)
	# Only when it would look different: drawing these every frame is a tenth of a frame's work.
	var look := [charges, fill.map(func(f): return snappedf(f, 0.02)), pop.duplicate(), burst.duplicate(), UI.light]
	if look != _drawn:
		_drawn = look
		queue_redraw()


func _draw() -> void:
	var shard := PackedVector2Array(SHAPE)
	var outline := shard.duplicate()
	outline.append(shard[0])
	var ink: Color = UI.outline() if UI.light else Color.BLACK
	var ready_color: Color = Color.WHITE if UI.light else BONE
	var spent: Color = Color(0.45, 0.41, 0.38, 0.6) if UI.light else SPENT
	for i in 3:
		var at := Vector2((i - 1) * GAP, -62.0)
		var grow: float = 1.0 + pop[i] * 0.45
		draw_set_transform(at, 0.25, Vector2(grow, grow))
		draw_polyline(outline, ink, 8.0)
		draw_colored_polygon(shard, spent)
		if i < charges:
			draw_colored_polygon(shard, ready_color.lerp(Color.WHITE, pop[i]))
		elif fill[i] > 0.05:
			var top: float = 24.0 - 48.0 * fill[i]
			var box := PackedVector2Array([Vector2(-20, top), Vector2(20, top), Vector2(20, 26), Vector2(-20, 26)])
			for part in Geometry2D.intersect_polygons(shard, box):
				if part.size() >= 3 and not Geometry2D.triangulate_polygon(part).is_empty():
					draw_colored_polygon(part, Color(0.55, 0.52, 0.48))
		draw_polyline(outline, ink, 2.0)
		if burst[i] > 0.0:
			var gone: float = 1.0 - burst[i]
			draw_set_transform(at + Vector2((i - 1) * 25.0, -10.0 + 70.0 * gone) * gone, 0.25 + gone * 3.0)
			draw_colored_polygon(shard, Color(BONE, burst[i]))
