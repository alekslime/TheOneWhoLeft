extends Node3D

# The Hall of Hooks, dressed as the place where they hung their offerings: a butcher's hall
# of dirty white tile with blood run down it, an iron hook every half metre along both walls
# (cleavers and stained rags on some), a gutter down the middle with iron bars across it,
# brick columns with iron bands and shallow arches between them, and carcasses that really
# hang from hooks on chains and sway a little in the dark.
#
# Everything is generated in code (no new assets). ArenaBuilder creates one of these at the
# start of _kind_hall, calls add_column() instead of the plain box columns and add_hanger()
# from _build_rails, and finish() when the hall is done.
# Coordinates are local to the Arena node (x across, z along the hall, y up, floor y = 0).

const HellArena := preload("res://scripts/hell_arena.gd")
const CellarArena := preload("res://scripts/cellar_arena.gd")

const NOISE_GLSL := """
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
			mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
"""

# Butcher's tile: running-bond subway tile, glossy, grimy toward the floor, a few tiles
# gone, blood streaming from the top edge in strands of different lengths.
const TILE_SHADER := """
shader_type spatial;
uniform vec3 tile_color : source_color = vec3(0.82, 0.78, 0.68);
uniform float ground_y = 0.0;
uniform float top = 2.4;
varying vec3 wp;
varying vec3 wn;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 p = (abs(wn.x) > abs(wn.z)) ? vec2(wp.z, wp.y - ground_y) : vec2(wp.x, wp.y - ground_y);
	vec2 ts = vec2(0.24, 0.24);
	float row = floor(p.y / ts.y);
	float off = 0.0;
	vec2 tp = vec2(p.x / ts.x + off, p.y / ts.y);
	vec2 tid = floor(tp);
	vec2 tf = fract(tp);
	float grout = 1.0 - smoothstep(0.03, 0.1, min(min(tf.x, 1.0 - tf.x) * ts.x, min(tf.y, 1.0 - tf.y) * ts.y) * 6.0);
	float rnd = h21(tid + 3.0);
	float gone = step(0.965, h21(tid + 11.0));
	vec3 col = tile_color * (0.7 + 0.5 * rnd);
	float grime = vn(p * vec2(3.0, 2.0)) * 0.5 + vn(p * 9.0) * 0.3;
	col *= 0.62 + 0.45 * (1.0 - grime * 0.8);
	col *= mix(0.55, 1.0, smoothstep(0.0, 1.0, p.y));            // dirtier toward the floor
	col = mix(col, vec3(0.05, 0.035, 0.03), grout * 0.85);
	col = mix(col, vec3(0.07, 0.05, 0.045), gone);
	// blood: strands run down from the top edge, each its own length and width
	float strand = floor(p.x * 2.6);
	float len = 0.25 + 1.7 * pow(h21(vec2(strand, 5.0)), 1.6);
	float w = 0.1 + 0.28 * h21(vec2(strand, 9.0));
	float sx = abs(fract(p.x * 2.6) - 0.5);
	float run = (1.0 - smoothstep(w * 0.5, w * 0.5 + 0.12, sx)) * step(top - len, p.y) * step(p.y, top + 0.01);
	run *= 0.55 + 0.45 * vn(vec2(p.x * 20.0, p.y * 3.0));
	float splat = smoothstep(0.62, 0.7, vn(p * 1.3 + 7.0)) * 0.8;
	float blood = clamp(max(run, splat), 0.0, 1.0);
	vec3 bcol = vec3(0.22, 0.012, 0.012) * (0.6 + 0.6 * vn(p * 14.0));
	ALBEDO = mix(col, bcol, blood * 0.9);
	ROUGHNESS = mix(0.22, 0.12, blood) + 0.35 * gone;
	SPECULAR = 0.8;
}
"""

var width: float = 28.0
var v0: float = 0.0
var v1: float = 46.0
var ceil_h: float = 5.2
var ground_y: float = 0.0

var _rng := RandomNumberGenerator.new()
var _arena: Node3D
var _brick: Material
var _tile: ShaderMaterial
var _metal: StandardMaterial3D
var _rag_mat: StandardMaterial3D
var _wood_mat: StandardMaterial3D
var _gutter_mat: StandardMaterial3D
var _flesh_meshes: Array = []
var _hook_big: ArrayMesh
var _hanger_pivots: Array = []   # {node, ph, sp, amp}
var _t: float = 0.0

