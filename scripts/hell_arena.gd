extends Node3D

# The Breach, dressed as a ruined gothic cathedral under a red storm.
#
# Everything here is generated in code (no new textures or models), so the zip stays small.
# ArenaBuilder creates one of these, calls setup() before the Breach is built and build()
# when the Breach's own geometry goes in. All coordinates are local to the Arena node:
# x = across, z = along the halls, y = up, floor at y = 0.
#
#   - gothic arcades along both walls (blind arches glowing red below, ruined arches above)
#   - a cathedral at the far end: stairs, a three-ring portal, rose window, towers, and the
#     halo ring floating over a beam of light (the beam and halo flare when a wave is cleared)
#   - chains sagging across the hall, ruined towers outside the walls, embers and sparks
#   - an obsidian floor with a reflection of the gate in it
#   - the open space behind the stairs is sealed off with an invisible wall, so the playable
#     part of the hall stays the size the STAGES entry says (the gate plaza is extra length)
#
# Cheap on purpose: a handful of MultiMeshes (one draw call each), shaders do the glow, three
# real lights. quality 0 = lean (integrated GPUs), 1 = full.

# ── Shaders ──────────────────────────────────────────────────────────────────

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

# Black wet stone in big blocks (projected from world space, so instance scale never
# stretches it). Red light comes from three places: rim light from the sky, bounce from the
# floor on the lower parts, and the gate. Vertex colour green = 0 marks a lit window.
const STONE_SHADER := """
shader_type spatial;
uniform vec3 base_color : source_color = vec3(0.05, 0.04, 0.042);
uniform vec3 glow_color : source_color = vec3(1.0, 0.07, 0.035);
uniform float ground_y = 0.0;
uniform vec3 gate_pos = vec3(0.0);
uniform float gate_glow = 1.0;
uniform float flash = 0.0;
uniform float block = 1.7;
uniform float rim_strength = 0.45;
uniform float floor_bounce = 0.12;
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
		p = wp.xz;
	} else if (an.x > an.z) {
		p = wp.zy;
	} else {
		p = wp.xy;
	}
	float bh = block * 0.55;
	float row = floor(p.y / bh);
	float off = h21(vec2(row, 3.0)) * block;
	vec2 bp = vec2((p.x + off) / block, p.y / bh);
	vec2 bid = floor(bp);
	vec2 bf = fract(bp);
	float seam = min(min(bf.x, 1.0 - bf.x) * block, min(bf.y, 1.0 - bf.y) * bh);
	float mortar = 1.0 - smoothstep(0.03, 0.12, seam);
	float grain = vn(p * 2.3) * 0.6 + vn(p * 9.0) * 0.4;
	vec3 col = base_color * (0.5 + 0.9 * h21(bid + 7.0)) * (0.55 + 0.9 * grain);
	col *= 1.0 - 0.75 * mortar;
	float win = 1.0 - vcol.g;
	ALBEDO = mix(col, vec3(0.02, 0.0, 0.0), win);
	ROUGHNESS = mix(0.9, 0.5, win);

	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.4);
	float low = exp(-max(wp.y - ground_y, 0.0) * 0.1);
	vec3 to_gate = gate_pos - wp;
	float dg = max(length(to_gate), 0.001);
	float facing = clamp(dot(wn, to_gate / dg) * 0.5 + 0.5, 0.0, 1.0);
	float heat = fres * rim_strength + low * floor_bounce * (0.35 + 0.65 * mortar) + gate_glow * facing * exp(-dg * 0.05) * 0.16;
	vec3 em = glow_color * heat * (1.0 + flash * 1.4);
	float flick = 0.85 + 0.15 * sin(TIME * 7.0 + wp.x * 0.7 + wp.z * 1.3);
	em = mix(em, glow_color * 2.6 * flick, win);
	EMISSION = em;
}
"""

# Obsidian slabs with ember veins in the seams, blood pooled in the low spots, the summoning
# circle as a slow pulse, and a fake reflection of the gate (a column of light that runs
# along the hall to the stairs) because SSR only sees what is on screen.
const FLOOR_SHADER := """
shader_type spatial;
uniform vec3 gate_pos = vec3(0.0);
uniform vec2 axis_dir = vec2(0.0, 1.0);
uniform vec2 ritual_center = vec2(0.0);
uniform float ritual_on = 1.0;
uniform float gate_glow = 1.0;
uniform float flash = 0.0;
uniform float slab = 3.2;
varying vec3 wp;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	vec2 sp = p / slab;
	vec2 sid = floor(sp);
	vec2 sf = fract(sp);
	float seam = min(min(sf.x, 1.0 - sf.x), min(sf.y, 1.0 - sf.y)) * slab;
	float sl = h21(sid);
	float grain = vn(p * 1.7) * 0.6 + vn(p * 6.0) * 0.4;
	vec3 col = vec3(0.011, 0.009, 0.011) * (0.5 + 1.0 * sl) * (0.6 + 0.8 * grain);
	float groove = 1.0 - smoothstep(0.03, 0.14, seam);

	float cn = vn(p * 0.31) * 0.65 + vn(p * 0.9) * 0.35;
	float crack = (1.0 - smoothstep(0.0, 0.022, abs(cn - 0.5))) * smoothstep(0.42, 0.62, vn(p * 0.06 + 3.0));
	float pool_n = vn(p * 0.085 + 11.0) * 0.65 + vn(p * 0.33) * 0.35;
	float pool = smoothstep(0.56, 0.66, pool_n);

	ALBEDO = mix(col, vec3(0.1, 0.004, 0.004), pool * 0.85);
	ROUGHNESS = mix(0.2 - 0.08 * grain, 0.025, pool);
	SPECULAR = 0.85;

	vec3 red = vec3(1.0, 0.065, 0.03);
	float beat = 0.65 + 0.35 * sin(TIME * 1.3 + sl * 6.0);
	vec3 em = red * (groove * 0.05 + crack * 0.8 * beat);

	// The gate in the floor: a bright column down the middle of the hall, fading with distance.
	vec2 rel = p - gate_pos.xz;
	float along = -dot(rel, axis_dir);
	float lat = dot(rel, vec2(-axis_dir.y, axis_dir.x));
	float col_streak = exp(-lat * lat * 0.018) * exp(-max(along, 0.0) * 0.028) * step(-4.0, along);
	em += red * col_streak * (0.16 + 0.55 * pool) * gate_glow;
	em += red * exp(-max(along, 0.0) * 0.06) * 0.05 * gate_glow;

	vec2 rc = p - ritual_center;
	float d = length(rc);
	float ang = atan(rc.y, rc.x);
	float ring1 = 1.0 - smoothstep(0.0, 0.11, abs(d - 7.0));
	float ring2 = 1.0 - smoothstep(0.0, 0.07, abs(d - 5.2));
	float spokes = (1.0 - smoothstep(0.0, 0.05, abs(sin(ang * 4.0)))) * step(5.2, d) * step(d, 7.0);
	float sig = max(max(ring1, ring2), spokes) * ritual_on;
	em += red * sig * (0.55 + 0.45 * sin(TIME * 2.0 - d * 1.6)) * 0.9;

	EMISSION = em * (1.0 + flash * 1.2);
}
"""

