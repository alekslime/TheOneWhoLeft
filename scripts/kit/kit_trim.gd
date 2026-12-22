@tool
class_name KitTrim
extends Node3D
# The finishing on a room: skirting along the floor, a cornice under the ceiling, frames round the
# doors and, in low stone rooms, beams across the ceiling. It sits at the middle of the room's floor,
# like the room it trims, and takes the same size and doors. One mesh per room, nothing solid: it
# changes how a room looks, never where you can walk.
#
# doors: side ("n", "s", "e", "w") -> [offset along the wall, width, height, sill], as _room takes them.
#
# BAYS. Piers stand along every wall 6 m or longer, splitting it into bays; in high stone rooms and
# steel rooms a beam crosses the ceiling from each pier to the one opposite. Piers are shallower than
# the player is wide (0.4 m), so nothing needs a collider. `busy` keeps them off stretches of wall
# with something against it: side -> [[from, to], ...] along the wall (filled in by the generator).

@export var size := Vector3(10, 3.6, 12):
	set(v):
		size = v
		_refresh()
@export var doors := {}:
	set(v):
		doors = v
		_refresh()
@export_enum("stone", "wood", "steel", "tile", "marble") var style := "stone":
	set(v):
		style = v
		_refresh()
## Beams across the ceiling (stone rooms that are low and narrow enough for them).
@export var beams := true:
	set(v):
		beams = v
		_refresh()
## Piers along the walls (and the beams that go with them).
@export var piers := true:
	set(v):
		piers = v
		_refresh()
@export var busy := {}:
	set(v):
		busy = v
		_refresh()

const Materials := preload("res://scripts/kit/kit_materials.gd")

# style -> skirting [surface, height, depth], cornice [surface, height, depth], door frame [surface, width, depth],
# corner pillar [surface, width] ("" = none), pier [surface, width, depth, spacing, beam surface, beam size]
const STYLES := {
	"stone": [["concrete", 0.32, 0.12], ["concrete", 0.34, 0.22], ["concrete", 0.28, 0.14], ["concrete", 0.55],
		["concrete", 0.5, 0.2, 4.0, "concrete", Vector2(0.4, 0.45)]],
	"wood": [["wood", 0.2, 0.06], ["bone", 0.22, 0.14], ["wood", 0.16, 0.07], ["", 0.0],
		["wood", 0.28, 0.08, 3.4, "", Vector2.ZERO]],
	"steel": [["steel", 0.4, 0.06], ["steel", 0.16, 0.14], ["steel", 0.2, 0.1], ["steel", 0.34],
		["rust", 0.5, 0.2, 3.6, "rust", Vector2(0.3, 0.5)]],
	"tile": [["concrete", 0.18, 0.06], ["", 0.0, 0.0], ["steel", 0.14, 0.07], ["", 0.0],
		["", 0.0, 0.0, 0.0, "", Vector2.ZERO]],
	"marble": [["marble", 0.26, 0.1], ["marble", 0.4, 0.24], ["marble", 0.3, 0.14], ["marble", 0.5],
		["marble", 0.45, 0.2, 3.6, "", Vector2.ZERO]],
}
const PIER_MIN_WALL := 6.0
const MAX_BEAM_SPAN := 16.0

var _mesh: MeshInstance3D
var _parts := {}                     # surface name -> SurfaceTool


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh, false, INTERNAL_MODE_FRONT)
	_refresh()


func _refresh() -> void:
	if _mesh == null:
		return
	_parts.clear()
	var st: Array = STYLES.get(style, STYLES["stone"])
	for side in ["n", "s", "e", "w"]:
		_wall(side, st)
	_corners(st[3])
	if beams and style == "stone" and _low_beams():
		_beams()
	elif beams and piers:
		_bay_beams(st[4])
	var mesh := ArrayMesh.new()
	for surface in _parts:
		var tool: SurfaceTool = _parts[surface]
		tool.set_material(Materials.surface(surface))
		tool.commit(mesh)
	_mesh.mesh = mesh


