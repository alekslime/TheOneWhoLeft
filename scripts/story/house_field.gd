extends Node3D
# Outside the House: the field you walk home through, the house's own walls and roof, the trees.

const Kit := preload("res://scripts/story/kit.gd")
const Looks := preload("res://scripts/story/house_looks.gd")
const Rooms := preload("res://scripts/story/house_rooms.gd")

const LIME := Color(0.62, 0.57, 0.48)
const TIMBER := Color(0.17, 0.11, 0.07)
const EAVES := 2.95
const RIDGE := 6.6

var _rng := RandomNumberGenerator.new()
var _kit: Kit
var _all: Array = []                 # every material that withers
var _swing: Node3D
var _spine: Array = []               # the trunk of the last tree
var _time: float = 0.0


func build(sky: ShaderMaterial) -> void:
	_rng.seed = 4
	_kit = Kit.new(self)
	_all.append(sky)
	var m := _own(Looks.OUTSIDE)
	_ground()
	_shell()
	_kit.finish(m)
	_fences()
	_kit.finish(m)
	_swing_tree(m)
	_woods(m)
	_meadow()


func set_wither(x: float) -> void:
	for m in _all:
		m.set_shader_parameter("wither", x)


func _own(code: String) -> ShaderMaterial:
	var m := Looks.make(code)
	_all.append(m)
	return m


func _process(delta: float) -> void:
	_time += delta
	_swing.rotation.z = sin(_time * 1.25) * 0.10


static func path_x(z: float) -> float:
	return sin(z * 0.16) * 1.6 * smoothstep(4.0, 14.0, z)


# ── Ground ───────────────────────────────────────────────────────────────────

func _ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(260, 260)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = _own(Looks.GROUND)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_kit.solid(Vector3(60, 0.4, 60), Vector3(0, -0.2, 30.2))
	# You can't wander off.
	for x in [-13.0, 13.0]:
		_kit.solid(Vector3(0.4, 6, 60), Vector3(x, 3, 29))
	_kit.solid(Vector3(40, 6, 0.4), Vector3(0, 3, 44))
	for x in [-9.7, 9.7]:
		_kit.solid(Vector3(7.0, 6, 0.4), Vector3(x, 3, 0.6))


# ── The house from outside ───────────────────────────────────────────────────

