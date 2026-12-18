extends Node3D
# The inside of the House, everything built from code. North is -z; the front door is at z = 0.

const Kit := preload("res://scripts/story/kit.gd")
const Looks := preload("res://scripts/story/house_looks.gd")

const HIGH := 2.7
const OAK := Color(0.40, 0.26, 0.15)
const DARK_OAK := Color(0.22, 0.14, 0.085)
const PINE := Color(0.52, 0.37, 0.22)
const LINEN := Color(0.72, 0.68, 0.60)
const IRON := Color(0.07, 0.07, 0.075)
const CHINA := Color(0.75, 0.73, 0.68)
const WAX := Color(0.85, 0.78, 0.62)

# Windows and doors: [from, to, bottom, top]
const FRONT_DOOR: Array = [-0.55, 0.55, 0.0, 2.15]
const DINING_WEST: Array = [[-5.1, -3.8, 0.95, 2.15], [-2.7, -1.4, 0.95, 2.15]]
const DINING_FRONT: Array = [-4.6, -3.2, 0.95, 2.15]
const CHILD_FRONT: Array = [3.1, 4.5, 0.95, 2.15]
const CHILD_EAST: Array = [-3.1, -1.9, 0.95, 2.15]
const BED_WINDOW: Array = [-0.85, 0.85, 1.45, 2.4]

const EVENING := Color(1.0, 0.62, 0.32)
const ASH := Color(0.42, 0.46, 0.55)

var front_door: Node3D
var bedroom_door: Node3D
var study_door: Node3D

var _kit: Kit
var _rooms: Dictionary = {}          # name -> {mat, lamps: [[pos, reach, colour, strength, kind]]}
var _flames: Dictionary = {}         # lamp group -> [flame materials]
var _level: Dictionary = {}          # lamp group -> 0..1
var _pictures: Array = []            # [material, base glow]
var _wall_eyes: ShaderMaterial
var _time: float = 0.0

var day: float = 1.0                 # 1 = evening sun, 0 = what is left after it
var door_light: float = 1.0          # the sun through the open front door
var red: float = 0.0                 # the light from below


func build() -> void:
	_kit = Kit.new(self)
	_hall()
	_dining()
	_child()
	_bedroom()
	_stairs()
	_eyes()
	_colliders()
	_process(0.0)


# ── Light ────────────────────────────────────────────────────────────────────

# kind: "day" follows the sky, "red" the stairs, anything else is a group of candles.
func _room(id: String, lo: Vector3, hi: Vector3, ambient: Color, lamps: Array, panes: Array) -> ShaderMaterial:
	var m := Looks.make(Looks.ROOM)
	m.set_shader_parameter("lo", lo)
	m.set_shader_parameter("hi", hi)
	var at := PackedVector4Array()
	for i in 5:
		at.append(Vector4(lamps[i][0].x, lamps[i][0].y, lamps[i][0].z, lamps[i][1]) if i < lamps.size() else Vector4(0, -90, 0, 0.1))
	m.set_shader_parameter("lamps", at)
	var rects := PackedVector4Array()
	var walls := PackedVector2Array()
	for i in 4:
		var p: Array = panes[i] if i < panes.size() else [0, 900.0, [0, 0, 0, 0]]
		walls.append(Vector2(p[0], p[1]))
		rects.append(Vector4(p[2][0], p[2][1], p[2][2], p[2][3]))
	m.set_shader_parameter("panes", rects)
	m.set_shader_parameter("pane_walls", walls)
	_rooms[id] = {"mat": m, "lamps": lamps, "ambient": ambient}
	for l in lamps:
		if not l[4] in ["day", "red"] and not _level.has(l[4]):
			_level[l[4]] = 1.0
			_flames[l[4]] = []
	return m


func _process(delta: float) -> void:
	_time += delta
	for id in _rooms:
		var room: Dictionary = _rooms[id]
		var colors := PackedVector3Array()
		for i in 5:
			var c := Color.BLACK
			if i < room["lamps"].size():
				var l: Array = room["lamps"][i]
				match l[4]:
					"day":
						c = (l[2] as Color) * (float(l[3]) * lerpf(0.22, 1.0, day))
						c = c.lerp(ASH * c.get_luminance() * 1.6, 1.0 - day)
					"red":
						c = (l[2] as Color) * (float(l[3]) * red)
					_:
						var flicker := 0.86 + 0.09 * sin(_time * 11.0 + i * 3.0) + 0.07 * sin(_time * 17.3 + i)
						c = (l[2] as Color) * (float(l[3]) * float(_level[l[4]]) * flicker)
			colors.append(Vector3(c.r, c.g, c.b))
		var m: ShaderMaterial = room["mat"]
		m.set_shader_parameter("lamp_colors", colors)
		var a: Color = room["ambient"]
		var dim := lerpf(0.65, 1.0, day)
		m.set_shader_parameter("ambient", Vector3(a.r, a.g, a.b) * dim)
		var s := EVENING * (2.1 * day * (door_light if id == "hall" else 1.0))
		m.set_shader_parameter("sun_color", Vector3(s.r, s.g, s.b))
	for p in _pictures:
		var g: Color = p[1] * lerpf(0.5, 1.0, day)
		p[0].set_shader_parameter("glow", Vector3(g.r, g.g, g.b))


# Candles of one group go out or come on.
func set_candles(group: String, to: float, seconds: float) -> void:
	var t := create_tween()
	t.tween_method(func(x: float):
		_level[group] = x
		for m in _flames[group]:
			m.set_shader_parameter("lit", x), _level[group], to, seconds)


func _candle(at: Vector3, tall: float, group: String) -> void:
	_kit.lathe([[0.0, 0.0], [0.065, 0.0], [0.07, 0.015], [0.02, 0.025]], Transform3D(Basis.IDENTITY, at), IRON)
	_kit.tube(at, at + Vector3.UP * tall, 0.021, 0.018, 8, WAX)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	var m := Looks.make(Looks.FLAME)
	_flames[group].append(m)
	var mi := _sheet(quad, m, Transform3D(Basis.IDENTITY, at + Vector3.UP * (tall + 0.085)))
	mi.extra_cull_margin = 0.5


