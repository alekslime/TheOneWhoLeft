extends Node3D

# The Abattoir, dressed as a working slaughterhouse that became a church.
#
#   - a disassembly line: an oval rail high in the roof with carcasses that slowly travel
#     round it, trolleys and all
#   - riveted, rusting, blood-streaked steel panels on the walls with a hazard-stripe skirt
#   - the cover turned into machinery: meat grinders, steel vats, I-beam columns, blood troughs
#   - real sandbags in the corner nests
#   - the platform as an execution stage: railings, a bleeding table, a block and cleaver, and
#     a surgical lamp throwing a hard cone of light
#   - a drain in the floor with blood channels running to it
#   - roof trusses, ducts, a little steam, and cult banners on the walls
#
# Everything is generated in code (no new assets). ArenaBuilder creates one of these at the
# start of _kind_abattoir and calls the add_* / dress_* helpers, then finish().
# Coordinates are local to the Arena node (x across, z along the hall, y up, floor y = 0).

const HellArena := preload("res://scripts/hell_arena.gd")
const CellarArena := preload("res://scripts/cellar_arena.gd")
const HooksArena := preload("res://scripts/hooks_arena.gd")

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

# Painted steel plate: panels with seams and rivets, rust gathering low and at the seams,
# blood run down from above. hazard = 1 turns it into worn yellow-and-black warning stripes.
const STEEL_SHADER := """
shader_type spatial;
uniform vec3 paint : source_color = vec3(0.56, 0.52, 0.47);
uniform float hazard = 0.0;
uniform float ground_y = 0.0;
varying vec3 wp;
varying vec3 wn;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 an = abs(wn);
	vec2 p;
	if (an.y > 0.7) {
		p = wp.xz;
	} else if (an.x > an.z) {
		p = vec2(wp.z, wp.y - ground_y);
	} else {
		p = vec2(wp.x, wp.y - ground_y);
	}
	vec2 ps = vec2(1.6, 1.2);
	vec2 pid = floor(p / ps);
	vec2 pf = fract(p / ps);
	float edge = min(min(pf.x, 1.0 - pf.x) * ps.x, min(pf.y, 1.0 - pf.y) * ps.y);
	float seam = 1.0 - smoothstep(0.012, 0.045, edge);
	vec2 cell = fract(pf * ps / 0.2) - 0.5;
	float rivet = (1.0 - smoothstep(0.1, 0.16, length(cell) * 0.2 * 5.0)) * (1.0 - smoothstep(0.0, 0.03, abs(edge - 0.1)));
	float grain = vn(p * 3.0) * 0.5 + vn(p * 13.0) * 0.3;
	vec3 col = paint * (0.55 + 0.9 * h21(pid + 4.0)) * (0.6 + 0.8 * grain);
	float rust_n = vn(p * 2.1 + pid * 3.0) * 0.6 + vn(p * 7.0) * 0.4;
	float rust = smoothstep(0.5, 0.78, rust_n + (1.0 - clamp(p.y / 2.4, 0.0, 1.0)) * 0.25 + seam * 0.3);
	col = mix(col, vec3(0.34, 0.14, 0.055) * (0.5 + grain), rust);
	float drip = smoothstep(0.6, 0.78, vn(vec2(p.x * 7.0, p.y * 0.5))) * (1.0 - smoothstep(0.2, 2.6, p.y));
	col = mix(col, vec3(0.2, 0.012, 0.012), drip * 0.8);
	col *= 1.0 - seam * 0.7;
	col += vec3(0.08) * rivet;
	float metal = mix(0.15, 0.0, rust);     // little to reflect in here: much more than this goes black
	if (hazard > 0.5) {
		float st = step(0.5, fract((p.x + p.y) / 0.5));
		vec3 hz = mix(vec3(0.03, 0.028, 0.025), vec3(0.62, 0.44, 0.04), st);
		hz *= 0.5 + 0.7 * vn(p * 6.0);
		col = mix(hz, vec3(0.3, 0.13, 0.05), rust * 0.7);
		metal = 0.15;
	}
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = mix(0.5, 0.92, rust);
}
"""