func _shell() -> void:
	var lime := func(along_x: bool, at: float, a: float, b: float, holes: Array): _kit.wall(along_x, at, 0.1, a, b, EAVES, holes, LIME, Kit.WALL)
	lime.call(true, 0.15, -6.2, 6.2, [Rooms.DINING_FRONT, Rooms.FRONT_DOOR, Rooms.CHILD_FRONT])
	lime.call(true, -12.15, -6.2, 6.2, [Rooms.BED_WINDOW])
	lime.call(false, -6.15, -12.2, 0.2, Rooms.DINING_WEST)
	lime.call(false, 6.15, -12.2, 0.2, [Rooms.CHILD_EAST])
	for x in [-3.4, 3.4]:
		_kit.box(Vector3(5.7, 0.42, 0.12), Vector3(x, 0.21, 0.23), Color(0.32, 0.30, 0.27), Kit.STONE)

	# Timber on the front and in the gable.
	var beam := func(a: Vector3, b: Vector3):
		var d := b - a
		_kit.box(Vector3(d.length(), 0.16, 0.07), (a + b) / 2.0, TIMBER, Kit.WOOD, Basis(Vector3.BACK, atan2(d.y, d.x)))
	for x in [-6.1, -2.5, -0.95, 0.95, 2.5, 6.1]:
		beam.call(Vector3(x, 0.4, 0.22), Vector3(x, EAVES, 0.22))
	beam.call(Vector3(-6.2, EAVES, 0.24), Vector3(6.2, EAVES, 0.24))
	for side in [-1.0, 1.0]:
		beam.call(Vector3(side * 5.9, 0.5, 0.22), Vector3(side * 4.9, EAVES, 0.22))
		for w in [Rooms.DINING_FRONT, Rooms.CHILD_FRONT]:
			for u in [w[0] - 0.06, w[1] + 0.06]:
				_kit.box(Vector3(0.12, w[3] - w[2] + 0.24, 0.08), Vector3(u, (w[2] + w[3]) / 2.0, 0.23), TIMBER, Kit.WOOD)
			_kit.box(Vector3(w[1] - w[0] + 0.36, 0.1, 0.2), Vector3((w[0] + w[1]) / 2.0, w[2] - 0.06, 0.28), TIMBER, Kit.WOOD)
			_kit.box(Vector3(w[1] - w[0] + 0.3, 0.12, 0.09), Vector3((w[0] + w[1]) / 2.0, w[3] + 0.07, 0.23), TIMBER, Kit.WOOD)
	for x in [-0.63, 0.63]:
		_kit.box(Vector3(0.15, 2.3, 0.12), Vector3(x, 1.15, 0.24), TIMBER, Kit.WOOD)
	_kit.box(Vector3(1.6, 0.16, 0.14), Vector3(0, 2.25, 0.24), TIMBER, Kit.WOOD)
	_kit.box(Vector3(1.5, 0.03, 0.9), Vector3(0, 0.012, 0.65), Color(0.36, 0.34, 0.31), Kit.STONE)

	# Gables: whitewashed slices, front and back.
	for z in [0.15, -12.15]:
		for i in 24:
			var x := -6.2 + (i + 0.5) * 12.4 / 24.0
			var top := (RIDGE - EAVES) * (1.0 - absf(x) / 6.2)
			_kit.box(Vector3(12.4 / 24.0, top, 0.1), Vector3(x, EAVES + top / 2.0, z), LIME, Kit.WALL)
	beam.call(Vector3(0, EAVES, 0.24), Vector3(0, RIDGE - 0.2, 0.24))
	beam.call(Vector3(-3.1, 4.7, 0.24), Vector3(3.1, 4.7, 0.24))
	for side in [-1.0, 1.0]:
		beam.call(Vector3(side * 3.0, EAVES, 0.23), Vector3(side * 0.2, 4.65, 0.23))
	_kit.box(Vector3(0.9, 0.9, 0.06), Vector3(0.0, 5.35, 0.22), Color(0.02, 0.02, 0.02))
	for s in [Vector3(0.06, 0.9, 0.08), Vector3(0.9, 0.06, 0.08)]:
		_kit.box(s, Vector3(0.0, 5.35, 0.25), TIMBER, Kit.WOOD)

	# Roof.
	var run := Vector2(6.75, RIDGE - EAVES + 0.35)
	var pitch := atan2(RIDGE - EAVES, 6.2)
	for side in [-1.0, 1.0]:
		var turn := Basis(Vector3.BACK, -side * pitch)
		var mid := Vector3(side * 3.32, EAVES + (RIDGE - EAVES) * (1.0 - 3.32 / 6.2) + 0.1, -6.0)
		_kit.box(Vector3(run.length() + 0.1, 0.16, 13.6), mid, Color(0.25, 0.13, 0.095), Kit.TILES, turn)
		_kit.box(Vector3(run.length() + 0.1, 0.22, 0.1), Vector3(mid.x, mid.y - 0.06, 0.82), TIMBER, Kit.WOOD, turn)
	_kit.box(Vector3(0.32, 0.16, 13.7), Vector3(0, RIDGE + 0.14, -6.0), Color(0.2, 0.1, 0.08), Kit.TILES)
	_kit.box(Vector3(0.95, 2.6, 0.95), Vector3(-4.0, 5.6, -6.3), Color(0.33, 0.24, 0.2), Kit.STONE)
	_kit.box(Vector3(1.1, 0.16, 1.1), Vector3(-4.0, 6.9, -6.3), Color(0.26, 0.2, 0.17), Kit.STONE)

	# A bench, a bucket, and a small garden that nobody has kept.
	_kit.box(Vector3(1.6, 0.05, 0.4), Vector3(1.95, 0.46, 0.62), TIMBER * 1.7, Kit.WOOD)
	for x in [1.3, 2.6]:
		_kit.box(Vector3(0.07, 0.46, 0.36), Vector3(x, 0.23, 0.62), TIMBER * 1.5, Kit.WOOD)
	_kit.solid(Vector3(1.6, 0.5, 0.4), Vector3(1.95, 0.25, 0.62))
	_kit.lathe([[0.13, 0.0], [0.17, 0.3], [0.155, 0.3], [0.12, 0.05], [0.0, 0.05]], Transform3D(Basis.IDENTITY, Vector3(-1.5, 0, 0.75)), TIMBER * 2.0, Kit.WOOD, 14)