func _sheet(mesh: Mesh, m: Material, place: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.transform = place
	return mi


# A flat picture that faces along `out`.
func _picture(what: int, size: Vector2, at: Vector3, out: Vector3, glow: Color, tilt: float = 0.0) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var m := Looks.make(Looks.PICTURE)
	m.set_shader_parameter("what", what)
	_pictures.append([m, glow])
	var up := Vector3.UP if absf(out.y) < 0.5 else Vector3.FORWARD
	var b := Basis(up.cross(out), up, out) * Basis(Vector3.BACK, tilt)
	var mi := _sheet(quad, m, Transform3D(b, at))
	if absf(out.y) > 0.5:
		m.render_priority = -5


func _shadow(at: Vector3, size: Vector2) -> void:
	_picture(4, size, at + Vector3.UP * 0.012, Vector3.UP, Color.BLACK)


# ── Shells ───────────────────────────────────────────────────────────────────

# Floor, ceiling and beams of one room.
func _shell(lo: Vector3, hi: Vector3, boards: Color) -> void:
	var size := hi - lo
	var mid := (lo + hi) / 2.0
	_kit.box(Vector3(size.x + 0.2, 0.1, size.z + 0.2), Vector3(mid.x, -0.05, mid.z), boards, Kit.BOARDS)
	_kit.box(Vector3(size.x + 0.2, 0.1, size.z + 0.2), Vector3(mid.x, HIGH + 0.05, mid.z), Color(0.5, 0.45, 0.38))
	var count := int(size.z / 1.3)
	for i in count:
		_kit.box(Vector3(size.x, 0.13, 0.14), Vector3(mid.x, HIGH - 0.06, lo.z + (i + 0.5) * size.z / count), DARK_OAK, Kit.WOOD)


# The frame around an opening, on the inner face of a wall. `side` points into the room.
func _frame(along_x: bool, at: float, hole: Array, side: float, window: bool, deep: float = 0.05) -> void:
	var put := func(u: float, y: float, w: float, h: float, d: float, off: float):
		var size := Vector3(w, h, d) if along_x else Vector3(d, h, w)
		var pos := Vector3(u, y, at + side * off) if along_x else Vector3(at + side * off, y, u)
		_kit.box(size, pos, OAK, Kit.WOOD)
	var mid: float = (hole[0] + hole[1]) / 2.0
	var tall: float = hole[3] - hole[2]
	var w: float = hole[1] - hole[0]
	for u in [hole[0] - 0.05, hole[1] + 0.05]:
		put.call(u, hole[2] + tall / 2.0, 0.1, tall, deep, deep / 2.0)
	put.call(mid, hole[3] + 0.06, w + 0.3, 0.12, deep + 0.02, deep / 2.0)
	if window:
		put.call(mid, hole[2] - 0.03, w + 0.3, 0.06, 0.2, 0.08)
		put.call(mid, hole[2] + tall / 2.0, 0.04, tall, 0.04, -0.1)
		put.call(mid, hole[2] + tall / 2.0, w, 0.04, 0.04, -0.1)
		for u in [hole[0] + 0.02, hole[1] - 0.02]:
			put.call(u, hole[2] + tall / 2.0, 0.04, tall, 0.05, -0.1)
		for y in [hole[2] + 0.02, hole[3] - 0.02]:
			put.call(mid, y, w, 0.04, 0.05, -0.1)


func _curtains(along_x: bool, at: float, hole: Array, side: float, color: Color) -> void:
	var size := Vector2(0.42, 1.55)
	for u in [hole[0] - 0.08, hole[1] + 0.08]:
		# The grid lies flat, so it is stood up: its z runs down the wall.
		var out := Vector3(0, 0, side) if along_x else Vector3(side, 0, 0)
		var along := Vector3.RIGHT if along_x else Vector3.BACK
		var down := along.cross(out)
		if down.y > 0.0:
			along = -along
			down = -down
		var pos := Vector3(u, hole[3] - 0.6, at) if along_x else Vector3(at, hole[3] - 0.6, u)
		_kit.cloth(size, Vector2i(14, 5), func(x: float, z: float): return 0.10 + sin(x * 55.0) * 0.03 * (1.0 + z * 0.4), Transform3D(Basis(along, out, down), pos), color)
	var mid: float = (hole[0] + hole[1]) / 2.0
	var half: float = (hole[1] - hole[0]) / 2.0 + 0.35
	var a := Vector3(mid - half, hole[3] + 0.18, at + side * 0.1) if along_x else Vector3(at + side * 0.1, hole[3] + 0.18, mid - half)
	var b := Vector3(mid + half, hole[3] + 0.18, at + side * 0.1) if along_x else Vector3(at + side * 0.1, hole[3] + 0.18, mid + half)
	_kit.tube(a, b, 0.014, 0.014, 6, IRON)


# A door that turns on its hinge. `to` = which way it lies when shut, seen from the hinge.
func _door(hinge: Vector3, to: Vector3, wide: float, tall: float, m: Material, color: Color) -> Node3D:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = hinge
	var z := to.cross(Vector3.UP)
	var b := Basis(to, Vector3.UP, z)
	var kit := Kit.new(pivot)
	kit.box(Vector3(wide, tall, 0.05), b * Vector3(wide / 2.0, tall / 2.0, 0), color, Kit.WOOD, b)
	for side in [-1.0, 1.0]:
		for y in [0.55, 1.45]:
			for x in [0.28, 0.72]:
				kit.box(Vector3(wide * 0.32, 0.66, 0.02), b * Vector3(wide * x, y, side * 0.03), color * 0.8, Kit.WOOD, b)
		kit.lathe([[0.0, 0.07], [0.028, 0.06], [0.034, 0.04], [0.012, 0.02], [0.014, 0.0]], Transform3D(Basis(b.x, b.z * side, -b.y * side), b * Vector3(wide - 0.09, 1.02, side * 0.025)), Color(0.45, 0.33, 0.13))
	kit.finish(m, pivot)
	kit.solid(Vector3(wide, tall, 0.08), b * Vector3(wide / 2.0, tall / 2.0, 0), b)
	return pivot


func swing(door: Node3D, degrees: float, seconds: float) -> void:
	var body: StaticBody3D = door.find_children("*", "StaticBody3D", false, false)[0]
	body.get_child(0).set_deferred("disabled", absf(degrees) > 1.0)
	create_tween().tween_property(door, "rotation:y", deg_to_rad(degrees), seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT if seconds > 0.5 else Tween.EASE_IN)


# ── Furniture ────────────────────────────────────────────────────────────────

func _table(at: Vector3, size: Vector3, color: Color) -> void:
	_kit.box(Vector3(size.x, 0.05, size.z), at + Vector3.UP * (size.y - 0.025), color, Kit.WOOD)
	_kit.box(Vector3(size.x - 0.16, 0.1, size.z - 0.16), at + Vector3.UP * (size.y - 0.1), color * 0.8, Kit.WOOD)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var foot := at + Vector3(x * (size.x / 2.0 - 0.09), 0.0, z * (size.z / 2.0 - 0.09))
			_kit.lathe([[0.03, 0.0], [0.04, 0.05], [0.028, 0.12], [0.045, size.y * 0.6], [0.045, size.y - 0.06]], Transform3D(Basis.IDENTITY, foot), color * 0.85, Kit.WOOD, 8)
	_shadow(at, Vector2(size.x + 0.7, size.z + 0.7))
	_kit.solid(size, at + Vector3.UP * size.y / 2.0)


func _chair(at: Vector3, yaw: float, color: Color, seat: float = 0.46) -> void:
	var b := Basis(Vector3.UP, yaw)
	_kit.box(Vector3(0.42, 0.04, 0.42), at + Vector3.UP * seat, color, Kit.WOOD, b)
	for x in [-0.18, 0.18]:
		_kit.tube(at + b * Vector3(x, 0, -0.18), at + b * Vector3(x, seat, -0.18), 0.018, 0.022, 6, color, Kit.WOOD)
		_kit.tube(at + b * Vector3(x, 0, 0.18), at + b * Vector3(x * 0.95, seat + 0.52, 0.22), 0.022, 0.018, 6, color, Kit.WOOD)
		_kit.tube(at + b * Vector3(x, seat * 0.4, -0.18), at + b * Vector3(x, seat * 0.4, 0.18), 0.012, 0.012, 5, color, Kit.WOOD)
	for y in [0.2, 0.34, 0.48]:
		_kit.box(Vector3(0.36, 0.06, 0.018), at + b * Vector3(0, seat + y, 0.2 + y * 0.05), color * 0.9, Kit.WOOD, b)
	_shadow(at, Vector2(0.75, 0.75))
	_kit.solid(Vector3(0.42, seat, 0.42), at + Vector3.UP * seat / 2.0, b)


func _plate(at: Vector3, color: Color) -> void:
	_kit.lathe([[0.0, 0.008], [0.08, 0.008], [0.13, 0.022], [0.128, 0.026], [0.08, 0.014], [0.0, 0.014]], Transform3D(Basis.IDENTITY, at), color, Kit.PLAIN, 18)


func _cup(at: Vector3, color: Color) -> void:
	_kit.lathe([[0.025, 0.0], [0.034, 0.03], [0.036, 0.09], [0.032, 0.09], [0.028, 0.02], [0.0, 0.02]], Transform3D(Basis.IDENTITY, at), color, Kit.PLAIN, 12)


# ── Rooms ────────────────────────────────────────────────────────────────────

func _hall() -> void:
	var m := _room("hall", Vector3(-1.3, 0, -7.5), Vector3(1.3, HIGH, 0), Color(0.07, 0.075, 0.09), [
		[Vector3(0, 1.3, 0.2), 8.0, Color(1.0, 0.75, 0.5), 1.0, "day"],
		[Vector3(-1.02, 1.2, -4.15), 5.5, Color(1.0, 0.5, 0.18), 0.75, "hall"],
		[Vector3(0, 1.4, -7.9), 4.0, Color(1.0, 0.45, 0.15), 0.5, "bed_spill"],
		[Vector3(1.8, 0.4, -6.1), 7.0, Color(1.0, 0.05, 0.02), 2.2, "red"],
	], [[1, 0.1, FRONT_DOOR]])
	_level["bed_spill"] = 0.0
	var paper := Color(0.34, 0.36, 0.27)
	_shell(Vector3(-1.3, 0, -7.5), Vector3(1.3, HIGH, 0), OAK)
	_kit.wall(false, -1.35, 0.1, -7.5, 0.0, HIGH, [[-3.2, -2.2, 0.0, 2.15]], paper, Kit.WALL)
	_kit.wall(false, 1.35, 0.1, -7.5, 0.0, HIGH, [[-2.6, -1.6, 0.0, 2.15], [-6.6, -5.65, 0.0, 2.1]], paper, Kit.WALL)
	_kit.wall(true, 0.05, 0.1, -1.4, 1.4, HIGH, [FRONT_DOOR], paper, Kit.WALL)
	_kit.wall(true, -7.55, 0.1, -1.4, 1.4, HIGH, [[-0.48, 0.48, 0.0, 2.1]], paper, Kit.WALL)
	_frame(false, -1.3, [-3.2, -2.2, 0.0, 2.15], 1.0, false)
	_frame(false, 1.3, [-2.6, -1.6, 0.0, 2.15], -1.0, false)
	_frame(false, 1.3, [-6.6, -5.65, 0.0, 2.1], -1.0, false)
	_frame(true, 0.0, FRONT_DOOR, -1.0, false)
	_frame(true, -7.5, [-0.48, 0.48, 0.0, 2.1], 1.0, false)
	_picture(3, Vector2(1.15, 4.6), Vector3(0, 0.014, -3.6), Vector3.UP, Color(0.5, 0.42, 0.34))

	# The small table with the candle, and the wanted drawing over it.
	_table(Vector3(-1.07, 0, -4.15), Vector3(0.4, 0.8, 0.9), DARK_OAK)
	_candle(Vector3(-1.05, 0.8, -4.42), 0.2, "hall")
	_kit.box(Vector3(0.03, 0.52, 0.66), Vector3(-1.285, 1.52, -4.15), DARK_OAK * 0.8, Kit.WOOD)
	_picture(0, Vector2(0.56, 0.42), Vector3(-1.266, 1.52, -4.15), Vector3.RIGHT, Color(1.0, 0.82, 0.6))

	# Hooks: her coat, the small one, and an empty one.
	_kit.box(Vector3(0.03, 0.1, 1.3), Vector3(1.285, 1.68, -0.85), DARK_OAK, Kit.WOOD)
	for z in [-0.45, -0.85, -1.25]:
		_kit.tube(Vector3(1.28, 1.68, z), Vector3(1.19, 1.71, z), 0.012, 0.01, 6, IRON)
	var flat := func(z: float, top: float) -> Transform3D: return Transform3D(Basis.from_scale(Vector3(0.42, 1, 1)), Vector3(1.2, top, z))
	_kit.lathe([[0.2, -1.0], [0.19, -0.95], [0.15, -0.5], [0.16, -0.16], [0.12, -0.05], [0.03, 0.0]], flat.call(-0.45, 1.7), Color(0.62, 0.13, 0.11), Kit.CLOTH, 14)
	_kit.lathe([[0.14, -0.58], [0.13, -0.55], [0.1, -0.28], [0.115, -0.1], [0.08, -0.03], [0.02, 0.0]], flat.call(-0.85, 1.7), Color(0.36, 0.5, 0.74), Kit.CLOTH, 14)
	for x in [1.06, 1.2]:     # small boots under it
		_kit.lathe([[0.04, 0.0], [0.045, 0.04], [0.035, 0.08], [0.038, 0.17], [0.0, 0.15]], Transform3D(Basis.IDENTITY, Vector3(x, 0, -0.86)), Color(0.1, 0.06, 0.04), Kit.PLAIN, 10)
		_kit.box(Vector3(0.06, 0.05, 0.1), Vector3(x, 0.025, -0.93), Color(0.1, 0.06, 0.04))
	_kit.finish(m)

	front_door = _door(Vector3(-0.55, 0.0, 0.1), Vector3.RIGHT, 1.1, 2.14, m, Color(0.26, 0.13, 0.08))
	bedroom_door = _door(Vector3(-0.48, 0.0, -7.55), Vector3.RIGHT, 0.96, 2.09, m, OAK)
	study_door = _door(Vector3(1.35, 0.0, -6.6), Vector3.BACK, 0.95, 2.09, m, DARK_OAK)


func _dining() -> void:
	var lo := Vector3(-6, 0, -6.5)
	var hi := Vector3(-1.5, HIGH, 0)
	var m := _room("dining", lo, hi, Color(0.075, 0.08, 0.10), [
		[Vector3(-5.7, 1.6, -4.45), 6.5, Color(1.0, 0.7, 0.42), 0.75, "day"],
		[Vector3(-5.7, 1.6, -2.05), 6.5, Color(1.0, 0.7, 0.42), 0.75, "day"],
		[Vector3(-3.9, 1.6, -0.3), 6.0, Color(0.9, 0.75, 0.6), 0.6, "day"],
		[Vector3(-3.7, 1.2, -3.25), 6.0, Color(1.0, 0.5, 0.18), 1.0, "table"],
	], [[0, -6.1, DINING_WEST[0]], [0, -6.1, DINING_WEST[1]], [1, 0.1, DINING_FRONT]])
	var paper := Color(0.46, 0.33, 0.24)
	_shell(lo, hi, OAK * 0.95)
	_kit.wall(false, -6.05, 0.1, -6.5, 0.0, HIGH, DINING_WEST, paper, Kit.WALL)
	_kit.wall(true, 0.05, 0.1, -6.1, -1.4, HIGH, [DINING_FRONT], paper, Kit.WALL)
	_kit.wall(false, -1.45, 0.1, -6.5, 0.0, HIGH, [[-3.2, -2.2, 0.0, 2.15]], paper, Kit.WALL)
	_kit.wall(true, -6.55, 0.1, -6.1, -1.4, HIGH, [], paper, Kit.WALL)
	for w in DINING_WEST:
		_frame(false, -6.0, w, 1.0, true)
		_curtains(false, -6.0, w, 1.0, Color(0.5, 0.42, 0.32))
	_frame(true, 0.0, DINING_FRONT, -1.0, true)
	_curtains(true, 0.0, DINING_FRONT, -1.0, Color(0.5, 0.42, 0.32))
	_frame(false, -1.5, [-3.2, -2.2, 0.0, 2.15], -1.0, false)

	# The table, laid for three.
	var t := Vector3(-3.7, 0, -3.2)
	_table(t, Vector3(1.15, 0.76, 2.1), OAK)
	_kit.box(Vector3(0.5, 0.006, 2.2), t + Vector3.UP * 0.763, LINEN * 0.9, Kit.CLOTH)
	_chair(t + Vector3(-0.82, 0, -0.35), -PI / 2.0, DARK_OAK)
	_chair(t + Vector3(0.78, 0, -0.45), PI / 2.0 + 0.1, DARK_OAK, 0.56)
	_chair(t + Vector3(0.05, 0, 1.42), PI, DARK_OAK)
	_kit.finish(m)
	_chair(t + Vector3(0.05, 0, 1.42), 0.0, DARK_OAK)
	var y := Vector3.UP * 0.77
	for seat in [[Vector3(-0.36, 0, -0.35), CHINA * 0.5], [Vector3(0.36, 0, -0.45), CHINA * 0.5], [Vector3(0.0, 0, 0.8), CHINA]]:
		_plate(t + y + seat[0], seat[1])
		_cup(t + y + seat[0] + Vector3(0.0, 0, -0.22), (seat[1] as Color) * 0.9)
		_kit.box(Vector3(0.015, 0.006, 0.18), t + y + seat[0] + Vector3(0.17, 0, 0), Color(0.4, 0.4, 0.42))
	_kit.lathe([[0.05, 0.0], [0.13, 0.05], [0.16, 0.1], [0.15, 0.1], [0.12, 0.05], [0.0, 0.03]], Transform3D(Basis.IDENTITY, t + y + Vector3(0, 0, -0.75)), Color(0.35, 0.22, 0.13), Kit.WOOD, 16)
	_candle(t + y + Vector3(-0.05, 0, 0.1), 0.22, "table")
	_candle(t + y + Vector3(0.08, 0, 0.25), 0.13, "table")
	_candle(t + y + Vector3(0.07, 0, -0.06), 0.16, "table")

	# The hearth, gone cold.
	var brick := Color(0.34, 0.21, 0.16)
	for x in [-4.85, -3.15]:
		_kit.box(Vector3(0.4, 1.25, 0.5), Vector3(x, 0.625, -6.25), brick, Kit.STONE)
	_kit.box(Vector3(2.1, 0.25, 0.5), Vector3(-4.0, 1.37, -6.25), brick, Kit.STONE)
	_kit.box(Vector3(1.5, HIGH - 1.5, 0.35), Vector3(-4.0, (HIGH + 1.5) / 2.0, -6.32), brick, Kit.STONE)
	_kit.box(Vector3(2.4, 0.08, 0.62), Vector3(-4.0, 1.53, -6.2), DARK_OAK, Kit.WOOD)
	_kit.box(Vector3(1.4, 1.25, 0.04), Vector3(-4.0, 0.62, -6.47), Color(0.02, 0.018, 0.016))
	_kit.box(Vector3(2.1, 0.06, 0.8), Vector3(-4.0, 0.03, -6.05), brick * 0.7, Kit.STONE)
	_kit.cloth(Vector2(1.0, 0.36), Vector2i(12, 5), func(x: float, z: float): return 0.12 - x * x * 0.4 - z * z * 1.5 + 0.02 * sin(x * 31.0 + z * 40.0), Transform3D(Basis.IDENTITY, Vector3(-4.0, 0.05, -6.2)), Color(0.22, 0.21, 0.2))
	for i in 3:
		_kit.tube(Vector3(-4.3 + i * 0.2, 0.14, -6.3), Vector3(-4.1 + i * 0.25, 0.2, -6.05), 0.04, 0.03, 7, Color(0.04, 0.035, 0.03), Kit.WOOD)
	_kit.solid(Vector3(2.3, HIGH, 0.6), Vector3(-4.0, HIGH / 2.0, -6.2))
	for i in 4:
		_cup(Vector3(-4.8 + i * 0.18, 1.57, -6.2), CHINA * (0.5 + 0.1 * i))
	_kit.lathe([[0.1, 0.0], [0.13, 0.1], [0.06, 0.24], [0.07, 0.28], [0.0, 0.27]], Transform3D(Basis.IDENTITY, Vector3(-3.1, 1.57, -6.2)), Color(0.2, 0.26, 0.3), Kit.PLAIN, 14)

	# A dresser with the good plates.
	var d := Vector3(-1.78, 0, -5.3)
	_kit.box(Vector3(0.5, 0.9, 1.4), d + Vector3(0, 0.45, 0), DARK_OAK, Kit.WOOD)
	_kit.box(Vector3(0.1, 1.2, 1.4), d + Vector3(0.2, 1.5, 0), DARK_OAK * 0.8, Kit.WOOD)
	for h in [1.2, 1.55, 1.9]:
		_kit.box(Vector3(0.26, 0.03, 1.4), d + Vector3(0.1, h, 0), DARK_OAK, Kit.WOOD)
		for k in 4:
			_kit.lathe([[0.0, 0.0], [0.08, 0.0], [0.12, 0.02]], Transform3D(Basis(Vector3.BACK, 1.35), d + Vector3(0.12, h + 0.14, -0.48 + k * 0.32)), CHINA * 0.75, Kit.PLAIN, 14)
	for z in [-0.34, 0.34]:
		_kit.box(Vector3(0.02, 0.66, 0.6), d + Vector3(-0.255, 0.42, z), DARK_OAK * 1.25, Kit.WOOD)
	_shadow(d, Vector2(1.0, 1.9))
	_kit.solid(Vector3(0.5, 2.1, 1.4), d + Vector3(0, 1.05, 0))
	_kit.finish(m)


func _child() -> void:
	var lo := Vector3(1.5, 0, -4.7)
	var hi := Vector3(6, HIGH, 0)
	var m := _room("child", lo, hi, Color(0.08, 0.09, 0.12), [
		[Vector3(3.8, 1.6, -0.3), 6.5, Color(1.0, 0.72, 0.45), 0.95, "day"],
		[Vector3(5.7, 1.6, -2.5), 6.0, Color(0.65, 0.75, 0.95), 0.6, "day"],
		[Vector3(4.9, 0.85, -4.2), 4.5, Color(1.0, 0.5, 0.18), 0.6, "child"],
	], [[1, 0.1, CHILD_FRONT]])
	var paper := Color(0.35, 0.42, 0.45)
	_shell(lo, hi, PINE * 0.8)
	_kit.wall(false, 6.05, 0.1, -4.7, 0.0, HIGH, [CHILD_EAST], paper, Kit.WALL)
	_kit.wall(true, 0.05, 0.1, 1.4, 6.1, HIGH, [CHILD_FRONT], paper, Kit.WALL)
	_kit.wall(false, 1.45, 0.1, -4.7, 0.0, HIGH, [[-2.6, -1.6, 0.0, 2.15]], paper, Kit.WALL)
	_kit.wall(true, -4.75, 0.1, 1.4, 6.1, HIGH, [], paper, Kit.WALL)
	_frame(true, 0.0, CHILD_FRONT, -1.0, true)
	_frame(false, 6.0, CHILD_EAST, -1.0, true)
	_curtains(true, 0.0, CHILD_FRONT, -1.0, Color(0.55, 0.5, 0.42))
	_curtains(false, 6.0, CHILD_EAST, -1.0, Color(0.55, 0.5, 0.42))
	_frame(false, 1.5, [-2.6, -1.6, 0.0, 2.15], 1.0, false)

	# Her bed, made.
	var b := Vector3(3.1, 0, -3.95)
	_kit.box(Vector3(1.8, 0.22, 0.9), b + Vector3(0, 0.3, 0), PINE, Kit.WOOD)
	for x in [-0.92, 0.92]:
		_kit.box(Vector3(0.06, 0.95 if x < 0.0 else 0.65, 0.95), b + Vector3(x, 0.47 if x < 0.0 else 0.32, 0), PINE * 0.9, Kit.WOOD)
	_kit.cloth(Vector2(1.8, 1.04), Vector2i(26, 16), func(x: float, z: float):
		var side: float = smoothstep(0.40, 0.50, absf(z))
		var pillow: float = 0.11 * exp(-pow((x + 0.62) / 0.2, 4.0) - pow(z / 0.32, 4.0))
		return 0.53 + pillow - side * 0.22 + 0.006 * sin(x * 23.0 + z * 9.0), Transform3D(Basis.IDENTITY, b), Color(0.42, 0.45, 0.52))
	_kit.cloth(Vector2(1.05, 1.07), Vector2i(16, 18), func(x: float, z: float):
		var side: float = smoothstep(0.40, 0.51, absf(z))
		return 0.555 - side * 0.28 + 0.008 * sin(x * 15.0 + z * 21.0), Transform3D(Basis.IDENTITY, b + Vector3(0.36, 0, 0)), Color(0.48, 0.16, 0.13))
	_shadow(b, Vector2(2.5, 1.7))
	_kit.solid(Vector3(1.9, 0.6, 1.0), b + Vector3(0, 0.3, 0))

	# A stool with a candle beside it.
	_kit.lathe([[0.19, 0.40], [0.2, 0.42], [0.2, 0.46], [0.0, 0.46]], Transform3D(Basis.IDENTITY, Vector3(4.9, 0, -4.3)), PINE, Kit.WOOD, 16)
	for i in 3:
		var a := TAU * i / 3.0
		_kit.tube(Vector3(4.9 + cos(a) * 0.17, 0, -4.3 + sin(a) * 0.17), Vector3(4.9 + cos(a) * 0.1, 0.42, -4.3 + sin(a) * 0.1), 0.016, 0.02, 6, PINE * 0.8, Kit.WOOD)
	_candle(Vector3(4.9, 0.46, -4.3), 0.15, "child")
	_shadow(Vector3(4.9, 0, -4.3), Vector2(0.8, 0.8))
	_kit.solid(Vector3(0.4, 0.46, 0.4), Vector3(4.9, 0.23, -4.3))

	# The rocking horse.
	var h := Transform3D(Basis(Vector3.UP, -2.3), Vector3(4.9, 0.0, -1.2))
	var horse := Color(0.55, 0.42, 0.27)
	for z in [-0.14, 0.14]:
		for i in 8:
			var a := -0.75 + i * 0.1875
			_kit.tube(h * Vector3(sin(a) * 0.7, 0.72 - cos(a) * 0.7, z), h * Vector3(sin(a + 0.1875) * 0.7, 0.72 - cos(a + 0.1875) * 0.7, z), 0.02, 0.02, 6, Color(0.38, 0.08, 0.06), Kit.WOOD)
		for x in [-0.24, 0.22]:
			_kit.tube(h * Vector3(x * 1.35, 0.1, z), h * Vector3(x, 0.5, z * 0.55), 0.02, 0.035, 7, horse, Kit.WOOD)
	_kit.tube(h * Vector3(-0.32, 0.56, 0), h * Vector3(0.3, 0.58, 0), 0.115, 0.125, 12, horse, Kit.WOOD)
	_kit.lathe([[0.0, -0.06], [0.08, -0.045], [0.115, 0.0]], h * Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(-0.32, 0.56, 0)), horse, Kit.WOOD, 12)
	_kit.tube(h * Vector3(0.24, 0.6, 0), h * Vector3(0.44, 0.92, 0), 0.1, 0.06, 10, horse, Kit.WOOD)
	_kit.tube(h * Vector3(0.39, 0.93, 0), h * Vector3(0.62, 0.82, 0), 0.062, 0.038, 10, horse, Kit.WOOD)
	_kit.tube(h * Vector3(0.42, 0.86, -0.17), h * Vector3(0.42, 0.86, 0.17), 0.013, 0.013, 6, Color(0.38, 0.08, 0.06))
	for i in 5:
		_kit.box(Vector3(0.05, 0.12, 0.03), h * Vector3(0.18 + i * 0.05, 0.72 + i * 0.065, 0), Color(0.09, 0.06, 0.04), Kit.CLOTH, h.basis)
	_kit.tube(h * Vector3(-0.36, 0.62, 0), h * Vector3(-0.5, 0.32, 0), 0.03, 0.012, 6, Color(0.09, 0.06, 0.04), Kit.CLOTH)
	_shadow(h.origin, Vector2(1.5, 1.2))
	_kit.solid(Vector3(0.9, 0.9, 0.4), h.origin + Vector3.UP * 0.45, h.basis)

	# The wooden soldier on the window sill.
	var s := Vector3(5.95, 0.98, -2.75)
	_kit.tube(s, s + Vector3.UP * 0.1, 0.02, 0.022, 8, Color(0.08, 0.08, 0.1))
	_kit.tube(s + Vector3.UP * 0.1, s + Vector3.UP * 0.2, 0.028, 0.034, 8, Color(0.45, 0.05, 0.04))
	_kit.tube(s + Vector3.UP * 0.2, s + Vector3.UP * 0.25, 0.02, 0.022, 8, Color(0.75, 0.55, 0.4))
	_kit.tube(s + Vector3.UP * 0.25, s + Vector3.UP * 0.32, 0.025, 0.02, 8, Color(0.05, 0.05, 0.06))

	_kit.finish(m)
	_picture(1, Vector2(0.62, 0.46), Vector3(3.05, 1.5, -4.69), Vector3.BACK, Color(0.66, 0.58, 0.48), 0.04)
	_picture(2, Vector2(0.16, 1.15), Vector3(1.551, 0.92, -2.69), Vector3.RIGHT, Color(0.62, 0.52, 0.42))
	_picture(3, Vector2(1.7, 1.2), Vector3(3.6, 0.014, -2.2), Vector3.UP, Color(0.6, 0.56, 0.5))