# Burlap sandbags: weave, grime, blood on the tops.
const BURLAP_SHADER := """
shader_type spatial;
varying vec3 wp;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float weave = 0.75 + 0.25 * sin(wp.x * 70.0 + wp.z * 20.0) * sin(wp.y * 70.0 + wp.z * 50.0);
	float tone = 0.7 + 0.6 * h21(floor(wp.xz * 1.7) + floor(wp.y * 3.0) * 7.0);
	vec3 col = vec3(0.34, 0.27, 0.17) * tone * weave * (0.6 + 0.6 * vn(wp.xz * 5.0 + wp.y * 3.0));
	float blood = smoothstep(0.62, 0.74, vn(wp.xz * 1.6 + wp.y * 2.0));
	col = mix(col, vec3(0.17, 0.015, 0.012), blood * 0.8);
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
"""

# A cult banner: dark red cloth with a black disc, a slit eye in it, and a faint red glow.
const BANNER_SHADER := """
shader_type spatial;
render_mode cull_disabled;
//NOISE//
void vertex() {
	VERTEX.z += sin(TIME * 1.1 + VERTEX.y * 1.7 + NODE_POSITION_WORLD.x * 0.3) * 0.045 * UV.y;
}
void fragment() {
	vec2 uv = UV;
	float fold = 0.75 + 0.25 * sin(uv.x * 40.0 + vn(uv * 6.0) * 2.0);
	vec3 col = vec3(0.2, 0.018, 0.024) * fold * (0.6 + 0.6 * vn(uv * 9.0));
	vec2 c = (uv - vec2(0.5, 0.36)) * vec2(1.0, 0.42);
	float disc = 1.0 - smoothstep(0.17, 0.2, length(c));
	vec2 e = (uv - vec2(0.5, 0.36));
	float slit = (1.0 - smoothstep(0.012, 0.03, abs(e.x))) * (1.0 - smoothstep(0.06, 0.11, abs(e.y)));
	float border = (1.0 - smoothstep(0.0, 0.015, abs(uv.x - 0.5) - 0.44)) * step(0.44, abs(uv.x - 0.5));
	col = mix(col, vec3(0.012, 0.0, 0.0), disc);
	col = mix(col, vec3(0.35, 0.05, 0.03), border * 0.5);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	EMISSION = vec3(1.0, 0.07, 0.03) * slit * 1.6;
	ALPHA = 1.0;
}
"""

var width: float = 36.0
var v0: float = 0.0
var v1: float = 48.0
var ceil_h: float = 6.5
var ground_y: float = 0.0

var _rng := RandomNumberGenerator.new()
var _arena: Node3D
var _steel: ShaderMaterial
var _hazard: ShaderMaterial
var _burlap: ShaderMaterial
var _banner: ShaderMaterial
var _metal: StandardMaterial3D
var _blood_mat: StandardMaterial3D
var _wood: StandardMaterial3D
var _ind_mat: StandardMaterial3D
var _lamp_mat: StandardMaterial3D
var _flesh: Array = []
var _bodies: Array = []
var _t: float = 0.0

# the moving line
var _line_c: Vector2
var _line_a: float
var _line_b: float
var _line_y: float
var _line_speed: float = 0.45
var _movers: Array = []          # {node, theta, ph}

var _box_xf: Array = []          # painted steel boxes
var _haz_xf: Array = []          # hazard-striped boxes
var _metal_xf: Array = []        # plain dark metal boxes
var _bag_xf: Array = []
var _banner_xf: Array = []
var _bar_xf: Array = []
var _steam: Array = []


func setup(arena: Node3D, w: float, z0: float, z1: float, ceiling: float, ground: float, seed_value: int, flesh_mats: Array) -> void:
	_arena = arena
	width = w
	v0 = z0
	v1 = z1
	ceil_h = ceiling
	ground_y = ground
	_flesh = flesh_mats
	_rng.seed = seed_value + 90210
	name = "AbattoirArena"
	arena.add_child(self)
	_make_materials()
	_bodies = [HooksArena._make_hog(), HooksArena._make_side(), HooksArena._make_figure()]


# Hidden and frozen while the hall is out of sight. Colliders stay.
func set_active(on: bool) -> void:
	visible = on
	set_process(on)


func _shader(code: String) -> Shader:
	var s := Shader.new()
	s.code = code.replace("//NOISE//", NOISE_GLSL)
	return s