# Glowing fill for the blind arches, the portal and the rose window: hot at the bottom,
# licked by slow flames.
const PORTAL_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec3 tint : source_color = vec3(1.0, 0.07, 0.035);
uniform float energy = 1.0;
uniform float speed = 0.35;
uniform float hot = 0.35;
//NOISE//
void fragment() {
	vec2 uv = UV;
	float low = uv.y;                       // UV.y is 1 at the bottom of the shape, 0 at the crown
	float n = vn(vec2(uv.x * 3.0, uv.y * 4.0 + TIME * speed)) * 0.6 + vn(vec2(uv.x * 8.0 + 3.0, uv.y * 9.0 + TIME * speed * 2.0)) * 0.4;
	float g = mix(0.18, 1.0, pow(low, 1.5)) * (0.55 + 0.9 * n);
	vec3 c = tint * g * energy;
	c = mix(c, vec3(1.0, 0.55, 0.35) * energy, pow(low, 7.0) * hot);
	ALBEDO = c;
}
"""

# The pillar of light from the gate up to the halo.
const BEAM_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(1.0, 0.06, 0.03);
uniform float strength = 2.2;
uniform float len = 40.0;
varying float t;
//NOISE//
void vertex() {
	t = VERTEX.y / len + 0.5;
}
void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(f, 1.4);
	float flow = vn(vec2(UV.x * 14.0, t * 9.0 - TIME * 0.9));
	ALBEDO = tint * strength * core * (0.55 + 0.9 * flow) * (1.0 - t * 0.55);
	ALPHA = 1.0;
}
"""

# A sheet of red energy across the stairs while the way is sealed.
const VEIL_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(1.0, 0.05, 0.03);
uniform float amount = 0.5;
varying vec3 lp;
//NOISE//
void vertex() {
	lp = VERTEX;
}
void fragment() {
	float n = vn(vec2(lp.x * 0.5 + TIME * 0.15, lp.y * 0.9 - TIME * 0.5)) * 0.6 + vn(vec2(lp.x * 1.7, lp.y * 2.3 - TIME * 1.1)) * 0.4;
	float edge = pow(1.0 - clamp(lp.y / 14.0 + 0.5, 0.0, 1.0), 1.6);
	ALBEDO = tint * amount * (0.15 + 1.2 * n) * (0.2 + edge);
	ALPHA = 1.0;
}
"""

const EMBER_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 c = UV - vec2(0.5);
	float a = smoothstep(0.5, 0.0, length(c));
	ALBEDO = COLOR.rgb * a * 2.0;
	ALPHA = COLOR.a;
}
"""

# ── Config (filled by setup) ─────────────────────────────────────────────────

var width: float = 42.0
var v0: float = 0.0
var v1: float = 50.0
var vp: float = 50.0             # where the playable part ends (the stairs start behind it)
var wall_top: float = 12.0
var wall_t: float = 4.0
var ground_y: float = 0.0
var quality: int = 1
var ring_tilt_deg: float = -24.0

var _rng := RandomNumberGenerator.new()
var _arena: Node3D
var _built: bool = false

var _stone: ShaderMaterial
var _floor_mat: ShaderMaterial
var _portal_mat: ShaderMaterial
var _rose_mat: ShaderMaterial
var _beam_mat: ShaderMaterial
var _veil_mat: ShaderMaterial
var _metal: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _gate_light: OmniLight3D
var _halo_light: OmniLight3D
var _halo_spin: Node3D
var _halo_pulse: Node3D
var _gate_xf: Transform3D

var _box_xf: Array = []
var _tower_xf: Array = []
var _arch_low_xf: Array = []
var _arch_up_xf: Array = []
var _fill_xf: Array = []
var _chain_xf: Array = []

var _sky_mat: ShaderMaterial
var _env: Environment
var _t: float = 0.0
var _flare: float = 0.0          # 1 right after a wave is cleared, fades out
var _flash: float = 0.0          # lightning
var _flash_timer: float = 4.0
var _calm: bool = true


# ── Public ───────────────────────────────────────────────────────────────────

func setup(arena: Node3D, w: float, z0: float, z1: float, z_play_end: float, top: float, wall_thickness: float, ground: float, seed_value: int, q: int) -> void:
	_arena = arena
	width = w
	v0 = z0
	v1 = z1
	vp = z_play_end
	wall_top = top
	wall_t = wall_thickness
	ground_y = ground
	quality = q
	_rng.seed = seed_value + 4242
	name = "HellArena"
	arena.add_child(self)
	_make_materials()


func stone_material() -> ShaderMaterial:
	return _stone


func floor_material(centre_local: Vector3) -> ShaderMaterial:
	var wc: Vector3 = _arena.to_global(centre_local)
	_floor_mat.set_shader_parameter("ritual_center", Vector2(wc.x, wc.z))
	return _floor_mat


