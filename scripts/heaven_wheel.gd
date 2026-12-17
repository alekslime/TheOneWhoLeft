extends Node3D
# The wheel of eyes in Heaven's rotunda: three turning rings around a burning heart.

const HOVER_Y := 15.0              # where it hangs while it only watches

# radius, half width, engraved eyes, turning axis, turning speed, large eyes
const RINGS: Array = [
	[5.6, 1.05, 22.0, Vector3(0.25, 1.0, 0.1), 0.16, 6],
	[4.2, 0.85, 18.0, Vector3(1.0, 0.2, 0.3), -0.24, 5],
	[2.9, 0.7, 14.0, Vector3(0.2, 0.3, 1.0), 0.34, 4],
]

# One band of the wheel: pale metal with a row of eyes on the outer face.
const BAND_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float count = 18.0;
uniform float anger = 0.0;         // 0 = calm, 1 = a wave has just begun
uniform vec3 player;
varying vec3 wp;
varying vec3 centre;
float rnd(float x) { return fract(sin(x * 91.7) * 4375.5); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	centre = MODEL_MATRIX[3].xyz;
}
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float light = 0.5 + 0.5 * n.y;
	vec3 col = mix(vec3(0.2, 0.17, 0.14), vec3(0.95, 0.87, 0.74), light * light);
	float x = UV.x * count;
	float id = floor(x);
	vec2 p = vec2(fract(x) - 0.5, (fract(UV.y) - 0.5) * 1.5) * 2.0;
	float blink = 1.0 - smoothstep(0.0, 0.12, abs(fract(TIME * 0.13 + rnd(id)) - 0.5));
	float open = (0.62 - 0.12 * (1.0 - anger)) * (1.0 - blink);
	float lid = open * (1.0 - p.x * p.x * 1.5);
	float d = abs(p.y) - lid;
	col *= 0.55 + 0.45 * smoothstep(0.0, 0.14, abs(d));                     // engraved lids
	if (d < 0.0) {
		col = vec3(1.0, 0.97, 0.92);
		vec3 to = normalize(player - wp);
		vec3 tx = normalize(dFdx(wp) * dFdy(UV.y) - dFdy(wp) * dFdx(UV.y) + vec3(1e-5));
		vec2 look = vec2(dot(to, tx) * sign(dFdx(UV.x) * dFdy(UV.y) - dFdy(UV.x) * dFdx(UV.y)), 0.0) * 0.2;
		float r = length(p - look);
		col = mix(col, mix(vec3(0.3, 0.27, 0.24), vec3(0.75, 0.02, 0.01), anger), 1.0 - smoothstep(0.3, 0.34, r));
		col = mix(col, vec3(0.01), 1.0 - smoothstep(0.14, 0.17, r));
	}
	ALBEDO = col;
}
"""

const HEART_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
void fragment() { ALBEDO = vec3(1.3, 1.24, 1.12); }
"""


var player: Node3D
var anger: float = 0.0             # 1 = a wave has just begun

var _mirror: Node3D                # parent of the upside-down copies
var _pairs: Array = []             # [mesh, its copy under the floor]
var _rings: Array = []             # [pivot, axis, speed, band, eyes]
var _band_mats: Array = []
var _heart: MeshInstance3D
var _y: float = HOVER_Y
var _time: float = 0.0


func build(mirror: Node3D, layers: int) -> void:
	_mirror = mirror
	for i in RINGS.size():
		var c: Array = RINGS[i]
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.basis = Basis(Vector3(0.3, 0.0, 1.0).normalized(), PI * (0.5 if i == 0 else 0.2 * i))
		var m := _material(BAND_SHADER)
		m.set_shader_parameter("count", c[2])
		_band_mats.append(m)
		var band := _mesh(_band(c[0], c[1]), m, pivot, layers)
		var eyes: Array = []
		_rings.append([pivot, (c[3] as Vector3).normalized(), c[4], band, eyes])
	var core := SphereMesh.new()
	core.radius = 1.2
	core.height = 2.4
	core.radial_segments = 24
	core.rings = 12
	_heart = _mesh(core, _material(HEART_SHADER), self, layers)


func _material(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m


# A mesh and its copy under the wet floor.
func _mesh(mesh: Mesh, material: Material, parent: Node3D, layers: int = 1) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.layers = layers
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var copy: MeshInstance3D = mi.duplicate()
	_mirror.add_child(copy)
	_pairs.append([mi, copy])
	return mi


# A hoop: outside, inside and both rims. UV.x runs around it, UV.y across the face.
func _band(radius: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 56
	var thick := 0.16
	var corners: Array = [
		[Vector2(radius, -width), Vector2(radius, width), Vector2(1, 0), 0.0, 1.0],
		[Vector2(radius - thick, width), Vector2(radius - thick, -width), Vector2(-1, 0), 0.0, 1.0],
		[Vector2(radius, width), Vector2(radius - thick, width), Vector2(0, 1), 0.0, 0.0],
		[Vector2(radius - thick, -width), Vector2(radius, -width), Vector2(0, -1), 0.0, 0.0],
	]
	var v := 0
	for c in corners:
		for i in STEPS + 1:
			var a: float = TAU * i / STEPS
			for k in 2:
				var p: Vector2 = c[k]
				st.set_normal(Vector3(cos(a) * c[2].x, c[2].y, sin(a) * c[2].x))
				st.set_uv(Vector2(float(i) / STEPS, lerpf(0.0, 0.999, c[3 + k])))
				st.add_vertex(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
		for i in STEPS:
			var k := v + i * 2
			for idx in [k, k + 2, k + 1, k + 1, k + 2, k + 3]:
				st.add_index(idx)
		v += (STEPS + 1) * 2
	return st.commit()


# ── Every frame ──────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	anger = move_toward(anger, 0.0, delta * 0.12)
	_move(delta)


func _move(delta: float) -> void:
	var goal := HOVER_Y
	var spin := 1.0 + anger * 5.0
	_y = lerpf(_y, goal, 1.0 - exp(-delta * 2.2))
	position.y = _y + sin(_time * 0.6) * 0.35
	for r in _rings:
		r[0].basis = (Basis(r[1], r[2] * delta * spin) * r[0].basis).orthonormalized()
	for m in _band_mats:
		m.set_shader_parameter("anger", smoothstep(0.0, 0.5, anger))
		m.set_shader_parameter("player", player.global_position)
	var flip := Transform3D(Basis.from_scale(Vector3(1.0, -1.0, 1.0)), Vector3.ZERO)
	for pair in _pairs:
		pair[1].visible = pair[0].is_visible_in_tree()
		pair[1].global_transform = flip * pair[0].global_transform