func _make_materials() -> void:
	var sh: Shader = _shader(STEEL_SHADER)
	_steel = ShaderMaterial.new()
	_steel.shader = sh
	_steel.set_shader_parameter("ground_y", _arena.global_position.y)
	_hazard = ShaderMaterial.new()
	_hazard.shader = sh
	_hazard.set_shader_parameter("hazard", 1.0)
	_hazard.set_shader_parameter("ground_y", _arena.global_position.y)
	_burlap = ShaderMaterial.new()
	_burlap.shader = _shader(BURLAP_SHADER)
	_banner = ShaderMaterial.new()
	_banner.shader = _shader(BANNER_SHADER)
	_metal = StandardMaterial3D.new()
	_metal.albedo_color = Color(0.3, 0.28, 0.27)
	_metal.metallic = 0.3
	_metal.roughness = 0.4
	_blood_mat = StandardMaterial3D.new()
	_blood_mat.albedo_color = Color(0.1, 0.006, 0.006)
	_blood_mat.metallic = 0.25
	_blood_mat.roughness = 0.05
	_blood_mat.emission_enabled = true
	_blood_mat.emission = Color(0.4, 0.01, 0.01)
	_blood_mat.emission_energy_multiplier = 0.45
	_wood = StandardMaterial3D.new()
	_wood.albedo_color = Color(0.17, 0.1, 0.06)
	_wood.roughness = 0.95
	_ind_mat = StandardMaterial3D.new()
	_ind_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ind_mat.albedo_color = Color(1.0, 0.08, 0.04) * 2.6
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_mat.albedo_color = Color(1.0, 0.8, 0.6) * 2.4


func _inst(list: Array, ctr: Vector3, size: Vector3, yaw: float = 0.0, tilt_z: float = 0.0) -> void:
	list.append(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), tilt_z) * Basis.from_scale(size), ctr))


