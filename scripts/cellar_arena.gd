extends Node3D

# The Cellar, dressed as a home that was lived in: shallow brick arches joining the piers,
# real timber (planks, grain, iron-hoop barrels), bottles on the racks, a table laid with
# cloth, candles and goblets, cobwebs in the corners, a shaft of cold light falling down the
# caved-in stairs against all the warm torchlight, and a few things watching from the dark.
#
# Everything is generated in code (no new assets). ArenaBuilder creates one of these in
# front of the first hall, calls the add_* helpers from _kind_cellar, then finish().
# All coordinates are local to the Arena node (x across, z along the hall, y up, floor y = 0).

const HellArena := preload("res://scripts/hell_arena.gd")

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

# Planks with grain and dark seams, projected from world space. Vertex colour red = 0 marks
# iron (barrel hoops, nail bands): dark and a little metallic.
const WOOD_SHADER := """
shader_type spatial;
uniform vec3 base_color : source_color = vec3(0.36, 0.22, 0.12);
uniform float plank = 0.26;
varying vec3 wp;
varying vec3 wn;
varying vec4 vcol;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR;
}
void fragment() {
	vec3 an = abs(wn);
	vec2 p;
	if (an.y > 0.7) {
		p = vec2(wp.x + wp.z * 0.37, wp.z - wp.x * 0.37);
	} else {
		p = vec2(wp.x + wp.z, wp.y);
	}
	float pid = floor(p.x / plank);
	float pf = fract(p.x / plank);
	float seam = 1.0 - smoothstep(0.02, 0.09, min(pf, 1.0 - pf));
	float grain = vn(vec2(p.x * 11.0, p.y * 1.3 + h21(vec2(pid, 1.0)) * 20.0)) * 0.55 + vn(vec2(p.x * 31.0, p.y * 3.0)) * 0.3;
	float tone = 0.55 + 0.9 * h21(vec2(pid, 7.0));
	vec3 col = base_color * tone * (0.55 + 0.9 * grain);
	col *= 1.0 - 0.8 * seam;
	float iron = 1.0 - step(0.5, vcol.r);
	ALBEDO = mix(col, vec3(0.03, 0.028, 0.03), iron);
	ROUGHNESS = mix(0.85, 0.42, iron);
	METALLIC = iron * 0.6;
}
"""

# A cold shaft of light falling from the hole at the top of the stairs.
const SHAFT_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.45, 0.6, 1.0);
uniform float strength = 0.42;
uniform float len = 10.0;
varying float t;
//NOISE//
void vertex() {
	t = VERTEX.y / len + 0.5;
}
void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float near = smoothstep(1.5, 7.0, length(VERTEX));
	float dust = 0.6 + 0.8 * vn(vec2(UV.x * 10.0, t * 6.0 - TIME * 0.25));
	ALBEDO = tint * strength * pow(f, 1.8) * (1.0 - t * 0.5) * near * dust;
	ALPHA = 1.0;
}
"""

# Cobweb: strands radiating from the corner at UV (0,0), sagging rings between them, torn edges.
const WEB_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.34, 0.33, 0.3);
//NOISE//
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);      // the corner is at the quad's local (0,0)
	float r = length(uv);
	float ang = atan(uv.y, uv.x);
	float strand = 1.0 - smoothstep(0.0, 0.035, abs(fract(ang / 0.2618 + 0.5) - 0.5) * r * 2.0);
	float ring = 1.0 - smoothstep(0.0, 0.05, abs(fract(r * 6.0 + vn(vec2(ang * 3.0, 1.0)) * 0.4) - 0.5) * 0.5);
	float tear = smoothstep(0.35, 0.6, vn(uv * 5.0 + 2.0));
	float a = max(strand, ring * 0.7) * tear * (1.0 - smoothstep(0.8, 1.0, r));
	ALBEDO = tint;
	ALPHA = a * 0.8;
}
"""