# World position of the gate, for anything that wants to glow toward it.
func gate_world() -> Vector3:
	return _arena.to_global(Vector3(0.0, 7.0, v1 - 3.0))


func set_active(on: bool) -> void:
	visible = on
	set_process(on)


# The sky shader and environment, so lightning can flash them.
func attach_sky(sky_mat: ShaderMaterial, env: Environment) -> void:
	_sky_mat = sky_mat
	_env = env


# Wave cleared = the gate flares, the veil thins out. Wave started = it calms again.
func connect_spawner(spawner: Node) -> void:
	if spawner.has_signal("wave_cleared"):
		spawner.connect("wave_cleared", Callable(self, "_on_wave_cleared"))
	if spawner.has_signal("wave_started"):
		spawner.connect("wave_started", Callable(self, "_on_wave_started"))


func build() -> void:
	if _built:
		return
	_built = true
	_build_arcades()
	_build_facade()
	_build_halo()
	_build_outer_towers()
	_build_chains()
	_build_seal()
	_build_lights()
	_build_particles()
	_flush_multimeshes()


# Cover for the arena: broken columns, sarcophagi, standing arch ruins. Same boxes as before
# for collision, gothic silhouettes on top. size = (width, height, depth) of the collider.
func add_cover(kind: String, pos: Vector3, size: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.name = kind
	_arena.add_child(body)
	body.position = Vector3(pos.x, 0.0, pos.z)
	body.rotation.y = yaw
	match kind:
		"column":
			_cover_collider(body, Vector3(size.x, size.y, size.x), size.y * 0.5 - 0.1)
			var shaft := CylinderMesh.new()
			shaft.top_radius = size.x * 0.42
			shaft.bottom_radius = size.x * 0.48
			shaft.height = size.y
			shaft.radial_segments = 8
			shaft.rings = 1
			_cover_mesh(body, shaft, Vector3(0, size.y * 0.5 - 0.1, 0))
			_cover_mesh(body, _box(Vector3(size.x * 1.35, 0.7, size.x * 1.35)), Vector3(0, 0.25, 0))
			_cover_mesh(body, _box(Vector3(size.x * 1.25, 0.5, size.x * 1.25)), Vector3(0, size.y - 0.6, 0))
			var shard := _box(Vector3(size.x * 0.55, size.y * 0.18, size.x * 0.5))
			var mi := _cover_mesh(body, shard, Vector3(size.x * 0.2, size.y + 0.1, 0))
			mi.rotation = Vector3(0.0, 0.5, 0.35)
		"sarcophagus":
			_cover_collider(body, size, size.y * 0.5 - 0.1)
			_cover_mesh(body, _box(Vector3(size.x, size.y * 0.7, size.z)), Vector3(0, size.y * 0.35 - 0.1, 0))
			var lid := _cover_mesh(body, _box(Vector3(size.x * 1.08, size.y * 0.3, size.z * 1.12)), Vector3(0, size.y * 0.85 - 0.1, 0))
			lid.rotation.z = 0.04
			# a thin glowing seam where the lid meets the base
			var seam := MeshInstance3D.new()
			seam.mesh = _box(Vector3(size.x * 1.02, 0.07, size.z * 1.02))
			seam.material_override = _rose_mat
			seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(seam)
			seam.position = Vector3(0, size.y * 0.7 - 0.1, 0)
		_:
			# a standing arch ruin: two jambs with collision, the arch above is for show
			var hw: float = size.x * 0.5
			var jamb_w: float = 1.3
			var spring: float = size.y * 0.55
			for s in [-1.0, 1.0]:
				var shape := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(jamb_w, spring, size.z)
				shape.shape = bs
				shape.position = Vector3(s * (hw - jamb_w * 0.5), spring * 0.5 - 0.1, 0)
				body.add_child(shape)
			var frame := MeshInstance3D.new()
			frame.mesh = _arch_frame(hw - jamb_w, spring, jamb_w, size.z, 8)
			frame.material_override = _stone
			frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(frame)
			frame.position = Vector3(0, -0.1, 0)


# ── Materials ────────────────────────────────────────────────────────────────

func _shader(code: String) -> Shader:
	var s := Shader.new()
	s.code = code.replace("//NOISE//", NOISE_GLSL)
	return s


func _make_materials() -> void:
	var gate: Vector3 = gate_world()
	var fwd: Vector3 = (_arena.global_transform.basis * Vector3(0, 0, 1)).normalized()

	_stone = ShaderMaterial.new()
	_stone.shader = _shader(STONE_SHADER)
	_stone.set_shader_parameter("ground_y", _arena.global_position.y)
	_stone.set_shader_parameter("gate_pos", gate)

	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = _shader(FLOOR_SHADER)
	_floor_mat.set_shader_parameter("gate_pos", gate)
	_floor_mat.set_shader_parameter("axis_dir", Vector2(fwd.x, fwd.z).normalized())

	_portal_mat = ShaderMaterial.new()
	_portal_mat.shader = _shader(PORTAL_SHADER)
	_portal_mat.set_shader_parameter("energy", 0.9)

	_rose_mat = ShaderMaterial.new()
	_rose_mat.shader = _portal_mat.shader
	_rose_mat.set_shader_parameter("energy", 2.2)
	_rose_mat.set_shader_parameter("speed", 0.6)

	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = _shader(BEAM_SHADER)

	_veil_mat = ShaderMaterial.new()
	_veil_mat.shader = _shader(VEIL_SHADER)

	_metal = StandardMaterial3D.new()
	_metal.albedo_color = Color(0.05, 0.04, 0.04)
	_metal.metallic = 0.85
	_metal.roughness = 0.38

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = Color(1.0, 0.1, 0.05) * 3.2


# ── Mesh generators ──────────────────────────────────────────────────────────

# A quad whose winding is fixed up so it faces `hint`. Normal is set explicitly.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3, col: Color = Color(1, 1, 1, 1)) -> void:
	var n: Vector3 = Plane(a, b, c).normal
	if n.dot(hint) < 0.0:
		var tmp: Vector3 = b
		b = d
		d = tmp
		n = -n
	for v in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(v)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, hint: Vector3, col: Color = Color(1, 1, 1, 1)) -> void:
	var n: Vector3 = Plane(a, b, c).normal
	if n.dot(hint) < 0.0:
		var tmp: Vector3 = b
		b = c
		c = tmp
		n = -n
	for v in [a, b, c]:
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(v)