func _fences() -> void:
	var rail := TIMBER * 2.1
	for side in [-1.0, 1.0]:
		var last := Vector3.INF
		for i in 13:
			var z := 5.0 + i * 2.6
			var at := Vector3(path_x(z) + side * (1.9 + 0.25 * _rng.randf()), 0, z)
			if _rng.randf() < 0.14:
				last = Vector3.INF         # a gap
				continue
			var lean := Vector3(_rng.randf_range(-0.08, 0.08), 0, _rng.randf_range(-0.08, 0.08))
			_kit.tube(at, at + Vector3.UP * 1.0 + lean, 0.055, 0.045, 6, rail, Kit.WOOD)
			if last != Vector3.INF:
				for y in [0.42, 0.82]:
					_kit.tube(last + Vector3.UP * (y + _rng.randf_range(-0.05, 0.05)), at + Vector3.UP * y, 0.03, 0.028, 5, rail, Kit.WOOD)
			last = at

	# The letter box at the end of the garden.
	var b := Vector3(path_x(9.0) + 1.35, 0, 9.0)
	_kit.tube(b, b + Vector3.UP * 1.1, 0.05, 0.045, 7, rail, Kit.WOOD)
	_kit.box(Vector3(0.34, 0.26, 0.46), b + Vector3.UP * 1.2, Color(0.3, 0.07, 0.05), Kit.WOOD, Basis(Vector3.UP, 0.35))
	_kit.box(Vector3(0.4, 0.03, 0.52), b + Vector3.UP * 1.345, Color(0.2, 0.05, 0.04), Kit.WOOD, Basis(Vector3.UP, 0.35))
	for i in 5:                        # it is full
		_kit.box(Vector3(0.2, 0.012, 0.3), b + Basis(Vector3.UP, 0.35) * Vector3(0.0, 1.12 + i * 0.03, 0.14 + 0.03 * (i % 3)), Color(0.78, 0.74, 0.64), Kit.PLAIN, Basis(Vector3.UP, 0.35 + 0.12 * ((i * 7) % 3 - 1)))
	for i in 4:
		_kit.box(Vector3(0.22, 0.008, 0.15), b + Vector3(0.15 - i * 0.16, 0.03, 0.4 + 0.2 * sin(i * 2.0)), Color(0.7, 0.66, 0.56), Kit.PLAIN, Basis(Vector3.UP, i * 1.3))
	_kit.solid(Vector3(0.3, 1.4, 0.3), b + Vector3.UP * 0.7)


func mailbox_at() -> Vector3:
	return Vector3(path_x(9.0) + 1.35, 1.2, 9.0)


func swing_at() -> Vector3:
	return Vector3(-5.2, 0.85, 8.2)


# ── Trees ────────────────────────────────────────────────────────────────────

