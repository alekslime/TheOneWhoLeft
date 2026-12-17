extends RefCounted
# Collects simple shapes into one mesh. Vertex colour = paint, UV.x = what it is made of.

enum { PLAIN, BOARDS, WALL, WOOD, CLOTH, STONE, TILES }

var parent: Node3D                   # where meshes and colliders go
var _st: SurfaceTool


func _init(to: Node3D) -> void:
	parent = to
	_begin()


func _begin() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: Color, kind: int) -> void:
	for v in [a, b, c, a, c, d]:
		_st.set_color(color)
		_st.set_uv(Vector2(kind, 0.0))
		_st.set_normal(n)
		_st.add_vertex(v)


func box(size: Vector3, at: Vector3, color: Color, kind: int = PLAIN, turn := Basis.IDENTITY) -> void:
	var h := size / 2.0
	for axis in 3:
		for side in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3] * side
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = h[(axis + 2) % 3]
			var c := n * h[axis]
			_quad(at + turn * (c - u + v), at + turn * (c + u + v), at + turn * (c + u - v), at + turn * (c - u - v), turn * n, color, kind)


# A tapering stick between two points.
func tube(from: Vector3, to: Vector3, r0: float, r1: float, sides: int, color: Color, kind: int = PLAIN) -> void:
	var y := (to - from).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	for i in sides:
		var corners: Array = []
		for j in [i, i + 1]:
			var a: float = TAU * j / sides
			corners.append(x * cos(a) + z * sin(a))
		var p: Array = [from + corners[0] * r0, from + corners[1] * r0, to + corners[1] * r1, to + corners[0] * r1]
		for k in [0, 1, 2, 0, 2, 3]:
			_st.set_color(color)
			_st.set_uv(Vector2(kind, 0.0))
			_st.set_normal(corners[0] if k in [0, 3] else corners[1])
			_st.add_vertex(p[k])


# A [radius, height] profile turned around the y axis of `place`.
func lathe(profile: Array, place: Transform3D, color: Color, kind: int = PLAIN, sides: int = 12) -> void:
	for i in profile.size() - 1:
		var slope := Vector2(profile[i + 1][1] - profile[i][1], profile[i][0] - profile[i + 1][0]).normalized()
		for j in sides:
			var p: Array = []
			var n: Array = []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var a: float = TAU * c[1] / sides
				p.append(place * Vector3(cos(a) * profile[c[0]][0], profile[c[0]][1], sin(a) * profile[c[0]][0]))
				n.append((place.basis * Vector3(cos(a) * slope.x, slope.y, sin(a) * slope.x)).normalized())
			for k in [0, 2, 1, 0, 3, 2]:
				_st.set_color(color)
				_st.set_uv(Vector2(kind, 0.0))
				_st.set_normal(n[k])
				_st.add_vertex(p[k])


# A surface over a grid: `height` gives y for (x, z), in the space of `place`.
func cloth(size: Vector2, steps: Vector2i, height: Callable, place: Transform3D, color: Color) -> void:
	var row := steps.x + 3               # one point more on every side, for the normals
	var points := PackedVector3Array()
	for j in range(-1, steps.y + 2):
		for i in range(-1, steps.x + 2):
			var x := (float(i) / steps.x - 0.5) * size.x
			var z := (float(j) / steps.y - 0.5) * size.y
			points.append(Vector3(x, height.call(x, z), z))
	for i in steps.x:
		for j in steps.y:
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var k: int = (c[1] + 1) * row + c[0] + 1
				var slope := (points[k + row] - points[k - row]).cross(points[k + 1] - points[k - 1]).normalized()
				_st.set_color(color)
				_st.set_uv(Vector2(CLOTH, 0.0))
				_st.set_normal(place.basis * slope)
				_st.add_vertex(place * points[k])


# An upright wall with holes. It stands on the line x = `at` (or z = `at`) and runs from a to b.
# Every hole is [from, to, bottom, top] along that line.
func wall(along_x: bool, at: float, thick: float, a: float, b: float, high: float, holes: Array, color: Color, kind: int) -> void:
	var put := func(from: float, to: float, low: float, top: float):
		if to - from < 0.001 or top - low < 0.001:
			return
		var size := Vector3(to - from, top - low, thick)
		var mid := Vector3((from + to) / 2.0, (low + top) / 2.0, at)
		if not along_x:
			size = Vector3(thick, size.y, size.x)
			mid = Vector3(at, mid.y, mid.x)
		box(size, mid, color, kind)
	var x := a
	var sorted := holes.duplicate()
	sorted.sort_custom(func(p, q): return p[0] < q[0])
	for hole in sorted:
		put.call(x, hole[0], 0.0, high)
		put.call(hole[0], hole[1], 0.0, hole[2])
		put.call(hole[0], hole[1], hole[3], high)
		x = hole[1]
	put.call(x, b, 0.0, high)


func solid(size: Vector3, at: Vector3, turn := Basis.IDENTITY) -> StaticBody3D:
	var body := StaticBody3D.new()
	var node := CollisionShape3D.new()
	node.shape = BoxShape3D.new()
	node.shape.size = size
	body.add_child(node)
	parent.add_child(body)
	body.transform = Transform3D(turn, at)
	return body


# Everything so far becomes one mesh, and the kit is empty again.
func finish(material: Material, to: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _st.commit()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(to if to else parent).add_child(mi)
	_begin()
	return mi


# The same, but only the mesh.
func finish_mesh() -> ArrayMesh:
	var mesh := _st.commit()
	_begin()
	return mesh