static func _box_faces(st: SurfaceTool, ctr: Vector3, size: Vector3, col: Color = Color(1, 1, 1, 1)) -> void:
	var h: Vector3 = size * 0.5
	for ax in 3:
		for sgn in [-1.0, 1.0]:
			var nrm := Vector3.ZERO
			nrm[ax] = sgn
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = 1.0
			var c: Vector3 = ctr + nrm * h[ax]
			var du: Vector3 = u * h[(ax + 1) % 3]
			var dv: Vector3 = v * h[(ax + 2) % 3]
			_quad(st, c - du - dv, c + du - dv, c + du + dv, c - du + dv, nrm, col)


static func _box(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm


# Outline of an equilateral pointed arch: up the left jamb, over the top, down the right.
static func _arch_outline(half_w: float, spring_y: float, seg: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(Vector2(-half_w, 0.0))
	pts.append(Vector2(-half_w, spring_y))
	var r: float = half_w * 2.0
	for i in range(1, seg + 1):
		var th: float = PI - float(i) / float(seg) * (PI / 3.0)
		pts.append(Vector2(half_w + r * cos(th), spring_y + r * sin(th)))
	for i in range(1, seg + 1):
		var th2: float = PI / 3.0 - float(i) / float(seg) * (PI / 3.0)
		pts.append(Vector2(-half_w + r * cos(th2), spring_y + r * sin(th2)))
	pts.append(Vector2(half_w, 0.0))
	return pts


# The stone ring round an arched opening. Opening is half_w wide each side, jambs spring_y
# tall, the ring is ring_t thick and depth deep. The opening plane is XY, depth along Z.
static func _arch_frame(half_w: float, spring_y: float, ring_t: float, depth: float, seg: int = 10) -> ArrayMesh:
	var inner: PackedVector2Array = _arch_outline(half_w, spring_y, seg)
	var outer: PackedVector2Array = _arch_outline(half_w + ring_t, spring_y, seg)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zf: float = depth * 0.5
	var zb: float = -depth * 0.5
	var centre := Vector3(0.0, spring_y * 0.6, 0.0)
	for i in inner.size() - 1:
		var a0 := Vector3(inner[i].x, inner[i].y, 0.0)
		var a1 := Vector3(inner[i + 1].x, inner[i + 1].y, 0.0)
		var b0 := Vector3(outer[i].x, outer[i].y, 0.0)
		var b1 := Vector3(outer[i + 1].x, outer[i + 1].y, 0.0)
		_quad(st, b0 + Vector3(0, 0, zf), b1 + Vector3(0, 0, zf), a1 + Vector3(0, 0, zf), a0 + Vector3(0, 0, zf), Vector3(0, 0, 1))
		_quad(st, a0 + Vector3(0, 0, zb), a1 + Vector3(0, 0, zb), b1 + Vector3(0, 0, zb), b0 + Vector3(0, 0, zb), Vector3(0, 0, -1))
		var mid_o: Vector3 = (b0 + b1) * 0.5
		var mid_i: Vector3 = (a0 + a1) * 0.5
		_quad(st, b0 + Vector3(0, 0, zb), b1 + Vector3(0, 0, zb), b1 + Vector3(0, 0, zf), b0 + Vector3(0, 0, zf), mid_o - centre)
		_quad(st, a0 + Vector3(0, 0, zf), a1 + Vector3(0, 0, zf), a1 + Vector3(0, 0, zb), a0 + Vector3(0, 0, zb), centre - mid_i)
	return st.commit()


# Flat pointed-arch shape with UVs (x 0..1 across, y 0 at the top .. 1 at the bottom).
static func _arch_fill(half_w: float, spring_y: float, seg: int = 10) -> ArrayMesh:
	var pts: PackedVector2Array = _arch_outline(half_w, spring_y, seg)
	var apex: float = spring_y + half_w * 1.7320508
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector2(0.0, spring_y * 0.6)
	for i in pts.size():
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[(i + 1) % pts.size()]
		for q in [c, p0, p1]:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(Vector2(q.x / (2.0 * half_w) + 0.5, 1.0 - q.y / apex))
			st.add_vertex(Vector3(q.x, q.y, 0.0))
	# triangles above are not guaranteed clockwise from +z: fix per triangle
	var mesh: ArrayMesh = st.commit()
	return _fix_fill_winding(mesh)


static func _fix_fill_winding(mesh: ArrayMesh) -> ArrayMesh:
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i: int = 0
	while i + 2 < verts.size():
		var a: Vector3 = verts[i]
		var b: Vector3 = verts[i + 1]
		var c: Vector3 = verts[i + 2]
		var ua: Vector2 = uvs[i]
		var ub: Vector2 = uvs[i + 1]
		var uc: Vector2 = uvs[i + 2]
		if Plane(a, b, c).normal.z < 0.0:
			var tv: Vector3 = b
			b = c
			c = tv
			var tu: Vector2 = ub
			ub = uc
			uc = tu
		for pair in [[a, ua], [b, ub], [c, uc]]:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(pair[1])
			st.add_vertex(pair[0])
		i += 3
	return st.commit()


# One lit lancet window on a tower face, built in the face's own plane.
static func _window(st: SurfaceTool, origin: Vector3, right: Vector3, nrm: Vector3, half_w: float, spring: float) -> void:
	var pts: PackedVector2Array = _arch_outline(half_w, spring, 5)
	var c2 := Vector2(0.0, spring * 0.6)
	var flag := Color(1.0, 0.0, 0.0, 1.0)
	var o: Vector3 = origin + nrm * 0.003
	for i in pts.size():
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[(i + 1) % pts.size()]
		_tri(st, o + right * c2.x + Vector3.UP * c2.y, o + right * p0.x + Vector3.UP * p0.y, o + right * p1.x + Vector3.UP * p1.y, nrm, flag)


# Unit tower: x,z in -0.5..0.5, shaft from y 0 to 1, cornice, pyramid roof up to 1.5, four
# corner pinnacles, lit lancet windows. Instances scale it (width, height, depth).
static func _tower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box_faces(st, Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0))
	_box_faces(st, Vector3(0, 0.6, 0), Vector3(1.1, 0.025, 1.1))
	_box_faces(st, Vector3(0, 0.99, 0), Vector3(1.18, 0.05, 1.18))
	# roof
	var base_y: float = 1.015
	var apex := Vector3(0, 1.55, 0)
	var rh: float = 0.59
	var corners: Array = [Vector3(-rh, base_y, -rh), Vector3(rh, base_y, -rh), Vector3(rh, base_y, rh), Vector3(-rh, base_y, rh)]
	for i in 4:
		var c0: Vector3 = corners[i]
		var c1: Vector3 = corners[(i + 1) % 4]
		var mid: Vector3 = (c0 + c1) * 0.5
		_tri(st, c0, c1, apex, Vector3(mid.x, 0.4, mid.z))
	# pinnacles
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pc := Vector3(sx * 0.55, 1.03, sz * 0.55)
			_box_faces(st, pc + Vector3(0, 0.07, 0), Vector3(0.1, 0.14, 0.1))
			var pa := pc + Vector3(0, 0.34, 0)
			var pb: Array = [pc + Vector3(-0.05, 0.14, -0.05), pc + Vector3(0.05, 0.14, -0.05), pc + Vector3(0.05, 0.14, 0.05), pc + Vector3(-0.05, 0.14, 0.05)]
			for k in 4:
				var q0: Vector3 = pb[k]
				var q1: Vector3 = pb[(k + 1) % 4]
				_tri(st, q0, q1, pa, Vector3(((q0 + q1) * 0.5).x - pc.x, 0.3, ((q0 + q1) * 0.5).z - pc.z))
	# windows on all four faces: two in the upper row, one low
	var faces: Array = [[Vector3(0, 0, 0.5), Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, 0, -0.5), Vector3(-1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0.5, 0, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)], [Vector3(-0.5, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]]
	for f in faces:
		var fo: Vector3 = f[0]
		var fr: Vector3 = f[1]
		var fn: Vector3 = f[2]
		for wx in [-0.22, 0.22]:
			_window(st, fo + fr * wx + Vector3(0, 0.62, 0), fr, fn, 0.075, 0.17)
		_window(st, fo + Vector3(0, 0.14, 0), fr, fn, 0.075, 0.17)
	return st.commit()


# Flat ring with thickness (the plate of the halo).
static func _annulus(r_in: float, r_out: float, thick: float, seg: int = 64) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hy: float = thick * 0.5
	for i in seg:
		var a0: float = float(i) / float(seg) * TAU
		var a1: float = float(i + 1) / float(seg) * TAU
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var mid: Vector3 = (d0 + d1) * 0.5
		_quad(st, d0 * r_out + Vector3(0, hy, 0), d1 * r_out + Vector3(0, hy, 0), d1 * r_in + Vector3(0, hy, 0), d0 * r_in + Vector3(0, hy, 0), Vector3.UP)
		_quad(st, d0 * r_out + Vector3(0, -hy, 0), d1 * r_out + Vector3(0, -hy, 0), d1 * r_in + Vector3(0, -hy, 0), d0 * r_in + Vector3(0, -hy, 0), Vector3.DOWN)
		_quad(st, d0 * r_out + Vector3(0, hy, 0), d1 * r_out + Vector3(0, hy, 0), d1 * r_out + Vector3(0, -hy, 0), d0 * r_out + Vector3(0, -hy, 0), mid)
		_quad(st, d0 * r_in + Vector3(0, hy, 0), d1 * r_in + Vector3(0, hy, 0), d1 * r_in + Vector3(0, -hy, 0), d0 * r_in + Vector3(0, -hy, 0), -mid)
	return st.commit()


# ── Small scene helpers ──────────────────────────────────────────────────────

func _mi(mesh: Mesh, mat: Material, xf: Transform3D, node_name: String, parent: Node = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = node_name
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(m)
	m.transform = xf
	return m


func _cover_collider(body: StaticBody3D, size: Vector3, y: float) -> void:
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	shape.position = Vector3(0, y, 0)
	body.add_child(shape)


func _cover_mesh(body: StaticBody3D, mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _stone
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(m)
	m.position = pos
	return m


func _flush_multimesh(mesh: Mesh, xfs: Array, mat: Material, node_name: String) -> void:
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
	# the AABB of a MultiMesh covers every instance: tell the engine it is huge so nothing pops
	mmi.custom_aabb = AABB(Vector3(-200, -20, v0 - 150), Vector3(400, 160, v1 - v0 + 320))
	add_child(mmi)


func _flush_multimeshes() -> void:
	_flush_multimesh(_box(Vector3.ONE), _box_xf, _stone, "HellBlocks")
	_flush_multimesh(_tower_mesh(), _tower_xf, _stone, "HellTowers")
	_flush_multimesh(_arch_frame(3.3, 5.2, 0.7, 0.7, 8), _arch_low_xf, _stone, "HellArchesLow")
	_flush_multimesh(_arch_frame(4.5, 13.0, 1.0, 2.4, 10), _arch_up_xf, _stone, "HellArchesUp")
	_flush_multimesh(_arch_fill(3.3, 5.2, 8), _fill_xf, _portal_mat, "HellArchGlow")
	var link := TorusMesh.new()
	link.inner_radius = 0.09
	link.outer_radius = 0.26
	link.rings = 8
	link.ring_segments = 5
	_flush_multimesh(link, _chain_xf, _metal, "HellChains")


func _box_inst(ctr: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	_box_xf.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), ctr))


# ── Arcades along the walls ──────────────────────────────────────────────────

func _build_arcades() -> void:
	var hw: float = width * 0.5
	var pitch: float = 11.0
	var len: float = v1 - v0
	var bays: int = int(floor(len / pitch))
	var z_first: float = v0 + (len - float(bays) * pitch) * 0.5 + pitch * 0.5
	var up_arch: Array = []        # per side: which bays carry an upper arch
	for si in 2:
		var a: Array = []
		for b in bays:
			a.append(_rng.randf() < 0.74)
		up_arch.append(a)

	for si in 2:
		var s: float = -1.0 if si == 0 else 1.0
		var yaw: float = -s * PI * 0.5
		# base and cornice runs the full length of the wall
		_box_inst(Vector3(s * (hw - 0.45), 0.35, (v0 + v1) * 0.5), Vector3(0.9, 0.7, len), 0.0)
		_box_inst(Vector3(s * (hw - 0.7), wall_top - 0.4, (v0 + v1) * 0.5), Vector3(1.4, 0.8, len), 0.0)
		# the wall top is a broad ledge the ruined upper arcade stands on
		_box_inst(Vector3(s * (hw + wall_t * 0.5), wall_top + 0.2, (v0 + v1) * 0.5), Vector3(wall_t + 0.6, 0.6, len + wall_t), 0.0)

		for b in bays:
			var zc: float = z_first + float(b) * pitch
			var near_facade: bool = zc > v1 - 13.0
			if not near_facade:
				_arch_low_xf.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(s * (hw - 0.3), 0.0, zc)))
				_fill_xf.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(s * (hw - 0.06), 0.0, zc)))
			# upper arcade
			if bool(up_arch[si][b]):
				var sy: float = _rng.randf_range(0.86, 1.12)
				_arch_up_xf.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1.0, sy, 1.0)), Vector3(s * (hw + wall_t * 0.5), wall_top + 0.3, zc)))
		# piers on the bay boundaries: tall where an arch rests on them, broken stubs elsewhere
		for b in bays + 1:
			var zb: float = z_first + (float(b) - 0.5) * pitch
			if zb > v1 - 11.0:
				continue
			var has_arch: bool = (b > 0 and bool(up_arch[si][b - 1])) or (b < bays and bool(up_arch[si][b]))
			var ph: float = 13.6 if has_arch else _rng.randf_range(3.0, 12.0)
			_box_inst(Vector3(s * (hw + wall_t * 0.5), wall_top + 0.3 + ph * 0.5, zb), Vector3(2.7, ph, 2.2))
			# lower pier, flush with the wall face, carries the blind arches
			_box_inst(Vector3(s * (hw - 0.6), wall_top * 0.5 - 0.1, zb), Vector3(1.2, wall_top - 0.8, 2.2))