var _col_xf: Array = []
var _band_xf: Array = []
var _arch_side_xf: Array = []
var _arch_mid_xf: Array = []
var _arch_row_xf: Array = []
var _hook_xf: Array = []
var _blade_xf: Array = []
var _handle_xf: Array = []
var _rag_xf: Array = []
var _bar_xf: Array = []
var _row_u: float = 7.0


func setup(arena: Node3D, w: float, z0: float, z1: float, ceiling: float, ground: float, seed_value: int, brick_mat: Material) -> void:
	_arena = arena
	width = w
	v0 = z0
	v1 = z1
	ceil_h = ceiling
	ground_y = ground
	_brick = brick_mat
	_rng.seed = seed_value + 31337
	name = "HooksArena"
	arena.add_child(self)
	_make_materials()
	_flesh_meshes = [_make_hog(), _make_side(), _make_figure()]
	_hook_big = _make_tube([Vector2(0, 0.1), Vector2(0, 0.0), Vector2(0, -0.06)] + _hook_arc(0.07, Vector2(0.07, -0.06), PI, TAU * 1.15), 0.016, 6)


# ── Materials ────────────────────────────────────────────────────────────────

func _make_materials() -> void:
	_tile = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = TILE_SHADER.replace("//NOISE//", NOISE_GLSL)
	_tile.shader = sh
	_tile.set_shader_parameter("ground_y", _arena.global_position.y)
	_metal = StandardMaterial3D.new()
	_metal.albedo_color = Color(0.1, 0.09, 0.09)
	_metal.metallic = 0.85
	_metal.roughness = 0.4
	_rag_mat = StandardMaterial3D.new()
	_rag_mat.albedo_color = Color(0.22, 0.09, 0.07)
	_rag_mat.roughness = 1.0
	_rag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wood_mat = StandardMaterial3D.new()
	_wood_mat.albedo_color = Color(0.2, 0.12, 0.07)
	_wood_mat.roughness = 0.9
	_gutter_mat = StandardMaterial3D.new()
	_gutter_mat.albedo_color = Color(0.1, 0.008, 0.008)
	_gutter_mat.metallic = 0.3
	_gutter_mat.roughness = 0.06
	_gutter_mat.emission_enabled = true
	_gutter_mat.emission = Color(0.35, 0.01, 0.01)
	_gutter_mat.emission_energy_multiplier = 0.5


# ── Mesh generators ──────────────────────────────────────────────────────────

# Points of an arc: centre c, radius r, angles a0..a1 (radians).
static func _hook_arc(r: float, c: Vector2, a0: float, a1: float) -> Array:
	var pts: Array = []
	var n: int = 10
	for i in n + 1:
		var a: float = a0 + (a1 - a0) * float(i) / float(n)
		pts.append(Vector2(c.x + r * cos(a), c.y + r * sin(a)))
	return pts