func _bedroom() -> void:
	var lo := Vector3(-3.2, 0, -12)
	var hi := Vector3(3.2, HIGH, -7.7)
	var m := _room("bedroom", lo, hi, Color(0.035, 0.036, 0.045), [
		[Vector3(0, 1.9, -11.7), 5.5, Color(0.6, 0.66, 0.8), 0.7, "day"],
		[Vector3(-1.75, 0.95, -11.4), 5.5, Color(1.0, 0.5, 0.18), 0.85, "bed"],
		[Vector3(1.75, 0.95, -11.4), 5.5, Color(1.0, 0.5, 0.18), 0.85, "bed"],
		[Vector3(0, 0.35, -8.9), 3.5, Color(1.0, 0.45, 0.15), 0.35, "bed"],
		[Vector3(0, 1.6, -11.9), 7.0, Color(1.0, 0.04, 0.02), 1.5, "red"],
	], [])
	var paper := Color(0.36, 0.28, 0.27)
	_shell(lo, hi, OAK * 0.8)
	_kit.wall(false, -3.25, 0.1, -12.0, -7.7, HIGH, [], paper, Kit.WALL)
	_kit.wall(false, 3.25, 0.1, -12.0, -7.7, HIGH, [], paper, Kit.WALL)
	_kit.wall(true, -12.05, 0.1, -3.3, 3.3, HIGH, [BED_WINDOW], paper, Kit.WALL)
	_kit.wall(true, -7.65, 0.1, -3.3, 3.3, HIGH, [[-0.48, 0.48, 0.0, 2.1]], paper, Kit.WALL)
	_frame(true, -12.0, BED_WINDOW, 1.0, true)
	_frame(true, -7.7, [-0.48, 0.48, 0.0, 2.1], -1.0, false)

	# The bed. Somebody has covered them.
	var b := Vector3(0, 0, -10.85)
	_kit.box(Vector3(1.9, 0.3, 2.1), b + Vector3(0, 0.35, 0), DARK_OAK, Kit.WOOD)
	_kit.box(Vector3(2.0, 1.25, 0.08), b + Vector3(0, 0.62, -1.08), DARK_OAK, Kit.WOOD)
	_kit.box(Vector3(2.0, 0.7, 0.08), b + Vector3(0, 0.35, 1.08), DARK_OAK, Kit.WOOD)
	for x in [-0.98, 0.98]:
		for z in [-1.08, 1.08]:
			_kit.lathe([[0.05, 0.0], [0.05, 0.75], [0.065, 0.8], [0.04, 0.86], [0.06, 0.95], [0.0, 1.0]] if z > 0.0 else [[0.05, 0.0], [0.05, 1.3], [0.065, 1.35], [0.04, 1.41], [0.06, 1.5], [0.0, 1.55]], Transform3D(Basis.IDENTITY, b + Vector3(x, 0, z)), DARK_OAK, Kit.WOOD, 10)
	_kit.cloth(Vector2(2.14, 2.02), Vector2i(64, 60), _covered, Transform3D(Basis.IDENTITY, b), LINEN)
	_shadow(b, Vector2(3.2, 3.2))
	_kit.solid(Vector3(2.05, 1.0, 2.25), b + Vector3(0, 0.5, 0))

	for x in [-1.75, 1.75]:
		_table(Vector3(x, 0, -11.6), Vector3(0.5, 0.62, 0.5), DARK_OAK)
		_candle(Vector3(x - 0.08, 0.62, -11.55), 0.2, "bed")
		_candle(Vector3(x + 0.1, 0.62, -11.5), 0.12, "bed")
	for i in 7:                # and on the floor, where people knelt
		var a := lerpf(-1.3, 1.3, i / 6.0)
		_candle(Vector3(sin(a) * 1.75, 0.0, -10.0 + cos(a) * 1.0), 0.09 + 0.05 * (i % 3), "bed")
	_chair(Vector3(-2.5, 0, -9.0), -2.1, DARK_OAK)
	_kit.box(Vector3(0.6, 2.0, 1.3), Vector3(2.85, 1.0, -9.2), DARK_OAK, Kit.WOOD)
	for z in [-9.52, -8.88]:
		_kit.box(Vector3(0.03, 1.7, 0.58), Vector3(2.54, 1.02, z), DARK_OAK * 1.3, Kit.WOOD)
	_shadow(Vector3(2.8, 0, -9.2), Vector2(1.2, 1.9))
	_kit.solid(Vector3(0.6, 2.0, 1.3), Vector3(2.85, 1.0, -9.2))
	_kit.finish(m)


