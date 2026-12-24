class_name Painting
extends Node3D
# Oil paint over a Portal, so a doorway hangs on the wall as a picture. From across the room what is
# behind it (the portal's live view) is smeared into brush strokes, fewer colours, yellow varnish and
# canvas; come close and the paint thins away until it is the place itself, and you can step in.
#
# Put it at the portal's origin with the same facing (it draws just in front, toward +Z) and the
# portal's size. The painting is the same picture from any angle; it is the paint that is a lie.

const ArenaNoise := preload("res://scripts/arena_noise.gd")

@export var size := Vector2(1.8, 2.6)
## Fully painted beyond this distance, gone within `near`.
@export var far := 6.5
@export var near := 1.4

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float paint = 1.0;
//NOISE//
void fragment() {
	// Strokes belong to the canvas (UV), not to the screen, so they stay put as you move.
	float a = fbm(UV * vec2(5.0, 7.0)) * 6.283;
	vec2 dir = vec2(cos(a), sin(a)) * 0.007 * paint;
	vec3 c = vec3(0.0);
	for (int i = -3; i <= 3; i++) {
		c += textureLod(screen, SCREEN_UV + dir * float(i), 2.0 * paint).rgb;
	}
	c /= 7.0;
	c = mix(c, pow(c, vec3(0.8)) * 1.35, paint);                        // lit like a picture
	c = mix(c, floor(c * 6.0 + 0.5) / 6.0, 0.6 * paint);                 // fewer colours
	float weave = sin(UV.x * 700.0) * sin(UV.y * 1000.0) * 0.5 + 0.5;
	float daub = vnoise(UV * vec2(40.0, 55.0));
	c *= mix(1.0, (0.9 + 0.1 * weave) * (0.88 + 0.24 * daub), paint);    // canvas and thick paint
	c = mix(c, c * vec3(1.08, 0.93, 0.66) + vec3(0.02, 0.012, 0.0), 0.7 * paint);      // old varnish
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	c *= mix(1.0, 0.55 + 0.45 * smoothstep(0.0, 0.22, edge), paint);
	ALBEDO = c;
	ALPHA = paint;
}
"""

static var _shader: Shader
var _mat: ShaderMaterial


func _ready() -> void:
	if _shader == null:
		_shader = ArenaNoise.make_shader(SHADER)
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.z = 0.03
	add_child(mi)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := cam.global_position.distance_to(global_position)
	_mat.set_shader_parameter("paint", smoothstep(near, far, d))