# A round wire swept along a polyline in the XY plane.
static func _make_tube(pts: Array, radius: float, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for i in pts.size():
		var p2: Vector2 = pts[i]
		var nxt: Vector2 = pts[mini(i + 1, pts.size() - 1)]
		var prv: Vector2 = pts[maxi(i - 1, 0)]
		var tan2: Vector2 = (nxt - prv).normalized()
		var t3 := Vector3(tan2.x, tan2.y, 0.0)
		var side := Vector3(0, 0, 1)
		var up: Vector3 = t3.cross(side).normalized()
		var ring: Array = []
		for k in seg:
			var a: float = float(k) / float(seg) * TAU
			ring.append(Vector3(p2.x, p2.y, 0.0) + (side * cos(a) + up * sin(a)) * radius)
		rings.append(ring)
	for i in rings.size() - 1:
		for k in seg:
			var k2: int = (k + 1) % seg
			var a0: Vector3 = rings[i][k]
			var a1: Vector3 = rings[i][k2]
			var b0: Vector3 = rings[i + 1][k]
			var b1: Vector3 = rings[i + 1][k2]
			var r0: Vector3 = rings[i][0]
			var r1: Vector3 = rings[i][seg / 2]
			var ctr: Vector3 = (r0 + r1) * 0.5
			HellArena._quad(st, a0, a1, b1, b0, (a0 + a1 + b0 + b1) * 0.25 - ctr)
	return st.commit()


# Merge `part` into `st` after transforming it.
static func _append(st: SurfaceTool, part: Mesh, xf: Transform3D) -> void:
	st.append_from(part, 0, xf)


static func _lathe_mesh(prof: Array, seg: int) -> ArrayMesh:
	return CellarArena._lathe(prof, seg, [])


# A hog, hung by the hind legs: ham at the top, head end below, legs splayed at the hook.
static func _make_hog() -> ArrayMesh:
	var body: Array = [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.24, -0.14), Vector2(0.37, -0.42), Vector2(0.4, -0.78),
		Vector2(0.34, -1.12), Vector2(0.23, -1.36), Vector2(0.15, -1.52), Vector2(0, -1.6)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append(st, _lathe_mesh(body, 9), Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.72)), Vector3.ZERO))
	var leg: Array = [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.045, 0.3), Vector2(0, 0.34)]
	for s in [-1.0, 1.0]:
		_append(st, _lathe_mesh(leg, 6), Transform3D(Basis(Vector3(0, 0, 1), s * 0.3), Vector3(s * 0.08, -0.03, 0.0)))
	return st.commit()


# A split side of beef: broad and flat.
static func _make_side() -> ArrayMesh:
	var body: Array = [Vector2(0, 0), Vector2(0.14, 0), Vector2(0.3, -0.18), Vector2(0.46, -0.6), Vector2(0.5, -1.0),
		Vector2(0.44, -1.4), Vector2(0.3, -1.7), Vector2(0.14, -1.85), Vector2(0, -1.92)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append(st, _lathe_mesh(body, 9), Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.36)), Vector3.ZERO))
	return st.commit()


# Someone hung up by the wrists: arms to the hook, a drooping head, legs below.
static func _make_figure() -> ArrayMesh:
	var torso: Array = [Vector2(0, -0.25), Vector2(0.14, -0.25), Vector2(0.2, -0.32), Vector2(0.19, -0.7), Vector2(0.15, -0.95),
		Vector2(0.17, -1.1), Vector2(0, -1.12)]
	var arm: Array = [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.05, 0.22), Vector2(0.04, 0.42), Vector2(0, 0.46)]
	var leg: Array = [Vector2(0, 0), Vector2(0.085, 0), Vector2(0.06, -0.5), Vector2(0.045, -0.82), Vector2(0, -0.86)]
	var head: Array = [Vector2(0, 0), Vector2(0.09, -0.03), Vector2(0.115, -0.12), Vector2(0.09, -0.24), Vector2(0, -0.27)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append(st, _lathe_mesh(torso, 8), Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.6)), Vector3.ZERO))
	for s in [-1.0, 1.0]:
		# arms rise from the shoulders to the hook
		_append(st, _lathe_mesh(arm, 6), Transform3D(Basis(Vector3(0, 0, 1), s * 0.45), Vector3(s * 0.2, -0.36, 0)))
		_append(st, _lathe_mesh(leg, 6), Transform3D(Basis(Vector3(0, 0, 1), s * 0.06), Vector3(s * 0.09, -1.06, 0)))
	_append(st, _lathe_mesh(head, 7), Transform3D(Basis(Vector3(1, 0, 0), 0.5), Vector3(0, -0.2, 0.08)))
	return st.commit()


# Octagonal column, slightly fat in the middle, with a square plinth and a flared capital.
static func _make_column(ch: float) -> ArrayMesh:
	var prof: Array = [Vector2(0, 0), Vector2(1.04, 0), Vector2(1.04, 0.32), Vector2(0.84, 0.42), Vector2(0.72, 0.7),
		Vector2(0.77, ch * 0.5), Vector2(0.72, ch - 1.0), Vector2(0.84, ch - 0.62), Vector2(1.0, ch - 0.46),
		Vector2(1.06, ch - 0.12), Vector2(1.06, ch), Vector2(0, ch)]
	return CellarArena._lathe(prof, 8, [])


# ── Public: called from _kind_hall ───────────────────────────────────────────

