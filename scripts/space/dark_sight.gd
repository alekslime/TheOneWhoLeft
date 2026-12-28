class_name DarkSight
extends MeshInstance3D
# Seeing in a place with no light at all: the afterimage of the room itself. Every edge and a dust of
# points on every surface, drawn from the depth of what is in front of the camera, running outward from
# where you stood when you opened your eyes. Level setting `black` puts one on the player's camera
# (story_level.gd). It fades with Blink.after like everything else that is only there then.

const CODE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(0.42, 0.95, 0.88);
uniform vec3 origin;
uniform float left = 0.0;        // 1 to 0
uniform float front = 100.0;     // how far it has run
uniform float reach = 34.0;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
vec3 view_at(vec2 uv, mat4 inv) {
	float d = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = inv * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
#else
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	return v.xyz / v.w;
}
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec2 px = 1.25 / VIEWPORT_SIZE;
	vec3 c = view_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float zc = -1.0 / c.z;
	float zl = -1.0 / view_at(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX).z;
	float zr = -1.0 / view_at(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX).z;
	float zu = -1.0 / view_at(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX).z;
	float zd = -1.0 / view_at(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX).z;
	// 1/z runs straight across anything flat, so whatever is left of this is an edge.
	float bend = (abs(zl + zr - 2.0 * zc) + abs(zu + zd - 2.0 * zc)) / zc;
	float line = smoothstep(0.0022, 0.012, bend);
	vec3 wp = (INV_VIEW_MATRIX * vec4(c, 1.0)).xyz;
	float far = distance(wp, origin);
	float deep = -c.z;
	vec3 cell = floor(wp * 15.0);
	float grain = step(0.95, hash(cell)) * (0.35 + 0.65 * step(0.5, fract(TIME * 3.0 + hash(cell + 7.0))));
	float shape = line * 1.05 + grain * 0.16 * smoothstep(20.0, 5.0, deep) * smoothstep(0.4, 2.5, deep) + 0.018;
	float ran = front > 90.0 ? 1.0 : smoothstep(front, front - 2.5, far);
	float crest = smoothstep(3.0, 0.0, abs(far - front)) * step(front, reach) * 0.5;
	float going = smoothstep(0.0, 0.35, left) * (left < 0.22 ? 0.5 + 0.5 * step(0.35, fract(TIME * 8.0)) : 1.0);
	float a = (shape * ran + crest * (0.25 + line)) * smoothstep(reach, reach * 0.35, deep) * going;
	ALBEDO = tint * a * step(deep, 200.0);
}
"""

static var _shader: Shader
var _mat: ShaderMaterial
var _front := 100.0


func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.render_priority = 100
	var quad := QuadMesh.new()
	quad.flip_faces = true
	mesh = quad
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	layers = AfterImage.BIT


func _process(delta: float) -> void:
	AfterImage.show_on(self, _mat)
	if Blink.shut:
		_front = 0.0 if Blink.shut_for > 0.1 else 100.0      # the picture behind the lids has all of it
		_mat.set_shader_parameter("origin", global_position)
	else:
		_front = minf(_front + delta * 42.0, 200.0)
	_mat.set_shader_parameter("front", _front)
