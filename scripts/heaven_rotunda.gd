extends Node3D
# Heaven's second room: a great domed rotunda behind the giant gate, reached over a causeway.
# One shaft of light falls through the hole in the dome, and a wheel of eyes hangs in it.
# Built with the helpers of heaven_arena.gd (`_a`), which also decides when the way opens.

const ArenaNoise := preload("res://scripts/arena_noise.gd")

const DOOR := 10.0                 # width of both doorways
const DOOR_H := 11.0
const LEAF_POCKET := 6.0           # wall on each side that a door leaf slides into
const GATE_Z := 58.0               # the plaza's edge
const ENTRY_Z := 82.0              # the rotunda's doorway
const RADIUS := 30.0
const CENTRE := Vector3(0.0, 0.0, ENTRY_Z + RADIUS)
const WALL_H := 20.0
const SIDES := 32
const DOME: Array = [[30.0, 20.0], [29.4, 24.0], [27.6, 28.5], [24.6, 33.0], [20.4, 37.0], [15.4, 40.0], [10.0, 42.0], [5.2, 43.0]]
const OCULUS := 5.2
const WHEEL_Y := 15.0

const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
//NOISE//
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float face = abs(dot(normalize(NORMAL), VIEW));
	float a = atan(lp.z, lp.x);
	float dust = vnoise(vec2(a * 5.0, lp.y * 0.12 + TIME * 0.12)) * 0.6 + vnoise(vec2(a * 13.0 + 9.0, lp.y * 0.05 - TIME * 0.05)) * 0.4;
	float up = smoothstep(-21.5, 21.5, lp.y);
	ALBEDO = vec3(1.0, 0.93, 0.82) * face * face * (0.4 + dust) * mix(0.26, 0.6, up);
}
"""

# One band of the wheel: pale metal with a row of eyes on the outer face.
const EYE_SHADER := """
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