# The height of the sheet over the bed: a woman, and a child close beside her.
func _covered(x: float, z: float) -> float:
	var body := func(cx: float, head: float, long: float, big: float) -> float:
		var s := (z - head) / long                       # 0 = crown, 1 = soles
		var u := (x - cx) / big
		var h := 0.0
		h = maxf(h, 0.215 * _dome(Vector2(u / 0.115, (s - 0.065) / 0.075)))
		h = maxf(h, 0.20 * _dome(Vector2(u / 0.235, (s - 0.30) / 0.19)))
		h = maxf(h, 0.185 * _dome(Vector2(u / 0.21, (s - 0.50) / 0.13)))
		h = maxf(h, 0.13 * _dome(Vector2((absf(u) - 0.085) / 0.09, (s - 0.72) / 0.26)))
		h = maxf(h, 0.17 * _dome(Vector2((absf(u) - 0.07) / 0.075, (s - 0.95) / 0.07)))
		return h * big
	var h := maxf(body.call(-0.36, -0.92, 1.72, 1.0), body.call(0.34, -0.86, 1.18, 0.78))
	h = maxf(h, 0.05 * exp(-pow((x + 0.02) / 0.22, 2.0)) * smoothstep(0.8, 0.2, absf(z + 0.1)))     # the cloth spans the gap
	h += 0.007 * sin(x * 19.0 + sin(z * 5.0) * 2.0) * smoothstep(1.0, 0.0, h * 3.0)
	h += 0.004 * sin(z * 31.0 + x * 13.0)
	var over := smoothstep(0.93, 1.06, absf(x))
	return 0.56 + h - over * (0.34 + 0.03 * sin(z * 17.0))


