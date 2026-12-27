extends Control
# A red scratch around the crosshair for every blow, on the side it came from. It follows as you turn.

const LIFE := 1.1
const RADIUS := 150.0

var player: CharacterBody3D
var _marks: Array = []               # [where from, seconds left, how bad 0..1, ragged edge]


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func add(from: Vector3, how_bad: float) -> void:
	for m in _marks:
		if m[0].distance_to(from) < 1.5:         # the same enemy again
			m[1] = LIFE
			m[2] = maxf(m[2], how_bad)
			return
	var edge: Array = []
	for i in 13:
		edge.append(randf_range(0.35, 1.0))
	_marks.append([from, LIFE, how_bad, edge])
	queue_redraw()


func _process(delta: float) -> void:
	if _marks.is_empty():
		return
	for m in _marks:
		m[1] -= delta / maxf(Engine.time_scale, 0.001)
	_marks = _marks.filter(func(m): return m[1] > 0.0)
	queue_redraw()


func _draw() -> void:
	if player == null or player.is_dead:
		return
	var cam: Camera3D = player.camera
	for m in _marks:
		var to: Vector3 = cam.global_transform.basis.inverse() * (m[0] - cam.global_position)
		var angle := atan2(to.x, -to.z) - PI / 2.0          # straight ahead is up
		var fade: float = clampf(m[1] / LIFE * 1.6, 0.0, 1.0)
		var wide: float = lerpf(0.28, 0.5, m[2])
		var inner := PackedVector2Array()
		var outer := PackedVector2Array()
		var n: int = m[3].size()
		for i in n:
			var k := float(i) / (n - 1) * 2.0 - 1.0
			var dir := Vector2.from_angle(angle + k * wide)
			inner.append(size / 2.0 + dir * RADIUS)
			outer.append(size / 2.0 + dir * (RADIUS + 1.0 + (1.0 - k * k) * lerpf(16.0, 34.0, m[2]) * m[3][i]))
		outer.reverse()
		inner.append_array(outer)
		draw_colored_polygon(inner, Color(0.75, 0.03, 0.02, 0.8 * fade))