func add_column(u: float, v: float) -> void:
	_col_xf.append(Transform3D(Basis(Vector3.UP, PI / 8.0), Vector3(u, 0, v)))
	for y in [1.35, ceil_h - 1.5]:
		_band_xf.append(Transform3D(Basis.IDENTITY, Vector3(u, y, v)))


# Everything that doesn't depend on a particular prop: arches, tile, wall hooks, gutter.
func build_hall(row_u: float, col_vs: Array) -> void:
	_row_u = row_u
	var half: float = width * 0.5
	var spring: float = ceil_h - 1.75
	# arches: wall -> column, column -> column across, and along each column row
	for v in col_vs:
		for s in [-1.0, 1.0]:
			_arch_side_xf.append(Transform3D(Basis.IDENTITY, Vector3(s * (row_u + 1.05 + (half - row_u - 1.05) * 0.5), spring, v)))
		_arch_mid_xf.append(Transform3D(Basis.IDENTITY, Vector3(0, spring, v)))
	for i in col_vs.size() - 1:
		for s in [-1.0, 1.0]:
			_arch_row_xf.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(s * row_u, spring, (float(col_vs[i]) + float(col_vs[i + 1])) * 0.5)))
	_build_tile()
	_build_wall_hooks()
	_build_gutter()


func _build_tile() -> void:
	var half: float = width * 0.5
	var len: float = v1 - v0
	var top: float = 2.4
	_tile.set_shader_parameter("top", top)
	var box := BoxMesh.new()
	box.size = Vector3(0.06, top, len)
	for s in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.name = "Tile%s" % ("L" if s < 0.0 else "R")
		mi.mesh = box
		mi.material_override = _tile
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.position = Vector3(s * (half - 0.03), top * 0.5, (v0 + v1) * 0.5)
		# a dark cap rail on top of the tile
		var cap := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(0.14, 0.07, len)
		cap.mesh = cb
		cap.material_override = _metal
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cap)
		cap.position = Vector3(s * (half - 0.07), top + 0.03, (v0 + v1) * 0.5)


func _build_wall_hooks() -> void:
	var half: float = width * 0.5
	var bar_y: float = 2.95
	var len: float = v1 - v0 - 4.0
	var zc: float = (v0 + v1) * 0.5
	for s in [-1.0, 1.0]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.07, len)
		bar.mesh = bm
		bar.material_override = _metal
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bar)
		bar.position = Vector3(s * (half - 0.14), bar_y, zc)
		var yaw: float = 0.0 if s < 0.0 else PI          # hooks point into the room
		var z: float = v0 + 2.0
		while z < v0 + 2.0 + len:
			var jitter: float = _rng.randf_range(-0.04, 0.04)
			var pos := Vector3(s * (half - 0.14), bar_y - 0.03, z + jitter)
			_hook_xf.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * 2.0), pos))
			var roll: float = _rng.randf()
			if roll < 0.14:
				# a cleaver hung by its handle
				var cb := Basis(Vector3.UP, yaw)
				_blade_xf.append(Transform3D(cb, pos + cb * Vector3(0.2, -0.62, 0.0)))
				_handle_xf.append(Transform3D(cb, pos + cb * Vector3(0.2, -0.34, 0.0)))
			elif roll < 0.3:
				# a rag, stiff with old blood
				var rb := Basis(Vector3.UP, yaw + PI * 0.5 + _rng.randf_range(-0.15, 0.15)) * Basis(Vector3(0, 0, 1), _rng.randf_range(-0.05, 0.05))
				var rh: float = _rng.randf_range(0.5, 0.85)
				_rag_xf.append(Transform3D(rb * Basis.from_scale(Vector3(0.38, rh, 1.0)), pos + Basis(Vector3.UP, yaw) * Vector3(0.2, -0.25 - rh * 0.5, 0.0)))
			z += _rng.randf_range(0.45, 0.7)


# A blood gutter down the middle with iron bars across it.
func _build_gutter() -> void:
	var len: float = v1 - v0 - 4.0
	var zc: float = (v0 + v1) * 0.5
	var strip := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.5, 0.02, len)
	strip.mesh = sm
	strip.material_override = _gutter_mat
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip)
	strip.position = Vector3(0, 0.065, zc)
	for s in [-1.0, 1.0]:
		var curb := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(0.06, 0.05, len)
		curb.mesh = cb
		curb.material_override = _metal
		curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(curb)
		curb.position = Vector3(s * 0.28, 0.09, zc)
	var z: float = v0 + 2.0
	while z < v0 + 2.0 + len:
		if _rng.randf() > 0.12:
			_bar_xf.append(Transform3D(Basis.IDENTITY, Vector3(0, 0.095, z)))
		z += 0.42