func _dome(p: Vector2) -> float:
	return pow(maxf(1.0 - p.length_squared(), 0.0), 0.42)


# Behind the study door there is no study.
func _stairs() -> void:
	var m := _room("stairs", Vector3(-100, -100, -7.1), Vector3(100, 100, -5.15), Color(0.02, 0.012, 0.012), [
		[Vector3(1.9, 1.6, -6.1), 3.5, Color(1.0, 0.5, 0.3), 0.15, "day"],
		[Vector3(13.2, -6.6, -6.1), 19.0, Color(1.0, 0.07, 0.03), 60.0, "red"],
		[Vector3(5.6, -1.0, -6.1), 8.0, Color(1.0, 0.08, 0.03), 3.5, "red"],
	], [])
	var stone := Color(0.30, 0.27, 0.26)
	var mid := -6.12
	_kit.box(Vector3(1.0, 0.1, 1.95), Vector3(1.9, -0.05, mid), stone, Kit.STONE)
	for i in 42:
		var x := 2.4 + i * 0.3 + 0.15
		var y := -0.21 * (i + 1)
		_kit.box(Vector3(0.31, 1.2, 1.95), Vector3(x, y - 0.6, mid), stone * 0.9, Kit.STONE)
		_kit.box(Vector3(0.31, 0.5, 1.95), Vector3(x, y + 2.95, mid), stone * 0.6, Kit.STONE)
		for z in [-7.15, -5.1]:
			_kit.box(Vector3(0.31, 4.0, 0.1), Vector3(x, y + 1.2, z), stone, Kit.STONE)
	_kit.box(Vector3(1.0, 0.1, 1.95), Vector3(1.9, 2.75, mid), stone * 0.6, Kit.STONE)
	for z in [-7.15, -5.1]:
		_kit.box(Vector3(1.0, 2.8, 0.1), Vector3(1.9, 1.35, z), stone, Kit.STONE)
	_kit.box(Vector3(0.2, 5.0, 2.2), Vector3(15.0, -7.4, mid), Color(1.0, 0.5, 0.4))      # only the glow, no room
	_kit.finish(m)
	var slope := atan2(0.21, 0.3)
	var long := 42 * 0.3 / cos(slope)
	_kit.solid(Vector3(long, 0.2, 2.2), Vector3(2.4 + 6.3, -4.41 - 0.1, mid), Basis(Vector3.BACK, -slope))
	for z in [-7.2, -5.05]:
		_kit.solid(Vector3(14.0, 14.0, 0.2), Vector3(8.4, -4.2, z))


