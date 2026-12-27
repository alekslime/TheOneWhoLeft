class_name BlindDoor
extends Node3D
# An eye as big as a gate, shut. It opens when yours do not: shut them, look again, and run through the
# pupil before it closes. The origin is the middle of the eye, looking toward +Z; the way through is
# WAY wide with its floor FLOOR below that.

const ArenaNoise := preload("res://scripts/arena_noise.gd")
const HALF := Vector2(5.4, 3.1)      # the opening between the lids, half of it
const PLATE := Vector2(9.0, 6.0)     # the flesh round it
const BULGE := 1.3
const FLOOR := 1.15
const WAY := 2.2
const LID := """
shader_type spatial;
render_mode cull_disabled;
uniform vec2 half_size;
uniform float bulge;
uniform float open = 0.0;
uniform float side = 1.0;            // 1 the upper lid, -1 the lower
varying vec2 lid;
//NOISE//
void vertex() {
	float u = UV.x * 2.0 - 1.0;
	float arch = sqrt(max(1.0 - u * u, 0.0)) * half_size.y;
	float shut_at = -0.16 * arch - 0.1;                                   // the line they meet on
	float margin = mix(shut_at, side * arch * 0.97, open);
	float y = mix(side * arch, margin, UV.y);
	float q = u * u + (y * y) / (half_size.y * half_size.y);
	VERTEX = vec3(u * half_size.x, y, bulge * sqrt(max(1.0 - q, 0.0)) + 0.1 + 0.12 * UV.y);
	NORMAL = normalize(vec3(u * 0.5, y / half_size.y * 0.7, 1.0));
	lid = UV;
}
void fragment() {
	float fold = abs(fract(lid.y * 7.0 + fbm(lid * vec2(9.0, 3.0)) * 1.2) - 0.5);
	float vein = smoothstep(0.06, 0.0, abs(vnoise(lid * vec2(16.0, 7.0)) - 0.5));
	vec3 skin = mix(vec3(0.2, 0.05, 0.045), vec3(0.34, 0.12, 0.1), fbm(lid * vec2(14.0, 6.0)));
	skin *= 0.45 + 0.9 * smoothstep(0.0, 0.3, fold);
	skin = mix(skin, vec3(0.3, 0.01, 0.03), vein * 0.6);
	float edge = smoothstep(0.93, 0.99, lid.y);
	ALBEDO = mix(skin, vec3(0.42, 0.09, 0.08), edge);
	ROUGHNESS = mix(0.75, 0.25, edge);
	EMISSION = skin * 0.10;
}
"""
const BALL := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec2 half_size;
uniform float bulge;
uniform float wide = 0.5;            // how far the pupil has opened
varying vec2 at;
//NOISE//
void vertex() {
	vec2 p = UV * 2.0 - 1.0;
	at = p * half_size;
	VERTEX = vec3(at, bulge * sqrt(max(1.0 - dot(p, p), 0.0)) - 0.1);
}
void fragment() {
	float r = length(at);
	if (dot(at / half_size, at / half_size) > 1.0) discard;
	float pupil = mix(0.4, 1.75, wide);
	if (r < pupil) discard;
	float a = atan(at.y, at.x);
	float fibre = vnoise(vec2(a * 22.0, r * 1.6)) * 0.6 + vnoise(vec2(a * 60.0, r * 4.0)) * 0.4;
	vec3 iris = mix(vec3(0.55, 0.08, 0.02), vec3(1.0, 0.6, 0.18), fibre) * (0.35 + 0.65 * smoothstep(pupil, pupil + 0.5, r));
	float vein = smoothstep(0.05, 0.0, abs(vnoise(vec2(a * 14.0, r * 1.3)) - 0.5)) * smoothstep(2.4, 4.5, r);
	vec3 white = mix(vec3(0.62, 0.52, 0.45), vec3(0.6, 0.03, 0.02), vein);
	ALBEDO = mix(iris, white, smoothstep(2.4, 2.55, r)) * (1.0 - 0.6 * smoothstep(2.0, 5.4, r));
}
"""
const PLATE_SHADER := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 at;
//NOISE//
void vertex() { at = VERTEX; }
void fragment() {
	float n = fbm(at.xy * 0.9);
	float crease = abs(fract(length(at.xy / vec2(5.4, 3.1)) * 3.5 + n * 1.3) - 0.5);
	vec3 skin = mix(vec3(0.12, 0.035, 0.03), vec3(0.26, 0.085, 0.07), n) * (0.4 + 1.0 * smoothstep(0.0, 0.25, crease));
	ALBEDO = skin;
	ROUGHNESS = 0.8;
	EMISSION = skin * 0.07;
}
"""

@export var lines: PackedStringArray = []

var open := 0.0
var _lids: Array = []
var _ball: ShaderMaterial
var _gate: CollisionShape3D
var _snd: AudioStreamPlayer3D
var _was := false
var _said := false