const EYE_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform float glow = 0.0;
void fragment() {
	ALBEDO = vec3(1.0, 0.45, 0.12) * glow * 3.0;
}
"""

var width: float = 26.0
var v0: float = -20.0
var v1: float = 20.0
var ceil_h: float = 4.4
var ground_y: float = 0.0

var _rng := RandomNumberGenerator.new()
var _arena: Node3D
var _wood: ShaderMaterial
var _web_mat: ShaderMaterial
var _shaft_mat: ShaderMaterial
var _glass: StandardMaterial3D
var _cloth: StandardMaterial3D
var _candle_mat: StandardMaterial3D
var _flame_mat: StandardMaterial3D
var _sack_mat: StandardMaterial3D
var _dish_mat: StandardMaterial3D
var _brick: Material
var _barrel_mesh: ArrayMesh
var _bottle_mesh: ArrayMesh

var _barrel_xf: Array = []
var _bottle_xf: Array = []
var _web_xf: Array = []
var _sack_xf: Array = []
var _arch_x_xf: Array = []       # arches across the hall (wall to pier, pier to pier)
var _arch_z_xf: Array = []       # arches along the pier rows
var _rubble_xf: Array = []
var _stone_xf: Array = []
var _eyes: Array = []            # {mat, pos, ph}
var _flames: Array = []
var _player: Node3D
var _t: float = 0.0


func setup(arena: Node3D, w: float, z0: float, z1: float, ceiling: float, ground: float, seed_value: int, brick_mat: Material) -> void:
	_arena = arena
	width = w
	v0 = z0
	v1 = z1
	ceil_h = ceiling
	ground_y = ground
	_brick = brick_mat
	_rng.seed = seed_value + 777
	name = "CellarArena"
	arena.add_child(self)
	_make_materials()
	_barrel_mesh = _make_barrel()
	_bottle_mesh = _make_bottle()
	_player = get_tree().get_first_node_in_group("player") as Node3D


func wood_material() -> ShaderMaterial:
	return _wood


# ── Materials ────────────────────────────────────────────────────────────────

func _shader(code: String) -> Shader:
	var s := Shader.new()
	s.code = code.replace("//NOISE//", NOISE_GLSL)
	return s


func _make_materials() -> void:
	_wood = ShaderMaterial.new()
	_wood.shader = _shader(WOOD_SHADER)
	_web_mat = ShaderMaterial.new()
	_web_mat.shader = _shader(WEB_SHADER)
	_shaft_mat = ShaderMaterial.new()
	_shaft_mat.shader = _shader(SHAFT_SHADER)
	_glass = StandardMaterial3D.new()
	_glass.albedo_color = Color(0.05, 0.13, 0.07)
	_glass.roughness = 0.12
	_glass.metallic_specular = 1.0
	_cloth = StandardMaterial3D.new()
	_cloth.albedo_color = Color(0.78, 0.7, 0.56)
	_cloth.roughness = 1.0
	_candle_mat = StandardMaterial3D.new()
	_candle_mat.albedo_color = Color(0.7, 0.64, 0.5)
	_candle_mat.roughness = 0.8
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.albedo_color = Color(1.0, 0.7, 0.3) * 3.0
	_sack_mat = StandardMaterial3D.new()
	_sack_mat.albedo_color = Color(0.3, 0.24, 0.15)
	_sack_mat.roughness = 1.0
	_dish_mat = StandardMaterial3D.new()
	_dish_mat.albedo_color = Color(0.2, 0.19, 0.18)
	_dish_mat.metallic = 0.8
	_dish_mat.roughness = 0.35


# ── Mesh generators ──────────────────────────────────────────────────────────

# Surface of revolution round the Y axis. profile = [(radius, y), ...], first and last radius
# 0 close the ends. hoops = indices of profile segments that are iron.
static func _lathe(profile: Array, seg: int, hoops: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var a0: float = float(i) / float(seg) * TAU
		var a1: float = float(i + 1) / float(seg) * TAU
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var mid: Vector3 = (d0 + d1) * 0.5
		for j in profile.size() - 1:
			var pa: Vector2 = profile[j]
			var pb: Vector2 = profile[j + 1]
			var col := Color(0, 0, 0, 1) if hoops.has(j) else Color(1, 1, 1, 1)
			var va0 := d0 * pa.x + Vector3(0, pa.y, 0)
			var va1 := d1 * pa.x + Vector3(0, pa.y, 0)
			var vb0 := d0 * pb.x + Vector3(0, pb.y, 0)
			var vb1 := d1 * pb.x + Vector3(0, pb.y, 0)
			if pa.x <= 0.0001:
				HellArena._tri(st, va0, vb0, vb1, Vector3(0, -1, 0), col)
			elif pb.x <= 0.0001:
				HellArena._tri(st, va0, va1, vb0, Vector3(0, 1, 0), col)
			else:
				HellArena._quad(st, va0, va1, vb1, vb0, mid, col)
	return st.commit()


static func _make_barrel() -> ArrayMesh:
	# (radius, y) bottom to top: bulged staves, iron hoops at 0.18, 0.3, 0.78, 0.9
	var prof: Array = [Vector2(0, 0), Vector2(0.38, 0), Vector2(0.41, 0.14), Vector2(0.43, 0.2), Vector2(0.46, 0.3),
		Vector2(0.5, 0.36), Vector2(0.52, 0.55), Vector2(0.5, 0.74), Vector2(0.46, 0.8), Vector2(0.43, 0.9),
		Vector2(0.41, 0.96), Vector2(0.38, 1.1), Vector2(0, 1.1)]
	return _lathe(prof, 12, [2, 3, 8, 9])


static func _make_bottle() -> ArrayMesh:
	# along +Y: body, shoulder, neck. Instances turn it to lie along the rack
	var prof: Array = [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.055, 0.02), Vector2(0.055, 0.24), Vector2(0.03, 0.3), Vector2(0.02, 0.38), Vector2(0, 0.38)]
	return _lathe(prof, 7, [])


# A shallow arch ring hanging between two piers: semi-ellipse opening of `half_w` across and
# `rise` high, springing at y = 0 in its own space, thick ring, `depth` deep (Z).
static func _flat_arch(half_w: float, rise: float, thick: float, depth: float, seg: int = 12) -> ArrayMesh:
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for i in seg + 1:
		var a: float = PI - float(i) / float(seg) * PI
		var c: float = cos(a)
		var s: float = sin(a)
		inner.append(Vector2(half_w * c, rise * s))
		outer.append(Vector2((half_w + thick) * c, rise * s + thick))
	# take the ring down the jambs a little so its feet are buried in the piers
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zf: float = depth * 0.5
	var zb: float = -depth * 0.5
	var ctr := Vector3(0, -rise, 0)
	for i in inner.size() - 1:
		var a0 := Vector3(inner[i].x, inner[i].y, 0)
		var a1 := Vector3(inner[i + 1].x, inner[i + 1].y, 0)
		var b0 := Vector3(outer[i].x, outer[i].y, 0)
		var b1 := Vector3(outer[i + 1].x, outer[i + 1].y, 0)
		var f := Vector3(0, 0, zf)
		var b := Vector3(0, 0, zb)
		HellArena._quad(st, b0 + f, b1 + f, a1 + f, a0 + f, Vector3(0, 0, 1))
		HellArena._quad(st, a0 + b, a1 + b, b1 + b, b0 + b, Vector3(0, 0, -1))
		HellArena._quad(st, b0 + b, b1 + b, b1 + f, b0 + f, (b0 + b1) * 0.5 - ctr)
		HellArena._quad(st, a0 + f, a1 + f, a1 + b, a0 + b, ctr - (a0 + a1) * 0.5)
	return st.commit()


# ── Public: called from _kind_cellar ─────────────────────────────────────────

# Shallow arches joining every pier to its neighbours and to the walls, a corbel at the top
# of each pier, cobwebs in the corners. Same pier grid as _kind_cellar.
func build_vault() -> void:
	var piers_x: float = width * 0.22
	var half: float = width * 0.5
	var spring: float = ceil_h - 1.55
	var v: float = v0 + 8.0
	var rows: Array = []
	while v <= v1 - 6.0:
		rows.append(v)
		v += 8.0
	for zi in rows.size():
		var z: float = rows[zi]
		# across the hall: wall -> pier, pier -> pier, pier -> wall
		for s in [-1.0, 1.0]:
			_arch_x_xf.append(Transform3D(Basis.IDENTITY, Vector3(s * (piers_x + half) * 0.5 + (-s) * 0.0, spring, z)))
		_arch_x_xf.append(Transform3D(Basis.IDENTITY, Vector3(0, spring, z)))
		# along the pier rows
		if zi + 1 < rows.size():
			for s in [-1.0, 1.0]:
				_arch_z_xf.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(s * piers_x, spring, (z + rows[zi + 1]) * 0.5)))
		# corbels: a stepped flare under each pier cap
		for s in [-1.0, 1.0]:
			_stone_xf.append(Transform3D(Basis.from_scale(Vector3(1.9, 0.22, 1.9)), Vector3(s * piers_x, ceil_h - 0.75, z)))
			_stone_xf.append(Transform3D(Basis.from_scale(Vector3(1.6, 0.22, 1.6)), Vector3(s * piers_x, ceil_h - 0.97, z)))
		# cobwebs where the wall meets the ceiling and in the pier tops
		for s in [-1.0, 1.0]:
			if _rng.randf() < 0.8:
				_add_web(Vector3(s * (half - 0.05), ceil_h - 0.02, z + _rng.randf_range(-3.0, 3.0)), Vector3(-s, 0, 0), 1.5)
			if _rng.randf() < 0.6:
				_add_web(Vector3(s * piers_x + _rng.randf_range(-0.9, 0.9), ceil_h - 0.9, z + 0.95), Vector3(0, 0, -1), 1.1)
	# the back corners
	for s in [-1.0, 1.0]:
		_add_web(Vector3(s * (half - 0.05), ceil_h - 0.02, v0 + 0.5), Vector3(-s, 0, 0), 1.8)
		_add_web(Vector3(s * (half - 0.05), ceil_h - 0.02, v1 - 0.5), Vector3(-s, 0, 0), 1.8)


func _add_web(pos: Vector3, face: Vector3, size: float) -> void:
	# a quad hung in the corner, its (0,0) UV corner on the wall/ceiling join
	var basis := Basis.looking_at(-face, Vector3.UP)
	basis = basis * Basis(Vector3.BACK, _rng.randf_range(-0.2, 0.2)) * Basis.from_scale(Vector3(size, -size, 1.0))   # hangs down from the join
	_web_xf.append(Transform3D(basis, pos))


func add_rack(rx: float, rv: float, side: float) -> void:
	# bottles lying across the three shelves, some gone. Their necks point into the room.
	for row in 3:
		var y: float = 0.5 + float(row) * 0.62
		for k in 14:
			if _rng.randf() < 0.18:
				continue
			var z: float = rv - 1.4 + 0.2 * float(k) + 0.1
			# bottle lies along x: its +Y axis points into the room (-side)
			var b := Basis(Vector3(0, 0, 1), side * PI * 0.5)
			b = b * Basis(Vector3.UP, _rng.randf_range(-0.1, 0.1))
			_bottle_xf.append(Transform3D(b, Vector3(rx - side * 0.1, y, z)))
	# a few bottles knocked out and rolled on the floor
	if _rng.randf() < 0.4:
		var bz: float = rv + _rng.randf_range(-1.2, 1.2)
		var bx: float = rx - side * _rng.randf_range(0.9, 1.8)
		var b2 := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3(1, 0, 0), PI * 0.5)
		_bottle_xf.append(Transform3D(b2, Vector3(bx, 0.056, bz)))


func add_barrel(pos: Vector3, yaw: float) -> void:
	if _rng.randf() < 0.3:
		add_sack(pos + Vector3(_rng.randf_range(0.7, 1.1), 0.0, _rng.randf_range(-0.6, 0.6)))
	var sc: float = _rng.randf_range(0.92, 1.06)
	_barrel_xf.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sc, 1.0, sc)), Vector3(pos.x, 0.0, pos.z)))


func add_sack(pos: Vector3) -> void:
	var s: float = _rng.randf_range(0.5, 0.8)
	var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(s, s * 0.75, s * 0.9))
	_sack_xf.append(Transform3D(b, Vector3(pos.x, s * 0.32, pos.z)))


# Cloth, candles, goblets and a covered dish on the dinner table (table top at y = 0.9).
func dress_table(tx: float, tz: float) -> void:
	var cloth := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.95, 0.05, 5.3)
	cloth.mesh = cm
	cloth.material_override = _cloth
	add_child(cloth)
	cloth.position = Vector3(tx, 0.93, tz)
	for sx in [-1.0, 1.0]:
		var drape := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(0.04, 0.38, 4.9)
		drape.mesh = dm
		drape.material_override = _cloth
		add_child(drape)
		drape.position = Vector3(tx + sx * 0.97, 0.75, tz)
		drape.rotation.z = sx * 0.08
	for k in 3:
		var cz: float = tz + (float(k) - 1.0) * 1.7
		var candle := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.035
		cyl.bottom_radius = 0.04
		cyl.height = 0.22 - 0.06 * float(k % 2)
		cyl.radial_segments = 6
		candle.mesh = cyl
		candle.material_override = _candle_mat
		add_child(candle)
		candle.position = Vector3(tx, 0.95 + cyl.height * 0.5, cz)
		var flame := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.035
		sm.height = 0.14
		sm.radial_segments = 6
		sm.rings = 3
		flame.mesh = sm
		flame.material_override = _flame_mat
		add_child(flame)
		flame.position = Vector3(tx, 0.95 + cyl.height + 0.07, cz)
		_flames.append(flame)
	for k in 4:
		var gob := MeshInstance3D.new()
		var gc := CylinderMesh.new()
		gc.top_radius = 0.05
		gc.bottom_radius = 0.03
		gc.height = 0.14
		gc.radial_segments = 8
		gob.mesh = gc
		gob.material_override = _dish_mat
		add_child(gob)
		gob.position = Vector3(tx + (-0.55 if k % 2 == 0 else 0.55), 1.0, tz - 1.5 + float(k / 2) * 3.0 + 0.3)
	var dish := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 0.32
	dome.height = 0.5
	dome.radial_segments = 12
	dome.rings = 6
	dish.mesh = dome
	dish.material_override = _dish_mat
	add_child(dish)
	dish.position = Vector3(tx + 0.1, 1.0, tz + 0.4)


# Rubble at the foot of the stairs, snapped beams, a cold shaft of light and dust from the
# hole at the top. (sx, v0) is the stair's x and the back wall's z.
func dress_stairs(sx: float, sz0: float) -> void:
	for k in 26:
		var p := Vector3(sx + _rng.randf_range(-2.4, 3.2), 0.0, sz0 + _rng.randf_range(4.6, 8.0))
		var s := Vector3(_rng.randf_range(0.2, 0.75), _rng.randf_range(0.15, 0.5), _rng.randf_range(0.2, 0.7))
		var b := Basis.from_euler(Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4))) * Basis.from_scale(s)
		_rubble_xf.append(Transform3D(b, Vector3(p.x, s.y * 0.3, p.z)))
	# beams sticking out of the broken ceiling
	for k in 4:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.22, _rng.randf_range(2.2, 3.4))
		beam.mesh = bm
		beam.material_override = _wood
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
		beam.position = Vector3(sx + _rng.randf_range(-1.6, 1.8), ceil_h - _rng.randf_range(0.3, 1.0), sz0 + 1.6 + float(k) * 0.9)
		beam.rotation = Vector3(_rng.randf_range(-0.5, 0.2), _rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.2, 0.2))
	var src := Vector3(sx, ceil_h - 0.15, sz0 + 0.9)
	var dst := Vector3(sx + 3.0, 0.0, sz0 + 7.0)
	var dir: Vector3 = (dst - src).normalized()
	var length: float = src.distance_to(dst)
	var cone := CylinderMesh.new()
	cone.top_radius = 1.9
	cone.bottom_radius = 0.7
	cone.height = length
	cone.radial_segments = 12
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	_shaft_mat.set_shader_parameter("len", length)
	var shaft := MeshInstance3D.new()
	shaft.name = "StairShaft"
	shaft.mesh = cone
	shaft.material_override = _shaft_mat
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)
	shaft.position = (src + dst) * 0.5
	shaft.basis = Basis(Quaternion(Vector3.UP, dir))
	var sp := SpotLight3D.new()
	sp.name = "StairLight"
	sp.light_color = Color(0.5, 0.65, 1.0)
	sp.light_energy = 4.5
	sp.spot_range = 15.0
	sp.spot_angle = 38.0
	sp.shadow_enabled = false
	add_child(sp)
	sp.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), src)
	# dust hanging in the shaft
	var dust := CPUParticles3D.new()
	dust.name = "ShaftDust"
	dust.amount = 70
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1.4, 1.4, 1.4)
	dust.direction = Vector3.DOWN
	dust.spread = 180.0
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.15
	dust.gravity = Vector3(0, -0.04, 0)
	dust.scale_amount_min = 0.025
	dust.scale_amount_max = 0.06
	dust.color = Color(0.7, 0.8, 1.0, 0.55)
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.billboard_keep_scale = true
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.vertex_color_use_as_albedo = true
	q.material = qm
	dust.mesh = q
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	dust.position = (src + dst) * 0.5


# A pair of eyes in the dark at pos. They open as you come close, and shut again when you look.
func maybe_eyes(pos: Vector3) -> void:
	if _rng.randf() < 0.6:
		add_eyes(pos)


func add_eyes(pos: Vector3) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = _shader(EYE_SHADER)
	var sm := SphereMesh.new()
	sm.radius = 0.028
	sm.height = 0.056
	sm.radial_segments = 6
	sm.rings = 3
	for s in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = sm
		e.material_override = mat
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(e)
		e.position = pos + Vector3(0, 0, s * 0.1)
	_eyes.append({"mat": mat, "pos": pos, "ph": _rng.randf() * TAU, "open": 0.0})


# ── Finish: turn the collected instances into MultiMeshes ───────────────────

func finish() -> void:
	_flush(_barrel_mesh, _barrel_xf, _wood, "CellarBarrels")
	_flush(_bottle_mesh, _bottle_xf, _glass, "CellarBottles")
	_flush(_sack_mesh(), _sack_xf, _sack_mat, "CellarSacks")
	var bx := BoxMesh.new()
	bx.size = Vector3.ONE
	_flush(bx, _stone_xf, _brick, "CellarCorbels")
	_flush(bx, _rubble_xf, _brick, "CellarRubble")
	var half: float = width * 0.5
	var px: float = width * 0.22
	# wall -> pier arches
	var side_span: float = (half - px - 0.85) * 0.5
	var mid_span: float = px - 0.85
	var across_side: Array = []
	var across_mid: Array = []
	for xf in _arch_x_xf:
		var t: Transform3D = xf
		if absf(t.origin.x) < 0.01:
			across_mid.append(t)
		else:
			across_side.append(Transform3D(t.basis, Vector3(signf(t.origin.x) * (px + 0.85 + side_span), t.origin.y, t.origin.z)))
	_flush(_flat_arch(side_span, 0.9, 0.5, 0.9), across_side, _brick, "CellarArchesSide")
	_flush(_flat_arch(mid_span, 0.9, 0.5, 0.9), across_mid, _brick, "CellarArchesMid")
	_flush(_flat_arch(3.1, 0.8, 0.45, 0.9), _arch_z_xf, _brick, "CellarArchesRow")
	var web := QuadMesh.new()
	web.size = Vector2(1, 1)
	web.center_offset = Vector3(0.5, 0.5, 0)
	_flush(web, _web_xf, _web_mat, "CellarWebs")


var _sack_cache: SphereMesh
func _sack_mesh() -> SphereMesh:
	if _sack_cache == null:
		_sack_cache = SphereMesh.new()
		_sack_cache.radius = 0.5
		_sack_cache.height = 1.0
		_sack_cache.radial_segments = 8
		_sack_cache.rings = 5
	return _sack_cache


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
	for f in _flames:
		if is_instance_valid(f):
			var k: float = 1.0 + 0.18 * sin(_t * 11.0 + f.position.z * 3.0) + 0.1 * sin(_t * 23.0 + f.position.z)
			f.scale = Vector3(1.0, k, 1.0)
	if _eyes.is_empty() or _player == null or not is_instance_valid(_player):
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	for e in _eyes:
		var wp: Vector3 = _arena.to_global(e["pos"])
		var d: float = wp.distance_to(_player.global_position)
		var want: float = 0.0
		if d < 11.0 and d > 3.5:
			want = 1.0
			# they shut when you look straight at them
			if cam != null:
				var to: Vector3 = (wp - cam.global_position).normalized()
				if (-cam.global_transform.basis.z).dot(to) > 0.93 and d < 7.0:
					want = 0.0
		e["open"] = move_toward(float(e["open"]), want, delta * (3.0 if want > 0.0 else 8.0))
		var blink: float = 1.0 if fmod(_t * 0.37 + float(e["ph"]), 4.0) > 0.18 else 0.0
		(e["mat"] as ShaderMaterial).set_shader_parameter("glow", float(e["open"]) * blink * 0.35)