# ── The watchers ─────────────────────────────────────────────────────────────

func _eyes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var places: Array = []
	# [origin, along, length, facing, low, high]
	for w in [
		[Vector3(-3.19, 0, -11.8), Vector3.BACK, 3.9, Vector3.RIGHT, 1.05, 2.5, 13],
		[Vector3(3.19, 0, -11.8), Vector3.BACK, 1.7, Vector3.LEFT, 1.05, 2.5, 6],
		[Vector3(-3.0, 0, -11.99), Vector3.RIGHT, 1.8, Vector3.BACK, 1.5, 2.5, 6],
		[Vector3(1.2, 0, -11.99), Vector3.RIGHT, 1.8, Vector3.BACK, 1.5, 2.5, 6],
		[Vector3(-3.0, 0, -7.71), Vector3.RIGHT, 2.2, Vector3.FORWARD, 1.0, 2.5, 8],
		[Vector3(0.8, 0, -7.71), Vector3.RIGHT, 2.2, Vector3.FORWARD, 1.0, 2.5, 8],
		[Vector3(-1.29, 0, -7.3), Vector3.BACK, 2.4, Vector3.RIGHT, 1.05, 2.4, 10],
		[Vector3(-1.29, 0, -2.0), Vector3.BACK, 1.8, Vector3.RIGHT, 1.05, 2.4, 7],
		[Vector3(1.29, 0, -5.3), Vector3.BACK, 2.4, Vector3.LEFT, 1.05, 2.4, 9],
	]:
		var taken: Array = []
		for i in int(w[6]) * 6:
			if taken.size() >= w[6]:
				break
			var size := rng.randf_range(0.2, 0.46)
			var p := Vector2(rng.randf() * w[2], rng.randf_range(w[4] + size * 0.3, w[5] - size * 0.3))
			if taken.any(func(q): return Vector2(q.x - p.x, (q.y - p.y) * 1.5).length() < (q.z + size) * 0.52):
				continue
			taken.append(Vector3(p.x, p.y, size))
			var out: Vector3 = w[3]
			var b := Basis(Vector3.UP.cross(out), Vector3.UP, out) * Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3))
			places.append(Transform3D(b.scaled_local(Vector3(size, size * 0.6, 1.0)), w[0] + w[1] * p.x + Vector3.UP * p.y))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	_wall_eyes = Looks.make(Looks.WALL_EYE)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _wall_eyes
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func open_eyes(seconds: float) -> void:
	create_tween().tween_method(func(x: float): _wall_eyes.set_shader_parameter("open", x), 0.0, 1.0, seconds)