const CORE_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
void fragment() { ALBEDO = vec3(1.3, 1.24, 1.12); }
"""

var _a: Node3D                     # heaven_arena.gd
var _inside: Node3D                # everything only seen from within, and its reflection
var _inside_mirror: Node3D
var _gates: Array = []             # [z, left leaf, right leaf, their reflections, the blocking shape]
var _rings: Array = []             # [ring, its reflection, axis, speed]
var _eye_mats: Array = []
var _anger: float = 0.0
var _open: float = 0.0             # 0 = closed .. 1 = open
var _target: float = 0.0


func build(arena: Node3D) -> void:
	_a = arena
	var outside: Array = [_group("Shell", false), _group("ShellReflection", true)]
	_inside = _group("Inside", false)
	_inside_mirror = _group("InsideReflection", true)

	_a._into = outside
	_build_causeway()
	_build_gate(GATE_Z, outside, _a._frieze)
	_build_shell()
	_a._flush(_a._marble, _a._frieze)

	_a._into = [_inside, _inside_mirror]
	var stone: ShaderMaterial = _indoor(_a.MARBLE_SHADER)
	var carved: ShaderMaterial = _indoor(_a.MARBLE_SHADER)
	carved.set_shader_parameter("carve", 1.0)
	_build_gate(ENTRY_Z, _a._into, carved)
	_build_inside()
	_a._flush(stone, carved)
	_build_dome()
	_build_light()
	_build_wheel()
	_a._spawner.wave_started.connect(func(_wave, _count): _anger = 1.0)
	show_inside(false)
	_place_leaves()


func rect() -> Rect2:
	return Rect2(CENTRE.x - RADIUS, CENTRE.z - RADIUS, RADIUS * 2.0, RADIUS * 2.0)


func is_inside(at: Vector3) -> bool:
	return Vector2(at.x - CENTRE.x, at.z - CENTRE.z).length() < RADIUS - 2.0


func show_inside(on: bool) -> void:
	_inside.visible = on
	_inside_mirror.visible = on


# Both doorways open and close together.
func set_way(open: bool) -> void:
	_target = 1.0 if open else 0.0
	for g in _gates:
		g[5].set_deferred("disabled", open)
	if GameManager.juice:
		GameManager.juice.play("boom", -10.0, 0.5, 0.0)


func _group(title: String, mirrored: bool) -> Node3D:
	var n := Node3D.new()
	n.name = title
	if mirrored:
		n.scale = Vector3(1.0, -1.0, 1.0)
	add_child(n)
	return n


func _indoor(code: String) -> ShaderMaterial:
	var m: ShaderMaterial = _a._material(code)
	m.set_shader_parameter("indoor", 1.0)
	m.set_shader_parameter("room", CENTRE)
	return m


# ── Building ─────────────────────────────────────────────────────────────────

func _build_causeway() -> void:
	var length := ENTRY_Z - GATE_Z
	var half := DOOR / 2.0 + 1.0
	_a._collider(Vector3(half * 2.0 + 4.0, 2.0, length + 8.0), Vector3(0.0, -1.0, (GATE_Z + ENTRY_Z) / 2.0))
	for s in [-1.0, 1.0]:
		_a._parapet(Vector2(s * half, GATE_Z + 1.0), Vector2(s * half, ENTRY_Z - 1.0))
		_a._collider(Vector3(2.0, 60.0, length), Vector3(s * (half + 0.6), 30.0, (GATE_Z + ENTRY_Z) / 2.0))
		for i in 3:
			_a._column(s * (half + 2.6), GATE_Z + 5.0 + i * 7.0, 13.0, 0.9)


# A wall with a doorway, and two stone leaves that slide into it.
func _build_gate(z: float, parents: Array, material: Material) -> void:
	for s in [-1.0, 1.0]:
		var x: float = s * (DOOR + LEAF_POCKET) / 2.0
		for side in [-0.75, 0.75]:         # hollow, the leaf slides in between
			_a._box(_a._blocks, Vector3(LEAF_POCKET, DOOR_H, 0.5), Vector3(x, DOOR_H / 2.0, z + side))
		_a._box(_a._blocks, Vector3(0.5, DOOR_H, 2.0), Vector3(s * (DOOR / 2.0 + LEAF_POCKET), DOOR_H / 2.0, z))
		_a._collider(Vector3(LEAF_POCKET, 60.0, 2.0), Vector3(x, 30.0, z))
	var full := DOOR + LEAF_POCKET * 2.0
	_a._box(_a._blocks, Vector3(full + 0.6, 1.4, 2.6), Vector3(0.0, DOOR_H + 0.7, z))
	_a._box(_a._friezes, Vector3(full + 0.2, 1.8, 2.3), Vector3(0.0, DOOR_H + 2.3, z))
	_a._box(_a._blocks, Vector3(full + 1.6, 0.6, 3.4), Vector3(0.0, DOOR_H + 3.5, z))

	var leaves: Array = []
	for parent in parents:
		for s in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(DOOR / 2.0, DOOR_H, 0.7)
			mi.mesh = _a._uncoloured(box)
			mi.material_override = material
			mi.layers = _a.MARBLE_LAYER
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(s * DOOR / 4.0, DOOR_H / 2.0, z)
			parent.add_child(mi)
			leaves.append(mi)
	var body := StaticBody3D.new()
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(DOOR, 60.0, 1.4)
	node.shape = shape
	body.add_child(node)
	add_child(body)
	body.position = Vector3(0.0, 30.0, z)
	_gates.append([leaves[0], leaves[1], leaves[2], leaves[3], z, node])


# Wall segments around the circle, leaving the doorway open.
func _wall(radius: float, thick: float, list: Array, solid: bool) -> void:
	var width := 2.0 * (radius + thick) * tan(PI / SIDES) + 0.05
	for i in SIDES:
		var a: float = TAU * (i + 0.5) / SIDES
		var at := CENTRE + Vector3(sin(a), 0.0, cos(a)) * (radius + thick / 2.0)
		var low: float = 0.0
		if at.z < CENTRE.z and absf(at.x) < DOOR / 2.0 + 2.0:
			low = DOOR_H + 1.0
		_a._box(list, Vector3(width, WALL_H - low, thick), at + Vector3.UP * (low + WALL_H) / 2.0, a)
		if solid and low == 0.0:
			_a._collider(Vector3(width, 60.0, 2.0), CENTRE + Vector3(sin(a), 0.0, cos(a)) * (radius + 1.0) + Vector3.UP * 30.0, a)


func _build_shell() -> void:
	_wall(RADIUS + 1.0, 1.0, _a._blocks, false)
	for i in SIDES:
		var a: float = TAU * i / SIDES
		var at := CENTRE + Vector3(sin(a), 0.0, cos(a)) * (RADIUS + 2.2)
		if not (at.z < CENTRE.z and absf(at.x) < DOOR / 2.0 + LEAF_POCKET):
			_a._box(_a._blocks, Vector3(1.6, WALL_H, 1.0), at + Vector3.UP * WALL_H / 2.0, a)
	var top: Array = DOME.map(func(p): return [p[0] + 2.0, p[1] + 1.2, 0, 0])
	top.push_front([RADIUS + 3.4, WALL_H, 0, 0])
	top.push_front([RADIUS + 3.4, WALL_H - 0.8, 0, 0])
	top.push_front([RADIUS + 2.0, WALL_H - 1.6, 0, 1])
	_a._multimesh(_a._lathe(top, 48), [Transform3D(Basis(), CENTRE)], _a._marble)


func _build_inside() -> void:
	_wall(RADIUS, 0.8, _a._blocks, true)
	# The floor everyone stands on is round, so nothing can spawn outside the walls.
	_a._round_collider(RADIUS + 0.5, 2.0, CENTRE + Vector3.DOWN)

	const COLUMNS := 16
	for i in COLUMNS:
		var a: float = TAU * (i + 0.5) / COLUMNS
		var b: float = TAU * (i + 1.5) / COLUMNS
		var at := CENTRE + Vector3(sin(a), 0.0, cos(a)) * 24.5
		var next := CENTRE + Vector3(sin(b), 0.0, cos(b)) * 24.5
		_a._column(at.x, at.z, 15.0, 0.95, true)
		_a._entablature(Vector2(at.x, at.z), Vector2(next.x, next.z), 15.0, 0.95)
	# Broken things around the light.
	for i in 6:
		var a: float = TAU * i / 6.0 + 0.5
		var at := CENTRE + Vector3(sin(a), 0.0, cos(a)) * (14.0 if i % 2 == 0 else 11.5)
		if i % 2 == 0:
			_a._stump(Vector2(at.x, at.z), 1.0)
		else:
			_a._fallen(Vector2(at.x, at.z), a + 0.4)


func _build_dome() -> void:
	var panels := _indoor(_a.MARBLE_SHADER)
	panels.set_shader_parameter("coffers", 1.0)
	var inner: Array = DOME.map(func(p): return [p[0], p[1], 0, 0])
	inner.reverse()                 # top to bottom turns the faces inward
	_a._multimesh(_a._lathe(inner, 48), [Transform3D(Basis(), CENTRE)], panels)

	var floor_mat: ShaderMaterial = _indoor(_a.FLOOR_SHADER)
	_a._floors.append(floor_mat)
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS + 0.4
	disc.bottom_radius = RADIUS + 0.4
	disc.height = 0.01
	disc.radial_segments = 48
	disc.cap_bottom = false
	floor_mat.render_priority = -19       # over the flood
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = floor_mat
	mi.layers = _a.MARBLE_LAYER
	mi.position = CENTRE
	_inside.add_child(mi)

	var way: ShaderMaterial = _a._material(_a.FLOOR_SHADER)
	_a._floors.append(way)
	_a._sheet(Rect2(-DOOR / 2.0 - 1.0, GATE_Z, DOOR + 2.0, ENTRY_Z - GATE_Z + 1.2), way, 2.0)
	way.render_priority = -19


func _build_light() -> void:
	# The bright sky seen through the hole, and its reflection.
	var hole := CylinderMesh.new()
	hole.top_radius = OCULUS + 0.3
	hole.bottom_radius = OCULUS + 0.3
	hole.height = 0.05
	var glow := ShaderMaterial.new()
	glow.shader = Shader.new()
	glow.shader.code = CORE_SHADER
	_both(hole, glow, CENTRE + Vector3.UP * 43.05)

	var beam := CylinderMesh.new()
	beam.top_radius = OCULUS
	beam.bottom_radius = OCULUS + 0.8
	beam.height = 43.0
	beam.cap_top = false
	beam.cap_bottom = false
	beam.radial_segments = 40
	var light := ShaderMaterial.new()
	light.shader = ArenaNoise.make_shader(BEAM_SHADER)
	var mi := MeshInstance3D.new()
	mi.mesh = beam
	mi.material_override = light
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = CENTRE + Vector3.UP * 21.5
	_inside.add_child(mi)

	var lamp := OmniLight3D.new()       # for guns and enemies only
	lamp.light_color = Color(1.0, 0.93, 0.82)
	lamp.light_energy = 2.2
	lamp.omni_range = 34.0
	lamp.omni_attenuation = 0.7
	lamp.light_cull_mask = 0xFFFFF & ~_a.MARBLE_LAYER
	lamp.position = CENTRE + Vector3.UP * 11.0
	_inside.add_child(lamp)


# The same mesh upright and mirrored. Returns both.
func _both(mesh: Mesh, material: Material, at: Vector3) -> Array:
	var out: Array = []
	for parent in [_inside, _inside_mirror]:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = material
		mi.layers = _a.MARBLE_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = at
		parent.add_child(mi)
		out.append(mi)
	return out


# ── The wheel ────────────────────────────────────────────────────────────────

func _build_wheel() -> void:
	var at := CENTRE + Vector3.UP * WHEEL_Y
	var setups: Array = [
		[5.6, 1.05, 22.0, Vector3(0.25, 1.0, 0.1), 0.16],
		[4.2, 0.85, 18.0, Vector3(1.0, 0.2, 0.3), -0.24],
		[2.9, 0.7, 14.0, Vector3(0.2, 0.3, 1.0), 0.34],
	]
	for i in setups.size():
		var c: Array = setups[i]
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = EYE_SHADER
		m.set_shader_parameter("count", c[2])
		_eye_mats.append(m)
		var pair := _both(_band(c[0], c[1]), m, at)
		var tilt := Basis(Vector3(0.3, 0.0, 1.0).normalized(), PI * (0.5 if i == 0 else 0.2 * i))
		for mi in pair:
			mi.basis = tilt
		_rings.append([pair[0], pair[1], (c[3] as Vector3).normalized(), c[4]])
	var core := SphereMesh.new()
	core.radius = 1.2
	core.height = 2.4
	core.radial_segments = 24
	core.rings = 12
	var glow := ShaderMaterial.new()
	glow.shader = Shader.new()
	glow.shader.code = CORE_SHADER
	_both(core, glow, at)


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


func _process(delta: float) -> void:
	if _open != _target:
		_open = move_toward(_open, _target, delta / 1.4)
		_place_leaves()
	if not _inside.visible:
		return
	_anger = move_toward(_anger, 0.0, delta * 0.12)
	var player: Vector3 = _a._player.global_position
	for m in _eye_mats:
		m.set_shader_parameter("anger", smoothstep(0.0, 0.5, _anger))
		m.set_shader_parameter("player", player)
	for r in _rings:
		r[0].rotate(r[2], r[3] * delta * (1.0 + _anger * 5.0))
		r[1].basis = r[0].basis
		var bob := Vector3.UP * sin(_a._time * 0.6) * 0.35
		r[0].position = CENTRE + Vector3.UP * WHEEL_Y + bob
		r[1].position = r[0].position


func _place_leaves() -> void:
	var x := DOOR / 4.0 + DOOR / 2.0 * smoothstep(0.0, 1.0, _open)
	for g in _gates:
		for i in 4:
			g[i].position.x = x if i % 2 == 1 else -x