func _mi(mesh: Mesh, mat: Material, pos: Vector3, node_name: String, parent: Node = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = node_name
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(m)
	m.position = pos
	return m


# ── Cover turned into machinery ──────────────────────────────────────────────

# kind: "grinder", "vat", "column", "trough". size = collider (w, h, d). Same collider as the
# plain box it replaces.
func add_cover(kind: String, pos: Vector3, size: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.name = kind.capitalize()
	add_child(body)
	body.position = Vector3(pos.x, 0.0, pos.z)
	body.rotation.y = yaw
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	shape.position = Vector3(0, size.y * 0.5 - 0.1, 0)
	body.add_child(shape)
	match kind:
		"vat":
			var r: float = minf(size.x, size.z) * 0.48
			var prof: Array = [Vector2(0, -0.1), Vector2(r * 0.96, -0.1), Vector2(r, 0.2), Vector2(r, size.y - 0.5), Vector2(r * 0.96, size.y - 0.3),
				Vector2(r * 0.7, size.y - 0.05), Vector2(r * 0.3, size.y + 0.15), Vector2(0, size.y + 0.2)]
			_mi(CellarArena._lathe(prof, 14, []), _steel, Vector3.ZERO, "Tank", body)
			for y in [0.9, size.y * 0.5, size.y - 0.9]:
				var band := CellarArena._lathe([Vector2(0, 0), Vector2(r * 1.03, 0), Vector2(r * 1.03, 0.12), Vector2(0, 0.12)], 14, [])
				_mi(band, _hazard if y < 1.0 else _metal, Vector3(0, y, 0), "Band", body)
			# a ladder up the side and a pipe out of the top
			var lad := BoxMesh.new()
			lad.size = Vector3(0.5, size.y - 0.4, 0.06)
			_mi(lad, _metal, Vector3(0, size.y * 0.5 - 0.2, r + 0.05), "Ladder", body)
			var pipe := CylinderMesh.new()
			pipe.top_radius = 0.14
			pipe.bottom_radius = 0.14
			pipe.height = 1.1
			pipe.radial_segments = 8
			_mi(pipe, _metal, Vector3(r * 0.35, size.y + 0.6, 0), "Pipe", body)
		"grinder":
			var base_h: float = size.y * 0.62
			var bm := BoxMesh.new()
			bm.size = Vector3(size.x, base_h, size.z)
			_mi(bm, _steel, Vector3(0, base_h * 0.5 - 0.1, 0), "Body", body)
			var skirt := BoxMesh.new()
			skirt.size = Vector3(size.x + 0.04, 0.5, size.z + 0.04)
			_mi(skirt, _hazard, Vector3(0, 0.15, 0), "Skirt", body)
			var hopper := CylinderMesh.new()
			hopper.top_radius = minf(size.x, size.z) * 0.46
			hopper.bottom_radius = minf(size.x, size.z) * 0.2
			hopper.height = size.y * 0.42
			hopper.radial_segments = 4
			hopper.rings = 1
			var hm := _mi(hopper, _steel, Vector3(0, base_h + hopper.height * 0.5 - 0.1, 0), "Hopper", body)
			hm.rotation.y = PI * 0.25
			var chute := BoxMesh.new()
			chute.size = Vector3(0.7, 0.5, size.z * 0.55)
			_mi(chute, _metal, Vector3(size.x * 0.5 + 0.25, base_h * 0.45, 0), "Chute", body)
			var tray := BoxMesh.new()
			tray.size = Vector3(0.9, 0.08, size.z * 0.62)
			_mi(tray, _blood_mat, Vector3(size.x * 0.5 + 0.3, base_h * 0.45 - 0.28, 0), "Tray", body)
			var ind := BoxMesh.new()
			ind.size = Vector3(0.14, 0.14, 0.05)
			_mi(ind, _ind_mat, Vector3(size.x * 0.2, base_h * 0.78, size.z * 0.5 + 0.03), "Indicator", body)
		"column":
			var fl := BoxMesh.new()
			fl.size = Vector3(size.x, size.y, 0.16)
			var web := BoxMesh.new()
			web.size = Vector3(0.18, size.y, size.z * 0.92)
			_mi(web, _steel, Vector3(0, size.y * 0.5 - 0.1, 0), "Web", body)
			for s in [-1.0, 1.0]:
				_mi(fl, _steel, Vector3(0, size.y * 0.5 - 0.1, s * (size.z * 0.46)), "Flange", body)
			var plate := BoxMesh.new()
			plate.size = Vector3(size.x * 1.5, 0.14, size.z * 1.5)
			_mi(plate, _metal, Vector3(0, 0.0, 0), "BasePlate", body)
			_mi(plate, _metal, Vector3(0, size.y - 0.2, 0), "CapPlate", body)
			var wrap := BoxMesh.new()
			wrap.size = Vector3(size.x + 0.05, 0.9, size.z + 0.05)
			_mi(wrap, _hazard, Vector3(0, 0.35, 0), "Wrap", body)
		_:
			var tr := BoxMesh.new()
			tr.size = Vector3(size.x, size.y * 0.85, size.z)
			_mi(tr, _steel, Vector3(0, size.y * 0.425 - 0.1, 0), "Trough", body)
			var pool := BoxMesh.new()
			pool.size = Vector3(size.x - 0.3, 0.04, size.z - 0.3)
			_mi(pool, _blood_mat, Vector3(0, size.y * 0.85 - 0.08, 0), "Blood", body)
			for s in [-1.0, 1.0]:
				var lip := BoxMesh.new()
				lip.size = Vector3(size.x + 0.1, 0.12, 0.12)
				_mi(lip, _metal, Vector3(0, size.y * 0.85 - 0.04, s * (size.z * 0.5)), "Lip", body)


# Real sandbags for one nest segment (visual only; the builder keeps the collider).
func add_sandbags(pos: Vector3, yaw: float, seg_w: float, height: float) -> void:
	var layers: int = int(round(height / 0.3))
	var per: int = int(round(seg_w / 0.5))
	var basis := Basis(Vector3.UP, yaw)
	for ly in layers:
		var off: float = 0.25 if ly % 2 == 1 else 0.0
		for k in per:
			var lx: float = (float(k) + 0.5) * (seg_w / float(per)) - seg_w * 0.5 + off * 0.5
			var jitter := Vector3(_rng.randf_range(-0.03, 0.03), _rng.randf_range(-0.01, 0.02), _rng.randf_range(-0.05, 0.05))
			var local := Vector3(lx, 0.14 + float(ly) * 0.285, 0.0) + jitter
			var b: Basis = basis * Basis(Vector3.UP, _rng.randf_range(-0.12, 0.12)) * Basis.from_scale(Vector3(seg_w / float(per) * 1.35, 0.4, 0.95))
			_bag_xf.append(Transform3D(b, pos + basis * local - Vector3(0, 0.1, 0)))


# ── Platform ─────────────────────────────────────────────────────────────────

func dress_platform(pu: float, pv: float, plat: Vector3) -> void:
	var top: float = plat.y - 0.1
	var hx: float = plat.x * 0.5
	var hz: float = plat.z * 0.5
	# hazard frame round the top edge
	for s in [-1.0, 1.0]:
		_inst(_haz_xf, Vector3(pu, top - 0.17, pv + s * (hz + 0.33)), Vector3(plat.x + 0.72, 0.36, 0.08))
		_inst(_haz_xf, Vector3(pu + s * (hx + 0.33), top - 0.17, pv), Vector3(0.08, 0.36, plat.z + 0.72))
	# railings along the long sides, stubs at the corners of the sides the ramps use
	var rail_h: float = 1.05
	for s in [-1.0, 1.0]:
		var z: float = pv + s * (hz - 0.1)
		for k in 7:
			_inst(_metal_xf, Vector3(pu - hx + 0.15 + float(k) * (plat.x - 0.3) / 6.0, top + rail_h * 0.5, z), Vector3(0.07, rail_h, 0.07))
		_inst(_metal_xf, Vector3(pu, top + rail_h, z), Vector3(plat.x - 0.2, 0.06, 0.06))
		_inst(_metal_xf, Vector3(pu, top + rail_h * 0.5, z), Vector3(plat.x - 0.2, 0.05, 0.05))
		for e in [-1.0, 1.0]:
			var x: float = pu + e * (hx - 0.1)
			for zo in [2.75, 3.7]:
				_inst(_metal_xf, Vector3(x, top + rail_h * 0.5, pv + s * zo), Vector3(0.07, rail_h, 0.07))
			_inst(_metal_xf, Vector3(x, top + rail_h, pv + s * 3.2), Vector3(0.06, 0.06, 1.0))
	# the bleeding table
	var tbody := StaticBody3D.new()
	tbody.name = "BleedingTable"
	add_child(tbody)
	tbody.position = Vector3(pu, top, pv)
	var ts := CollisionShape3D.new()
	var tb := BoxShape3D.new()
	tb.size = Vector3(2.8, 1.0, 1.2)
	ts.shape = tb
	ts.position = Vector3(0, 0.5, 0)
	tbody.add_child(ts)
	var slab := BoxMesh.new()
	slab.size = Vector3(2.8, 0.12, 1.2)
	_mi(slab, _metal, Vector3(0, 0.94, 0), "Slab", tbody)
	var pool := BoxMesh.new()
	pool.size = Vector3(2.55, 0.02, 0.9)
	_mi(pool, _blood_mat, Vector3(0, 1.01, 0), "Pool", tbody)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var leg := BoxMesh.new()
			leg.size = Vector3(0.12, 0.9, 0.12)
			_mi(leg, _metal, Vector3(sx * 1.25, 0.45, sz * 0.5), "Leg", tbody)
	var drip := BoxMesh.new()
	drip.size = Vector3(0.3, 0.02, 0.3)
	_mi(drip, _blood_mat, Vector3(1.55, 0.02, 0.0), "Puddle", tbody)
	# a chopping block with a cleaver in it
	var bpos := Vector3(pu + hx - 1.2, top, pv - hz + 1.3)
	var blk := StaticBody3D.new()
	blk.name = "ChoppingBlock"
	add_child(blk)
	blk.position = bpos
	var bsh := CollisionShape3D.new()
	var bb := BoxShape3D.new()
	bb.size = Vector3(0.9, 0.7, 0.9)
	bsh.shape = bb
	bsh.position = Vector3(0, 0.35, 0)
	blk.add_child(bsh)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.44
	cyl.bottom_radius = 0.48
	cyl.height = 0.7
	cyl.radial_segments = 10
	_mi(cyl, _wood, Vector3(0, 0.35, 0), "Block", blk)
	var blade := BoxMesh.new()
	blade.size = Vector3(0.03, 0.26, 0.42)
	var bl := _mi(blade, _metal, Vector3(0.0, 0.84, 0.0), "Cleaver", blk)
	bl.rotation = Vector3(0.0, 0.5, 0.35)
	var hand := BoxMesh.new()
	hand.size = Vector3(0.05, 0.06, 0.26)
	var hl := _mi(hand, _wood, Vector3(0.12, 1.1, 0.05), "Handle", blk)
	hl.rotation = Vector3(0.0, 0.5, 0.35)
	# surgical lamp above, with a hard cone of light and a real spot
	var lamp_y: float = ceil_h - 1.3
	var chain := CylinderMesh.new()
	chain.top_radius = 0.025
	chain.bottom_radius = 0.025
	chain.height = ceil_h - lamp_y
	chain.radial_segments = 5
	_mi(chain, _metal, Vector3(pu, lamp_y + chain.height * 0.5, pv), "LampChain")
	var shade := CylinderMesh.new()
	shade.top_radius = 0.2
	shade.bottom_radius = 0.75
	shade.height = 0.45
	shade.radial_segments = 14
	shade.cap_bottom = false
	_mi(shade, _metal, Vector3(pu, lamp_y, pv), "LampShade")
	var bulb := SphereMesh.new()
	bulb.radius = 0.2
	bulb.height = 0.4
	bulb.radial_segments = 8
	bulb.rings = 4
	_mi(bulb, _lamp_mat, Vector3(pu, lamp_y - 0.12, pv), "LampBulb")
	var sp := SpotLight3D.new()
	sp.name = "TableSpot"
	sp.light_color = Color(1.0, 0.82, 0.7)
	sp.light_energy = 3.4
	sp.spot_range = 10.0
	sp.spot_angle = 50.0
	sp.shadow_enabled = false
	add_child(sp)
	sp.transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), Vector3(pu, lamp_y - 0.3, pv))
	var length: float = lamp_y - top
	var cone := CylinderMesh.new()
	cone.top_radius = 2.4
	cone.bottom_radius = 0.45
	cone.height = length
	cone.radial_segments = 14
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var cm := ShaderMaterial.new()
	cm.shader = _shader(CellarArena.SHAFT_SHADER)
	cm.set_shader_parameter("tint", Vector3(1.0, 0.6, 0.42))
	cm.set_shader_parameter("strength", 0.3)
	cm.set_shader_parameter("len", length)
	var sh := _mi(cone, cm, Vector3(pu, top + length * 0.5, pv), "LampShaft")
	sh.basis = Basis(Vector3.RIGHT, PI)       # wide end down