func _branch(from: Vector3, dir: Vector3, long: float, thick: float, level: int, tips: Array) -> void:
	var at := from
	var d := dir
	var pieces := 3 if level < 2 else 2
	for i in pieces:
		d = (d + Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.04, 0.2), _rng.randf_range(-0.2, 0.2))).normalized()
		var next := at + d * long / pieces
		var a := thick * (1.0 - 0.55 * i / pieces)
		_kit.tube(at, next, a, thick * (1.0 - 0.55 * (i + 1) / pieces), 7 if level == 0 else (5 if level == 1 else 3), Color(0.19, 0.14, 0.10), Kit.WOOD)
		at = next
		if level == 0:
			_spine.append(at)
		if level < 3 and (i > 0 or level > 0):
			for k in (3 if level == 0 else 2):
				var turn := Basis(d, _rng.randf() * TAU) * d.cross(Vector3(0.3, 0.1, 1)).normalized()
				_branch(at, (d * 0.55 + turn * 0.85 + Vector3.UP * 0.12).normalized(), long * _rng.randf_range(0.42, 0.6), thick * 0.42, level + 1, tips)
	if level >= 2:
		tips.append(at)


# A tree and its leaves as two meshes.
func _tree(high: float, thick: float) -> Array:
	var tips: Array = []
	_spine.clear()
	_branch(Vector3(0, -0.1, 0), Vector3.UP, high, thick, 0, tips)
	var wood := _kit.finish_mesh()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3.UP * high * 0.95
	for i in tips.size():
		if i % 2 == 1:
			continue
		var b := Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0))
		var size := _rng.randf_range(0.55, 0.95) * high * 0.19
		var n: Vector3 = (tips[i] - mid + Vector3.UP * high * 0.15).normalized()
		var id := _rng.randf()
		for turn in 2:
			var x := b.x if turn == 0 else b.z
			for c in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
				st.set_color(Color(id, 0, 0))
				st.set_uv(Vector2(c[0], c[1]) * 0.5 + Vector2(0.5, 0.5))
				st.set_normal(n)
				st.add_vertex(tips[i] + (x * c[0] + b.y * c[1]) * size)
	return [wood, st.commit()]


func _scatter(mesh: Mesh, m: Material, places: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _woods(bark: Material) -> void:
	var leaves := _own(Looks.LEAVES)
	for kind in 3:
		var tree := _tree(6.0 + kind * 1.2, 0.26 + kind * 0.04)
		var places: Array = []
		for i in 900:
			if places.size() >= 40:
				break
			var p := Vector2(_rng.randf_range(-58, 58), _rng.randf_range(-58, 62))
			var clear := 11.0 + 5.0 * _rng.randf()
			if absf(p.x) < clear and p.y > -19.0 and p.y < 52.0:
				continue
			if p.length() > 66.0:
				continue
			# Keep the evening sun free to reach the house.
			var to_sun := Vector2(Looks.SUN.x, Looks.SUN.z).normalized()
			var along := (p - Vector2(0, -2)).dot(to_sun)
			if along > 0.0 and absf((p - Vector2(0, -2)).cross(to_sun)) < 7.0 and along < 34.0:
				continue
			if places.any(func(t): return Vector2(t.origin.x, t.origin.z).distance_to(p) < 3.6):
				continue
			var s := _rng.randf_range(0.8, 1.35)
			places.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.9, 1.2), s)), Vector3(p.x, 0, p.y)))
		_scatter(tree[0], bark, places)
		_scatter(tree[1], leaves, places)