# A carcass on a chain from the meat rail. `anchor` is the rail point, `kind` picks the shape.
func add_hanger(anchor: Vector3, chain_len: float, flesh_mat: Material) -> void:
	chain_len = minf(chain_len, 1.35)
	var pivot := Node3D.new()
	pivot.name = "Hanger"
	add_child(pivot)
	pivot.position = anchor
	var chain := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.02
	cm.height = chain_len
	cm.radial_segments = 5
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	chain.mesh = cm
	chain.material_override = _metal
	chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(chain)
	chain.position = Vector3(0, -chain_len * 0.5, 0)
	var hook := MeshInstance3D.new()
	hook.mesh = _hook_big
	hook.material_override = _metal
	hook.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(hook)
	hook.position = Vector3(-0.07, -chain_len - 0.02, 0)
	var kind: int = _rng.randi() % _flesh_meshes.size()
	var body := MeshInstance3D.new()
	body.mesh = _flesh_meshes[kind]
	body.material_override = flesh_mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(body)
	body.position = Vector3(0, -chain_len - 0.06, 0)
	body.rotation.y = _rng.randf() * TAU
	var sc: float = _rng.randf_range(0.9, 1.1)
	body.scale = Vector3(sc, sc, sc)
	_hanger_pivots.append({"node": pivot, "ph": _rng.randf() * TAU, "sp": _rng.randf_range(0.8, 1.4), "amp": _rng.randf_range(0.02, 0.05)})


# ── Finish ───────────────────────────────────────────────────────────────────

func finish() -> void:
	_flush(_make_column(ceil_h), _col_xf, _brick, "HooksColumns")
	var band := CellarArena._lathe([Vector2(0, 0), Vector2(0.8, 0), Vector2(0.8, 0.14), Vector2(0, 0.14)], 8, [])
	_flush(band, _band_xf, _metal, "HooksBands")
	var half: float = width * 0.5
	var side_span: float = (half - _row_u - 1.05) * 0.5
	_flush(CellarArena._flat_arch(side_span, 1.15, 0.55, 0.9), _arch_side_xf, _brick, "HooksArchesSide")
	_flush(CellarArena._flat_arch(_row_u - 1.05, 1.15, 0.55, 0.9), _arch_mid_xf, _brick, "HooksArchesMid")
	_flush(CellarArena._flat_arch(3.9, 1.0, 0.5, 0.9), _arch_row_xf, _brick, "HooksArchesRow")
	var hook := _make_tube([Vector2(0, 0.0), Vector2(0, -0.16)] + _hook_arc(0.05, Vector2(0.05, -0.16), PI, TAU * 1.1), 0.011, 5)
	_flush(hook, _hook_xf, _metal, "WallHooks")
	var blade := BoxMesh.new()
	blade.size = Vector3(0.02, 0.24, 0.42)
	_flush(blade, _blade_xf, _metal, "Cleavers")
	var handle := BoxMesh.new()
	handle.size = Vector3(0.04, 0.05, 0.22)
	_flush(handle, _handle_xf, _wood_mat, "CleaverHandles")
	var rag := QuadMesh.new()
	rag.size = Vector2(1, 1)
	_flush(rag, _rag_xf, _rag_mat, "Rags")
	var bar := BoxMesh.new()
	bar.size = Vector3(0.58, 0.03, 0.06)
	_flush(bar, _bar_xf, _metal, "GutterBars")


func _flush(mesh: Mesh, xfs: Array, mat: Material, node_name: String) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _process(delta: float) -> void:
	_t += delta
	for h in _hanger_pivots:
		var n: Node3D = h["node"]
		var a: float = float(h["amp"])
		var p: float = float(h["ph"])
		var sp: float = float(h["sp"])
		n.rotation.z = a * sin(_t * sp + p)
		n.rotation.x = a * 0.6 * sin(_t * sp * 0.8 + p * 1.7)