func _ready() -> void:
	for side in [1.0, -1.0]:
		var m := _shaded(LID)
		m.set_shader_parameter("half_size", HALF)
		m.set_shader_parameter("bulge", BULGE)
		m.set_shader_parameter("side", side)
		_add(_grid(40, 10), m)
		_lids.append(m)
	_lashes()
	_ball = _shaded(BALL)
	_ball.set_shader_parameter("half_size", HALF)
	_ball.set_shader_parameter("bulge", BULGE - 0.12)
	_add(_grid(36, 24), _ball)
	_add(_plate(), _shaded(PLATE_SHADER))
	# What stops you: the flesh round the way through, and the way itself while it is shut.
	var top := PLATE.y
	for b in [[Vector3(-(WAY * 0.5 + PLATE.x) * 0.5, 0, 0.3), Vector3(PLATE.x - WAY * 0.5, PLATE.y * 2, 1.4)],
			[Vector3((WAY * 0.5 + PLATE.x) * 0.5, 0, 0.3), Vector3(PLATE.x - WAY * 0.5, PLATE.y * 2, 1.4)],
			[Vector3(0, (1.5 + top) * 0.5, 0.3), Vector3(WAY, top - 1.5, 1.4)]]:
		_solid(b[0], b[1])
	_gate = _solid(Vector3(0, 0, 0.5), Vector3(WAY, 3.4, 1.6))
	_snd = AudioStreamPlayer3D.new()
	_snd.stream = load("res://assets/sounds/arena/wet.ogg")
	_snd.unit_size = 14.0
	add_child(_snd)


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var p := to_local(player.global_position) if player else Vector3(0, 0, 99)
	var inside := absf(p.x) < WAY and absf(p.z) < 2.4
	var on := AfterImage.there() and (Blink.shut or Blink.after > 0.12) or (inside and open > 0.9)
	if on != _was:
		_was = on
		_snd.pitch_scale = 0.6 if on else 0.75
		_snd.play()
		if on and not _said and p.length() < 16.0:
			_said = true
			var level := StoryLevel.of(self)
			if level:
				level.say(lines)
	open = move_toward(open, 1.0 if on else 0.0, delta * (3.2 if on else 2.0))
	var k := smoothstep(0.0, 1.0, open)
	for m in _lids:
		m.set_shader_parameter("open", k)
	_ball.set_shader_parameter("wide", clampf(k * 1.3 - 0.3, 0.0, 1.0) * (0.94 + 0.06 * sin(Time.get_ticks_msec() * 0.004)))
	_gate.disabled = open > 0.75


func _shaded(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ArenaNoise.make_shader(code)
	return m


func _add(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-PLATE.x, -PLATE.y, -1), Vector3(PLATE.x * 2, PLATE.y * 2, 4))
	add_child(mi)
	return mi


func _solid(at: Vector3, size: Vector3) -> CollisionShape3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = size
	b.add_child(c)
	b.position = at
	add_child(b)
	return c


# A sheet of quads; the shaders put it where it belongs by its UV.
static func _grid(w: int, h: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in h + 1:
		for x in w + 1:
			st.set_uv(Vector2(float(x) / w, float(y) / h))
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(float(x) / w - 0.5, float(y) / h - 0.5, 0))
	for y in h:
		for x in w:
			var i := y * (w + 1) + x
			for k in [i, i + 1, i + w + 1, i + 1, i + w + 2, i + w + 1]:
				st.add_index(k)
	return st.commit()


# Flesh from the eye's rim out to a rectangle.
static func _plate() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 97:
		var a := i * TAU / 96.0
		var d := Vector2(cos(a), sin(a))
		var far := d * minf(PLATE.x / maxf(absf(d.x), 0.001), PLATE.y / maxf(absf(d.y), 0.001))
		var near := d * HALF
		st.set_normal(Vector3(-d.x * 0.5, -d.y * 0.5, 1).normalized())
		st.add_vertex(Vector3(near.x, near.y, 0.12))
		st.set_normal(Vector3.BACK)
		st.add_vertex(Vector3(far.x, far.y, 0.45))
	return st.commit()


# They ride on the lids' edges.
func _lashes() -> void:
	const CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec2 half_size;
uniform float bulge;
uniform float open = 0.0;
uniform float side = 1.0;
void vertex() {
	float u = UV.x;
	float arch = sqrt(max(1.0 - u * u, 0.0)) * half_size.y;
	float margin = mix(-0.16 * arch - 0.1, side * arch * 0.97, open);
	float q = u * u + (margin * margin) / (half_size.y * half_size.y);
	vec3 root = vec3(u * half_size.x, margin, bulge * sqrt(max(1.0 - q, 0.0)) + 0.2);
	float bend = mix(-side * 0.35, side * 0.7, open);
	VERTEX = root + vec3(VERTEX.x + u * 0.5 * UV.y, bend * UV.y, 0.75 * UV.y);
}
void fragment() { ALBEDO = vec3(0.012, 0.006, 0.006); }
"""
	for side in [1.0, -1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 38:
			var u := (i + 0.5) / 38.0 * 1.84 - 0.92
			for v in [[-0.035, 0.0], [0.035, 0.0], [0.0, 1.0 if side > 0.0 else 0.6]]:
				st.set_uv(Vector2(u, v[1]))
				st.add_vertex(Vector3(v[0], 0, 0))
		var m := _shaded(CODE)
		m.set_shader_parameter("half_size", HALF)
		m.set_shader_parameter("bulge", BULGE)
		m.set_shader_parameter("side", side)
		_add(st.commit(), m)
		_lids.append(m)