# The old tree beside the house, with the swing you made.
func _swing_tree(m: Material) -> void:
	var tree := _tree(6.4, 0.42)
	var at := Transform3D(Basis.IDENTITY, Vector3(-7.6, 0, 8.2))
	_scatter(tree[0], m, [at])
	_scatter(tree[1], _own(Looks.LEAVES), [at])
	var crotch: Vector3 = at * (_spine[0] as Vector3)      # the swing's limb grows out of the first bend
	_kit.tube(crotch, Vector3(-5.2, 3.35, 8.2), 0.19, 0.11, 8, Color(0.19, 0.14, 0.1), Kit.WOOD)
	_kit.tube(Vector3(-5.2, 3.35, 8.2), Vector3(-3.7, 3.9, 8.4), 0.11, 0.04, 8, Color(0.19, 0.14, 0.1), Kit.WOOD)
	_kit.finish(m)
	_kit.solid(Vector3(0.8, 4, 0.8), Vector3(-7.6, 2, 8.2))
	_swing = Node3D.new()
	add_child(_swing)
	_swing.position = Vector3(-5.2, 3.3, 8.2)
	var kit := Kit.new(_swing)
	var rope := Color(0.4, 0.33, 0.22)
	kit.tube(Vector3(0, 0, -0.24), Vector3(0, -2.65, -0.24), 0.022, 0.022, 5, rope)
	kit.tube(Vector3(0, 0, 0.24), Vector3(0, -1.5, 0.24), 0.022, 0.022, 5, rope)      # this one has snapped
	kit.tube(Vector3(0, -1.5, 0.24), Vector3(0.06, -1.78, 0.3), 0.022, 0.008, 5, rope)
	kit.box(Vector3(0.24, 0.035, 0.66), Vector3(0.0, -2.82, -0.02), TIMBER * 2.2, Kit.WOOD, Basis(Vector3.RIGHT, 0.62))
	kit.finish(m, _swing)


# ── Grass and poppies ────────────────────────────────────────────────────────

func _meadow() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := TAU * i / 7.0 + _rng.randf()
		var foot := Vector3(cos(a * 2.3), 0, sin(a * 1.7)) * 0.13
		var side := Vector3(cos(a), 0, sin(a)) * 0.022
		var tip := foot + Vector3(_rng.randf_range(-0.16, 0.16), _rng.randf_range(0.3, 0.55), _rng.randf_range(-0.16, 0.16))
		for v in [[foot - side, 0.0], [foot + side, 0.0], [tip, 1.0]]:
			st.set_color(Color(0, 0, 0, v[1]))
			st.add_vertex(v[0])
	var tuft := st.commit()

	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var side := Vector3(0.006, 0, 0) if k == 0 else Vector3(0, 0, 0.006)
		for v in [-side, side, Vector3(0, 0.5, 0)]:
			st.set_color(Color(0.08, 0.16, 0.03, v.y * 2.0))
			st.add_vertex(v)
	for i in 5:
		var a := TAU * i / 5.0
		var out := Vector3(cos(a), 0.8, sin(a)) * 0.05
		var side := Vector3(-sin(a), 0, cos(a)) * 0.04
		for v in [[Vector3(0, 0.49, 0), 0.75], [Vector3(0, 0.50, 0) + out + side, 1.0], [Vector3(0, 0.50, 0) + out - side, 1.0]]:
			st.set_color(Color(v[1], 0.03, 0.015, 1.0))
			st.add_vertex(v[0])
	var poppy := st.commit()

	var blades: Array = []
	for i in 9000:
		# Thick beside the path, thinner far off.
		var z := _rng.randf_range(0.5, 50.0)
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var x := path_x(z) + side * (0.95 + pow(_rng.randf(), 1.5) * 21.0)
		if z < 1.2 and absf(x) < 3.4:
			continue
		blades.append(_stalk(x, z, 0.75, 1.5))
	for i in 900:
		blades.append(_stalk(_rng.randf_range(-13, 13), _rng.randf_range(-24.0, -12.6), 0.8, 1.6))
	_scatter(tuft, _own(Looks.GRASS), blades)
	var flowers: Array = []
	for patch in 30:
		var z := _rng.randf_range(3.0, 42.0)
		var c := Vector2(path_x(z) + (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(2.4, 12.0), z)
		for i in _rng.randi_range(8, 30):
			var p := c + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * 2.2
			if absf(p.x - path_x(p.y)) > 1.0 and p.y > 0.7:
				flowers.append(_stalk(p.x, p.y, 0.8, 1.35))
	var red := _own(Looks.GRASS)
	red.set_shader_parameter("flower", 1.0)
	_scatter(poppy, red, flowers)


func _stalk(x: float, z: float, low: float, high: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(low, high)), Vector3(x, 0, z))