func _wall(side: String, st: Array) -> void:
	var ns := side in ["n", "s"]
	var sgn := -1.0 if side in ["n", "w"] else 1.0
	var long := size.x if ns else size.z
	var face := Vector3(0, 0, sgn * size.z * 0.5) if ns else Vector3(sgn * size.x * 0.5, 0, 0)
	var along := Vector3.RIGHT if ns else Vector3.BACK
	var inward := (Vector3(0, 0, -sgn) if ns else Vector3(-sgn, 0, 0))
	var holes: Array = []                       # [u0, u1, bottom, top] of each door
	if doors.has(side):
		var d: Array = doors[side]
		var sill: float = d[3] if d.size() > 3 else 0.0
		holes.append([d[0] - d[1] * 0.5, d[0] + d[1] * 0.5, sill, sill + d[2]])
	var piece := func(surface: String, u0: float, u1: float, y0: float, y1: float, depth: float) -> void:
		if surface == "" or u1 - u0 < 0.02 or y1 - y0 < 0.02:
			return
		var c := face + along * (u0 + u1) * 0.5 + Vector3.UP * (y0 + y1) * 0.5 + inward * depth * 0.5
		var s := along * (u1 - u0) + Vector3(0, y1 - y0, 0) + inward.abs() * depth
		_box(surface, c, s)
	# Skirting, broken where a door comes down to the floor.
	var sk: Array = st[0]
	for run in _gaps(long, holes, func(h): return h[2] < sk[1]):
		piece.call(sk[0], run.x, run.y, 0.0, sk[1], sk[2])
	# Cornice, two steps, broken where a door reaches the ceiling.
	var co: Array = st[1]
	for run in _gaps(long, holes, func(h): return h[3] > size.y - co[1] - 0.05):
		piece.call(co[0], run.x, run.y, size.y - co[1], size.y, co[2] * 0.5)
		piece.call(co[0], run.x, run.y, size.y - co[1] * 0.4, size.y, co[2])
	_piers(side, st, holes, long, face, along, inward)
	# Door frames: two jambs and a lintel, standing proud of the wall. Not round openings that are
	# the whole wall (a portal the size of the room) or that start high up (a drop).
	var fr: Array = st[2]
	for h in holes:
		var w: float = h[1] - h[0]
		if w > long - 0.6 or h[3] > size.y - 0.05 or w > 6.0:
			continue
		var fw: float = fr[1]
		var top: float = minf(h[3] + fw, size.y - (co[1] if co[0] != "" else 0.0))
		piece.call(fr[0], h[0] - fw, h[0], h[2], top, fr[2])
		piece.call(fr[0], h[1], h[1] + fw, h[2], top, fr[2])
		if top > h[3] + 0.02:
			piece.call(fr[0], h[0] - fw, h[1] + fw, h[3], top, fr[2])


# Stretches of a wall left over once the doors that `cuts` are taken out.
func _gaps(long: float, holes: Array, cuts: Callable) -> Array[Vector2]:
	var runs: Array[Vector2] = [Vector2(-long * 0.5, long * 0.5)]
	for h in holes:
		if not cuts.call(h):
			continue
		var next: Array[Vector2] = []
		for r in runs:
			if h[0] > r.x:
				next.append(Vector2(r.x, minf(h[0], r.y)))
			if h[1] < r.y:
				next.append(Vector2(maxf(h[1], r.x), r.y))
		runs = next
	return runs


# A pillar in each corner, unless a door comes too close to it.
func _corners(pl: Array) -> void:
	var w: float = pl[1]
	if pl[0] == "" or size.y < 2.0:
		return
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var clear := true
			for side in doors:
				var d: Array = doors[side]
				var ns: bool = side in ["n", "s"]
				var on_side: bool = (side == "n" and sz < 0) or (side == "s" and sz > 0) or (side == "w" and sx < 0) or (side == "e" and sx > 0)
				var corner_u: float = sx * size.x * 0.5 if ns else sz * size.z * 0.5
				if on_side and absf(corner_u - float(d[0])) < float(d[1]) * 0.5 + w + 0.1:
					clear = false
			if clear:
				_box(pl[0], Vector3(sx * (size.x - w) * 0.5, size.y * 0.5, sz * (size.z - w) * 0.5), Vector3(w, size.y, w))


# Low, narrow stone rooms get wooden beams (and piers under them).
func _low_beams() -> bool:
	return size.y <= 4.6 and minf(size.x, size.z) <= 12.0