# ── The rest of the hall ─────────────────────────────────────────────────────

func build_hall(platform_u: float, platform_v: float) -> void:
	var half: float = width * 0.5
	var len: float = v1 - v0
	var zc: float = (v0 + v1) * 0.5
	# steel panelling on the long walls with a hazard skirt
	for s in [-1.0, 1.0]:
		_inst(_box_xf, Vector3(s * (half - 0.04), 1.6, zc), Vector3(0.08, 3.2, len))
		_inst(_haz_xf, Vector3(s * (half - 0.07), 0.28, zc), Vector3(0.12, 0.5, len))
		_inst(_metal_xf, Vector3(s * (half - 0.09), 3.25, zc), Vector3(0.16, 0.1, len))
	# trusses across the roof
	var z: float = v0 + 6.0
	while z < v1 - 3.0:
		_inst(_box_xf, Vector3(0, ceil_h - 0.18, z), Vector3(width, 0.2, 0.26))
		_inst(_box_xf, Vector3(0, ceil_h - 1.0, z), Vector3(width, 0.18, 0.24))
		var panels: int = 12
		var pw: float = width / float(panels)
		var dh: float = 0.74
		var dl: float = sqrt(pw * pw + dh * dh)
		var ang: float = atan2(dh, pw)
		for k in panels:
			var cx: float = -width * 0.5 + (float(k) + 0.5) * pw
			var up: bool = k % 2 == 0
			_inst(_metal_xf, Vector3(cx, ceil_h - 0.59, z), Vector3(dl, 0.1, 0.14), 0.0, ang if up else -ang)
		z += 12.0
	# two long ducts tucked under the cornice, clear of the lamps and the meat rails
	var duct_x: float = half - 0.75
	var duct_y: float = ceil_h - 0.92
	for s in [-1.0, 1.0]:
		var d := CylinderMesh.new()
		d.top_radius = 0.34
		d.bottom_radius = 0.34
		d.height = len - 2.0
		d.radial_segments = 10
		d.rings = 1
		var dm := _mi(d, _steel, Vector3(s * duct_x, duct_y, zc), "Duct")
		dm.rotation.x = PI * 0.5
		var zz: float = v0 + 3.0
		while zz < v1 - 2.0:
			_inst(_metal_xf, Vector3(s * duct_x, duct_y, zz), Vector3(0.76, 0.76, 0.12))
			zz += 4.0
	# the drain and the channels that run to it
	var dc := Vector2(-width * 0.2, zc)
	_build_drain(dc)
	# banners: each wall end side, and mid-bay on the long walls, hung in front of the pipes
	for s in [-1.0, 1.0]:
		var zb: float = v0 + 13.2
		while zb < v1 - 6.0:
			_banner_xf.append(Transform3D(Basis(Vector3.UP, -s * PI * 0.5) * Basis.from_scale(Vector3(1.5, 3.6, 1.0)), Vector3(s * (half - 1.1), ceil_h - 3.15, zb)))
			zb += 12.0
	for s in [-1.0, 1.0]:
		_banner_xf.append(Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(1.6, 4.8, 1.0)), Vector3(s * 5.4, ceil_h - 2.6, v1 - 0.2)))
		_banner_xf.append(Transform3D(Basis.from_scale(Vector3(1.6, 4.8, 1.0)), Vector3(s * 5.4, ceil_h - 2.6, v0 + 0.2)))
	# steam from three leaking pipes
	for k in 3:
		var sx: float = (-1.0 if k % 2 == 0 else 1.0) * (half - 0.7)
		_add_steam(Vector3(sx, 1.0 + float(k) * 0.4, v0 + 10.0 + float(k) * 12.0), Vector3(-signf(sx) * 0.4, 1.0, 0.0))
	# the disassembly line, round the middle of the hall. It crosses the low end of a ramp: wide loop
	# and short chains, so the bodies stay above your head there (and inside the lamps).
	_build_line(Vector2(0.0, zc), half - 4.0, len * 0.5 - 6.5, ceil_h - 0.75, 14)