# ── What you can bump into ───────────────────────────────────────────────────

func _colliders() -> void:
	# Floors. The stairs leave a hole.
	_kit.solid(Vector3(8.6, 0.4, 13.0), Vector3(-1.9, -0.2, -6.0))             # x -6.2 .. 2.4
	_kit.solid(Vector3(3.8, 0.4, 5.2), Vector3(4.3, -0.2, -2.5))                # under her room
	_kit.solid(Vector3(3.8, 0.4, 5.1), Vector3(4.3, -0.2, -9.75))
	var wall := func(along_x: bool, at: float, a: float, b: float, doors: Array):
		var x := a
		for d in doors + [[b, b, 0.0, 0.0]]:
			if d[0] - x > 0.01:
				var mid: float = (x + d[0]) / 2.0
				_kit.solid(Vector3(d[0] - x, 3.0, 0.2) if along_x else Vector3(0.2, 3.0, d[0] - x), Vector3(mid, 1.5, at) if along_x else Vector3(at, 1.5, mid))
			x = d[1]
	wall.call(true, 0.1, -6.2, 6.2, [FRONT_DOOR])
	wall.call(false, -6.1, -12.2, 0.2, [])
	wall.call(false, 6.1, -4.8, 0.2, [])
	wall.call(false, 6.1, -12.2, -7.3, [])
	wall.call(false, -1.4, -7.6, 0.0, [[-3.2, -2.2]])
	wall.call(false, 1.4, -7.6, 0.0, [[-6.6, -5.65], [-2.6, -1.6]])
	wall.call(true, -6.6, -6.2, -1.4, [])
	wall.call(true, -4.8, 1.4, 6.2, [])
	wall.call(true, -7.6, -3.3, 3.3, [[-0.48, 0.48]])
	wall.call(true, -12.1, -3.3, 3.3, [])
	wall.call(false, -3.3, -12.2, -7.6, [])
	wall.call(false, 3.3, -12.2, -7.6, [])