# ── The cathedral at the far end ─────────────────────────────────────────────

func _build_facade() -> void:
	var hw: float = width * 0.5
	var zf: float = v1                      # inner face of the front wall
	var landing: float = 5.0

	# stairs (for show: the invisible wall at vp keeps everyone off them)
	var steps: int = 9
	var run: float = 1.35
	var z_s0: float = zf - 3.0 - float(steps) * run
	for k in steps:
		var top_y: float = 0.55 * float(k + 1)
		_box_inst(Vector3(0, top_y * 0.5 - 0.05, z_s0 + (float(k) + 0.5) * run), Vector3(17.0, top_y + 0.1, run))
	_box_inst(Vector3(0, landing * 0.5 - 0.05, zf - 1.5), Vector3(17.0, landing + 0.1, 3.0))
	# balustrade blocks either side of the stairs
	for s in [-1.0, 1.0]:
		_box_inst(Vector3(s * 8.9, 1.6, z_s0 + float(steps) * run * 0.5), Vector3(1.0, 3.2, float(steps) * run))

	# portal: three receding arch frames and the glow behind them
	var rings: Array = [[4.0, 0.8, 1.2], [4.8, 1.0, 1.6], [5.8, 1.3, 2.2]]
	var z_frame: float = zf - 3.0
	for i in rings.size():
		var rr: Array = rings[i]
		_mi(_arch_frame(float(rr[0]), 10.0, float(rr[1]), float(rr[2]), 12), _stone, Transform3D(Basis.IDENTITY, Vector3(0, landing, z_frame - float(i) * 0.2)), "Portal%d" % i)
	_mi(_arch_fill(4.0, 10.0, 12), _portal_mat, Transform3D(Basis.IDENTITY, Vector3(0, landing, zf - 2.2)), "PortalGlow")

	# the facade itself: a broad central tower, wings, two big towers and two turrets
	_tower_xf.append(Transform3D(Basis.from_scale(Vector3(14.0, 40.0, 8.0)), Vector3(0, 0, zf + 2.5)))
	for s in [-1.0, 1.0]:
		_box_inst(Vector3(s * 8.6, 15.0, zf - 1.4), Vector3(4.6, 30.0, 2.8))
		var big_h: float = 54.0 if s < 0.0 else 43.0
		_tower_xf.append(Transform3D(Basis.from_scale(Vector3(10.0, big_h, 10.0)), Vector3(s * 15.2, 0, zf - 6.0)))
		_tower_xf.append(Transform3D(Basis.from_scale(Vector3(4.2, 31.0, 4.2)), Vector3(s * 9.6, 0, zf - 3.4)))

	# rose window above the portal
	var rose := Node3D.new()
	rose.name = "RoseWindow"
	add_child(rose)
	rose.position = Vector3(0, 27.0, zf - 1.45)
	var disc := CylinderMesh.new()
	disc.top_radius = 3.1
	disc.bottom_radius = 3.1
	disc.height = 0.05
	disc.radial_segments = 32
	disc.rings = 1
	var disc_mi := _mi(disc, _rose_mat, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), "RoseGlow", rose)
	disc_mi.mesh = disc
	var rose_ring := TorusMesh.new()
	rose_ring.inner_radius = 3.0
	rose_ring.outer_radius = 3.7
	rose_ring.rings = 32
	rose_ring.ring_segments = 8
	_mi(rose_ring, _stone, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, -0.05)), "RoseRing", rose)
	for k in 8:
		var sp := _box(Vector3(0.22, 6.1, 0.22))
		_mi(sp, _stone, Transform3D(Basis(Vector3(0, 0, 1), float(k) * PI / 8.0), Vector3(0, 0, -0.1)), "RoseSpoke%d" % k, rose)

	# the beam from the portal's crown to the halo, running up the face of the tower
	var beam := CylinderMesh.new()
	beam.top_radius = 0.18
	beam.bottom_radius = 1.5
	beam.height = 38.0
	beam.radial_segments = 14
	beam.rings = 1
	beam.cap_top = false
	beam.cap_bottom = false
	_beam_mat.set_shader_parameter("len", 38.0)
	_mi(beam, _beam_mat, Transform3D(Basis.IDENTITY, Vector3(0, 22.0 + 19.0, zf - 2.0)), "Beam")