func _beams() -> void:
	var across_x := size.x <= size.z           # beams run the short way
	var long := size.z if across_x else size.x
	for u in _bays(long, 3.2):
		var c := Vector3(0, size.y - 0.16, u) if across_x else Vector3(u, size.y - 0.16, 0)
		var s := Vector3(size.x, 0.3, 0.26) if across_x else Vector3(0.26, 0.3, size.z)
		_box("wood", c, s)


# Where a wall `long` metres long is divided, about every `spacing`: the inner points only.
func _bays(long: float, spacing: float) -> Array[float]:
	var out: Array[float] = []
	var n := maxi(2, roundi(long / spacing))
	for i in range(1, n):
		out.append(-long * 0.5 + long * i / n)
	return out


# The walls along the room's long side: their piers line up with the beams.
func _long_wall(side: String) -> bool:
	return (side in ["e", "w"]) == (size.x <= size.z)


func _spacing(side: String, pr: Array) -> float:
	if _long_wall(side) and beams and (style == "stone" and _low_beams() or str(pr[4]) != ""):
		return 3.2 if style == "stone" and _low_beams() else float(pr[3])
	return float(pr[3])


func _piers(side: String, st: Array, holes: Array, long: float, face: Vector3, along: Vector3, inward: Vector3) -> void:
	var pr: Array = st[4]
	if not piers or pr[0] == "" or long < PIER_MIN_WALL or size.y < 2.6:
		return
	var w: float = pr[1]
	var d: float = pr[2]
	var top: float = size.y - (float(st[1][1]) if st[1][0] != "" else 0.0)
	var corner: float = float(st[3][1]) if st[3][0] != "" else 0.0
	var keep: Array = busy.get(side, []).duplicate()
	for h in holes:
		keep.append([h[0], h[1]])
	for u in _bays(long, _spacing(side, pr)):
		if absf(u) > long * 0.5 - corner - w:
			continue
		var clear := true
		for k in keep:
			if u + w * 0.5 + 0.25 > float(k[0]) and u - w * 0.5 - 0.25 < float(k[1]):
				clear = false
				break
		if not clear:
			continue
		var at := face + along * u
		_box(pr[0], at + Vector3.UP * top * 0.5 + inward * d * 0.5, along * w + Vector3(0, top, 0) + inward.abs() * d)
		if style in ["stone", "marble"]:      # a plinth and a capital
			_box(pr[0], at + Vector3.UP * 0.15 + inward * (d + 0.05) * 0.5, along * (w + 0.12) + Vector3(0, 0.3, 0) + inward.abs() * (d + 0.05))
			_box(pr[0], at + Vector3.UP * (top - 0.11) + inward * (d + 0.05) * 0.5, along * (w + 0.12) + Vector3(0, 0.22, 0) + inward.abs() * (d + 0.05))


# Beams the short way across a high stone room or a steel room, one from each pair of piers.
func _bay_beams(pr: Array) -> void:
	if str(pr[4]) == "" or size.y < 2.6:
		return
	var across_x := size.x <= size.z
	var span := size.x if across_x else size.z
	var long := size.z if across_x else size.x
	if span > MAX_BEAM_SPAN or long < PIER_MIN_WALL:
		return
	var bs: Vector2 = pr[5]
	for u in _bays(long, float(pr[3])):
		var c := Vector3(0, size.y - bs.y * 0.5, u) if across_x else Vector3(u, size.y - bs.y * 0.5, 0)
		var s := Vector3(span, bs.y, bs.x) if across_x else Vector3(bs.x, bs.y, span)
		_box(pr[4], c, s)


func _box(surface: String, at: Vector3, s: Vector3) -> void:
	if not _parts.has(surface):
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[surface] = t
	var b := BoxMesh.new()
	b.size = s
	# Lit per vertex: a long board needs vertices along it for a lamp to show on it.
	b.subdivide_width = clampi(int(s.x / 1.2), 0, 24)
	b.subdivide_height = clampi(int(s.y / 1.2), 0, 24)
	b.subdivide_depth = clampi(int(s.z / 1.2), 0, 24)
	(_parts[surface] as SurfaceTool).append_from(b, 0, Transform3D(Basis(), at))
