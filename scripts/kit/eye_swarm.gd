@tool
class_name EyeSwarm
extends MultiMeshInstance3D
# Eyes on a wall, opening and closing, all looking at you. They fill a `size` rectangle facing +Z.
# One draw call however many there are.

const SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
varying flat vec2 look;
varying flat float seed;
void vertex() {
	vec3 to = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	look = normalize(to).xy;
	seed = INSTANCE_CUSTOM.x;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float t = TIME * (0.5 + seed) + seed * 60.0;
	float lid = 0.62 * (1.0 - smoothstep(0.93, 0.99, sin(t)));
	float edge = lid * (1.0 - p.x * p.x) - abs(p.y);
	if (edge < 0.0) { discard; }
	float r = length(p - look * vec2(0.42, 0.22));
	float vein = smoothstep(0.4, 1.0, length(p)) * (0.5 + 0.5 * sin(atan(p.y, p.x) * 23.0 + seed * 40.0));
	vec3 col = mix(vec3(0.72, 0.66, 0.55), vec3(0.5, 0.05, 0.04), vein * 0.7);
	col = mix(vec3(0.35, 0.03, 0.02) * (0.6 + 0.8 * r), col, smoothstep(0.3, 0.33, r));
	col *= smoothstep(0.12, 0.16, r);
	ALBEDO = col * smoothstep(0.0, 0.12, edge);
	EMISSION = ALBEDO * 0.35;
}
"""

@export var size := Vector2(6, 4):
	set(v):
		size = v
		_fill()
@export var count := 24:
	set(v):
		count = v
		_fill()
@export var eye_size := 0.6:
	set(v):
		eye_size = v
		_fill()
@export var pattern := 1:
	set(v):
		pattern = v
		_fill()

static var _mat: ShaderMaterial


func _ready() -> void:
	_fill()


func _fill() -> void:
	if not is_inside_tree():
		return
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = Shader.new()
		_mat.shader.code = SHADER
	var rng := RandomNumberGenerator.new()
	rng.seed = pattern
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * eye_size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	for i in count:
		var at := Vector3(rng.randf_range(-0.5, 0.5) * size.x, rng.randf_range(-0.5, 0.5) * size.y, 0.01 + i * 0.0005)
		var b := Basis(Vector3.BACK, rng.randf_range(-0.5, 0.5)).scaled(Vector3.ONE * rng.randf_range(0.5, 1.3))
		mm.set_instance_transform(i, Transform3D(b, at))
		mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0))
	multimesh = mm
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