# ── The halo ─────────────────────────────────────────────────────────────────

func _build_halo() -> void:
	var zf: float = v1
	var centre := Vector3(0, 58.0, zf - 2.0)
	_halo_spin = Node3D.new()
	_halo_spin.name = "HaloPlate"
	add_child(_halo_spin)
	_halo_spin.position = centre
	_halo_spin.rotation_degrees = Vector3(ring_tilt_deg, 0, 0)
	var plate := Node3D.new()
	_halo_spin.add_child(plate)
	_mi(_annulus(9.5, 19.0, 1.4, 72), _stone, Transform3D.IDENTITY, "Plate", plate)
	# carved notches on the plate catch the glow
	for k in 24:
		var a: float = float(k) / 24.0 * TAU
		var tooth := _box(Vector3(0.5, 1.8, 2.4))
		_mi(tooth, _stone, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 19.4, 0, sin(a) * 19.4)), "Tooth%d" % k, plate)
	_halo_pulse = Node3D.new()
	_halo_pulse.name = "HaloRing"
	_halo_spin.add_child(_halo_pulse)
	var glow := TorusMesh.new()
	glow.inner_radius = 7.55
	glow.outer_radius = 7.85
	glow.rings = 64
	glow.ring_segments = 6
	_mi(glow, _ring_mat, Transform3D.IDENTITY, "GlowRing", _halo_pulse)
	var glow2 := TorusMesh.new()
	glow2.inner_radius = 8.6
	glow2.outer_radius = 8.7
	glow2.rings = 64
	glow2.ring_segments = 4
	_mi(glow2, _ring_mat, Transform3D.IDENTITY, "GlowRingOuter", _halo_pulse)