func _build_drain(c: Vector2) -> void:
	var disc := CellarArena._lathe([Vector2(0, 0), Vector2(1.7, 0), Vector2(1.7, 0.06), Vector2(0, 0.06)], 16, [])
	var d := _mi(disc, _blood_mat, Vector3(c.x, 0.055, c.y), "Drain")
	var half: float = width * 0.5
	# radial bars over it
	for k in 8:
		var a: float = float(k) / 8.0 * PI
		_inst(_bar_xf, Vector3(c.x, 0.14, c.y), Vector3(3.4, 0.05, 0.07), -a)
	_inst(_metal_xf, Vector3(c.x, 0.12, c.y), Vector3(3.6, 0.04, 0.12), 0.0)
	var rim := CellarArena._lathe([Vector2(0, 0), Vector2(1.95, 0), Vector2(1.95, 0.09), Vector2(1.7, 0.09), Vector2(1.7, 0), Vector2(0, 0)], 16, [])
	_mi(rim, _metal, Vector3(c.x, 0.07, c.y), "DrainRim")
	# channels along z and across to the wall
	var len: float = v1 - v0 - 10.0
	_inst(_blood_xf(), Vector3(c.x, 0.07, c.y), Vector3(0.5, 0.02, len))
	_inst(_blood_xf(), Vector3((c.x - half + 1.5) * 0.5, 0.07, c.y), Vector3(c.x + half - 1.5, 0.02, 0.5))
	var z: float = c.y - len * 0.5
	while z < c.y + len * 0.5:
		if absf(z - c.y) > 2.0:
			_inst(_bar_xf, Vector3(c.x, 0.1, z), Vector3(0.58, 0.03, 0.06))
		z += 0.45
	var x: float = -half + 1.5
	while x < c.x - 2.0:
		_inst(_bar_xf, Vector3(x, 0.1, c.y), Vector3(0.06, 0.03, 0.58))
		x += 0.45
	d.rotation.y = 0.0