# ── Towers outside the walls ─────────────────────────────────────────────────

func _build_outer_towers() -> void:
	var hw: float = width * 0.5
	var near: int = 16 if quality > 0 else 8
	for i in near:
		var s: float = -1.0 if i % 2 == 0 else 1.0
		var x: float = s * (hw + wall_t + _rng.randf_range(6.0, 34.0))
		var z: float = _rng.randf_range(v0 - 50.0, v1 - 12.0)
		var w: float = _rng.randf_range(7.0, 15.0)
		var h: float = _rng.randf_range(34.0, 78.0) + 12.0
		var tilt := Basis.from_euler(Vector3(_rng.randf_range(-0.025, 0.025), 0.0, _rng.randf_range(-0.025, 0.025)))
		_tower_xf.append(Transform3D(tilt * Basis.from_scale(Vector3(w, h, w * _rng.randf_range(0.7, 1.1))), Vector3(x, -12.0, z)))
	# a crowd behind the cathedral, so the skyline behind it is spires and not sky
	var far: int = 10 if quality > 0 else 5
	for i in far:
		var x2: float = _rng.randf_range(-62.0, 62.0)
		var z2: float = v1 + _rng.randf_range(14.0, 90.0)
		var w2: float = _rng.randf_range(8.0, 16.0)
		var h2: float = _rng.randf_range(60.0, 110.0)
		_tower_xf.append(Transform3D(Basis.from_scale(Vector3(w2, h2, w2 * 0.9)), Vector3(x2, -12.0, z2)))
	# and a few behind the way you came in
	for i in 5:
		var s3: float = -1.0 if i % 2 == 0 else 1.0
		_tower_xf.append(Transform3D(Basis.from_scale(Vector3(11.0, _rng.randf_range(45.0, 70.0), 10.0)), Vector3(s3 * _rng.randf_range(8.0, 40.0), -12.0, v0 - _rng.randf_range(20.0, 70.0))))


# ── Chains ───────────────────────────────────────────────────────────────────

func _add_chain(a: Vector3, b: Vector3, sag: float) -> void:
	var length: float = a.distance_to(b) + sag * 1.4
	var n: int = int(length / 0.4)
	var prev: Vector3 = a
	for i in n:
		var t: float = float(i) / float(n)
		var t2: float = float(i + 1) / float(n)
		var p: Vector3 = a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0)
		var p2: Vector3 = a.lerp(b, t2) + Vector3(0, -sag * 4.0 * t2 * (1.0 - t2), 0)
		var tan: Vector3 = (p2 - p).normalized()
		var side: Vector3 = tan.cross(Vector3.UP)
		if side.length() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized()
		var nrm: Vector3 = side if i % 2 == 0 else tan.cross(side).normalized()
		var bz: Vector3 = tan.cross(nrm).normalized()
		var basis := Basis(tan * 1.45, nrm, bz)
		_chain_xf.append(Transform3D(basis, p))
		prev = p


func _build_chains() -> void:
	var hw: float = width * 0.5
	# across the hall, between the ruined arcades
	var spans: Array = [0.22, 0.5, 0.78]
	if quality == 0:
		spans = [0.5]
	for f in spans:
		var zc: float = lerpf(v0, vp, float(f))
		_add_chain(Vector3(-hw - 1.0, 24.0, zc), Vector3(hw + 1.0, 24.0, zc + 3.0), 5.5)
	# long swoops from the facade towers to the far wall tops and outside
	_add_chain(Vector3(-15.2, 40.0, v1 - 6.0), Vector3(hw + 2.0, 26.0, v1 - 48.0), 9.0)
	_add_chain(Vector3(15.2, 33.0, v1 - 6.0), Vector3(-hw - 2.0, 26.0, v1 - 52.0), 8.0)
	if quality > 0:
		_add_chain(Vector3(hw + 20.0, 46.0, v0 + 20.0), Vector3(-15.2, 44.0, v1 - 6.0), 16.0)
		_add_chain(Vector3(-hw - 18.0, 40.0, v0 + 6.0), Vector3(15.2, 36.0, v1 - 6.0), 14.0)


# ── Seal ─────────────────────────────────────────────────────────────────────

func _build_seal() -> void:
	var hw: float = width * 0.5
	var body := StaticBody3D.new()
	body.name = "GateSeal"
	add_child(body)
	body.position = Vector3(0, 0, vp + 0.5)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width + 2.0, 80.0, 1.0)
	shape.shape = bs
	shape.position = Vector3(0, 28.0, 0)
	body.add_child(shape)
	var veil := QuadMesh.new()
	veil.size = Vector2(width - 0.5, 14.0)
	_mi(veil, _veil_mat, Transform3D(Basis.IDENTITY, Vector3(0, 7.0, vp + 0.3)), "Veil")
	# a line of light where the floor ends
	var line := _box(Vector3(width - 0.5, 0.05, 0.35))
	_mi(line, _ring_mat, Transform3D(Basis.IDENTITY, Vector3(0, 0.1, vp + 0.2)), "SealLine")


# ── Lights ───────────────────────────────────────────────────────────────────

func _build_lights() -> void:
	_gate_light = OmniLight3D.new()
	_gate_light.name = "GateLight"
	_gate_light.light_color = Color(1.0, 0.1, 0.04)
	_gate_light.omni_range = 46.0
	_gate_light.omni_attenuation = 1.1
	_gate_light.light_energy = 2.6
	_gate_light.shadow_enabled = false
	add_child(_gate_light)
	_gate_light.position = Vector3(0, 8.0, v1 - 9.0)
	_halo_light = OmniLight3D.new()
	_halo_light.name = "HaloLight"
	_halo_light.light_color = Color(1.0, 0.08, 0.04)
	_halo_light.omni_range = 60.0
	_halo_light.omni_attenuation = 1.0
	_halo_light.light_energy = 2.4
	_halo_light.shadow_enabled = false
	add_child(_halo_light)
	_halo_light.position = Vector3(0, 52.0, v1 - 6.0)


# ── Particles ────────────────────────────────────────────────────────────────

func _ember_emitter(amount: int, life: float, size: float, box: Vector3, centre: Vector3, vel: Vector2, dir: Vector3, grav: Vector3, node_name: String) -> void:
	var p := CPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = dir
	p.spread = 35.0
	p.initial_velocity_min = vel.x
	p.initial_velocity_max = vel.y
	p.gravity = grav
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.5
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.55, 0.2, 0.0))
	grad.add_point(0.12, Color(1.0, 0.4, 0.12, 1.0))
	grad.add_point(0.6, Color(0.95, 0.1, 0.04, 0.7))
	grad.set_color(grad.get_point_count() - 1, Color(0.4, 0.02, 0.02, 0.0))
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var sm := ShaderMaterial.new()
	sm.shader = _shader(EMBER_SHADER)
	q.material = sm
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.position = centre


func _build_particles() -> void:
	var hw: float = width * 0.5
	var mid: float = (v0 + vp) * 0.5
	var big: int = 320 if quality > 0 else 140
	_ember_emitter(big, 9.0, 0.09, Vector3(hw + 14.0, 8.0, (vp - v0) * 0.5 + 24.0), Vector3(0, 8.0, mid), Vector2(0.6, 2.2), Vector3(0.5, 1.0, 0.25), Vector3(0.35, 0.25, 0.1), "Embers")
	var sparks: int = 90 if quality > 0 else 40
	_ember_emitter(sparks, 3.5, 0.07, Vector3(6.0, 0.5, 1.5), Vector3(0, 5.3, v1 - 4.0), Vector2(2.0, 5.5), Vector3(0, 1, -0.2), Vector3(0, -0.4, 0), "GateSparks")


# ── Life ─────────────────────────────────────────────────────────────────────

func _on_wave_cleared(_wave: int) -> void:
	_flare = 1.0
	_calm = false


func _on_wave_started(_wave: int, _count: int) -> void:
	_calm = true


func _process(delta: float) -> void:
	if not _built:
		return
	_t += delta
	_flare = move_toward(_flare, 0.0, delta / 7.0)
	_flash_timer -= delta
	if _flash_timer <= 0.0:
		_flash_timer = _rng.randf_range(6.0, 15.0)
		_flash = 1.0
	_flash = move_toward(_flash, 0.0, delta * 2.4)
	var fl: float = _flash * (0.55 + 0.45 * sin(_t * 47.0))

	var beat: float = 0.5 + 0.5 * sin(_t * 1.4)
	var gate: float = 1.0 + 0.8 * _flare + 0.1 * beat
	_stone.set_shader_parameter("gate_glow", gate)
	_stone.set_shader_parameter("flash", fl)
	_floor_mat.set_shader_parameter("gate_glow", gate)
	_floor_mat.set_shader_parameter("flash", fl)
	_beam_mat.set_shader_parameter("strength", 1.6 + 3.0 * _flare + 0.4 * beat)
	_veil_mat.set_shader_parameter("amount", 0.55 * (1.0 - _flare))
	_portal_mat.set_shader_parameter("energy", 0.9 + 0.7 * _flare)
	if _gate_light != null:
		_gate_light.light_energy = (2.6 + 4.0 * _flare + 0.6 * sin(_t * 9.0) + fl * 6.0)
		_halo_light.light_energy = 2.4 + 5.0 * _flare + fl * 5.0
	if _halo_pulse != null:
		_halo_pulse.scale = Vector3.ONE * (1.0 + 0.04 * beat + 0.12 * _flare)
		_halo_pulse.rotation.y = _t * 0.35
	if _halo_spin != null:
		_halo_spin.rotation.y = sin(_t * 0.07) * 0.06
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("flash", fl)