var _blood_list: Array = []
func _blood_xf() -> Array:
	return _blood_list


func _add_steam(pos: Vector3, dir: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.name = "Steam"
	p.amount = 22
	p.lifetime = 3.0
	p.preprocess = 3.0
	p.local_coords = false
	p.direction = dir
	p.spread = 14.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, 0.3, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.6
	var grad := Gradient.new()
	grad.set_color(0, Color(0.34, 0.2, 0.17, 0.0))
	grad.add_point(0.2, Color(0.34, 0.2, 0.17, 0.16))
	grad.set_color(grad.get_point_count() - 1, Color(0.28, 0.16, 0.14, 0.0))
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.billboard_keep_scale = true
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.vertex_color_use_as_albedo = true
	var fall := Gradient.new()          # soft round puff instead of a square
	fall.set_color(0, Color(1, 1, 1, 1))
	fall.set_color(1, Color(1, 1, 1, 0))
	var puff := GradientTexture2D.new()
	puff.gradient = fall
	puff.width = 32
	puff.height = 32
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	qm.albedo_texture = puff
	q.material = qm
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.position = pos


# ── The disassembly line ─────────────────────────────────────────────────────

func _line_pos(theta: float) -> Vector3:
	return Vector3(_line_c.x + _line_a * cos(theta), _line_y, _line_c.y + _line_b * sin(theta))


func _build_line(c: Vector2, a: float, b: float, y: float, count: int) -> void:
	_line_c = c
	_line_a = a
	_line_b = b
	_line_y = y
	var n: int = 84
	for i in n:
		var t0: float = float(i) / float(n) * TAU
		var t1: float = float(i + 1) / float(n) * TAU
		var p0: Vector3 = _line_pos(t0)
		var p1: Vector3 = _line_pos(t1)
		var d: Vector3 = p1 - p0
		var yaw: float = atan2(-d.z, d.x)
		_inst(_metal_xf, (p0 + p1) * 0.5, Vector3(d.length() + 0.05, 0.13, 0.18), yaw)
		if i % 6 == 0:
			_inst(_metal_xf, Vector3(p0.x, (y + ceil_h) * 0.5, p0.z), Vector3(0.06, ceil_h - y, 0.06))
	for k in count:
		var theta: float = float(k) / float(count) * TAU + _rng.randf_range(-0.08, 0.08)
		var m := Node3D.new()
		m.name = "LineHanger"
		add_child(m)
		m.position = _line_pos(theta)
		var trolley := BoxMesh.new()
		trolley.size = Vector3(0.34, 0.14, 0.24)
		_mi(trolley, _metal, Vector3.ZERO, "Trolley", m)
		var chain := CylinderMesh.new()
		chain.top_radius = 0.02
		chain.bottom_radius = 0.02
		chain.height = 0.25
		chain.radial_segments = 5
		chain.cap_top = false
		chain.cap_bottom = false
		_mi(chain, _metal, Vector3(0, -0.19, 0), "Chain", m)
		var hook_m := HooksArena._make_tube([Vector2(0, 0.1), Vector2(0, 0.0), Vector2(0, -0.06)] + HooksArena._hook_arc(0.07, Vector2(0.07, -0.06), PI, TAU * 1.15), 0.016, 6)
		_mi(hook_m, _metal, Vector3(-0.07, -0.32, 0), "Hook", m)
		var swing := Node3D.new()
		swing.name = "Swing"
		m.add_child(swing)
		swing.position = Vector3(0, -0.36, 0)
		var body := MeshInstance3D.new()
		body.mesh = _bodies[_rng.randi() % _bodies.size()]
		body.material_override = _flesh[_rng.randi() % maxi(_flesh.size(), 1)] if not _flesh.is_empty() else _blood_mat
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		swing.add_child(body)
		body.rotation.y = _rng.randf() * TAU
		_movers.append({"node": m, "swing": swing, "theta": theta, "ph": _rng.randf() * TAU})


# The hanging bodies' meshes (origin at the hook), for the builder's fixed meat rails.
func body_mesh(i: int) -> Mesh:
	return _bodies[i % _bodies.size()]


# ── Finish ───────────────────────────────────────────────────────────────────

func finish() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_flush(box, _box_xf, _steel, "AbattoirSteel")
	_flush(box, _haz_xf, _hazard, "AbattoirHazard")
	_flush(box, _metal_xf, _metal, "AbattoirMetal")
	_flush(box, _bar_xf, _metal, "AbattoirBars")
	_flush(box, _blood_list, _blood_mat, "AbattoirChannels")
	var bag := SphereMesh.new()
	bag.radius = 0.5
	bag.height = 1.0
	bag.radial_segments = 8
	bag.rings = 4
	_flush(bag, _bag_xf, _burlap, "Sandbags")
	var banner := QuadMesh.new()
	banner.size = Vector2(1, 1)
	banner.subdivide_depth = 6
	_flush(banner, _banner_xf, _banner, "Banners")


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
	for m in _movers:
		var th: float = float(m["theta"])
		var ds: float = sqrt(pow(_line_a * sin(th), 2.0) + pow(_line_b * cos(th), 2.0))
		th += _line_speed * delta / maxf(ds, 0.1)
		m["theta"] = th
		var n: Node3D = m["node"]
		n.position = _line_pos(th)
		var tan3 := Vector3(-_line_a * sin(th), 0.0, _line_b * cos(th))
		n.rotation.y = atan2(-tan3.z, tan3.x)
		var sw: Node3D = m["swing"]
		var ph: float = float(m["ph"])
		sw.rotation.z = 0.05 * sin(_t * 1.1 + ph)
		sw.rotation.x = 0.04 * sin(_t * 0.8 + ph * 1.7)
	_ind_mat.albedo_color = Color(1.0, 0.08, 0.04) * (1.8 + 1.2 * sin(_t * 3.0))
