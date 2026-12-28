class_name AfterImage
extends RefCounted
# Things you can only see with your eyes shut (blink.gd). They are always drawn on a render layer that
# the player's camera leaves out and the picture taken as the lids close keeps, so they are in the
# negative you see behind them; and for Blink.AFTER seconds after you look again they are really there,
# fading. AfterBlock is a floor made of it, HiddenName a word, Runner somebody who was here before you.

const BIT := 1 << 12                 # render layer 13
const ArenaNoise := preload("res://scripts/arena_noise.gd")
const SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.45, 0.95, 0.9);
uniform vec3 box = vec3(0.0);        // the size of a block: draws its edges. Zero = a figure: its outline
uniform float left = 0.0;            // what is left of it, 1 to 0
varying vec3 at;
varying vec3 flat_n;
//NOISE//
void vertex() { at = VERTEX; flat_n = abs(NORMAL); }
void fragment() {
	float n = fbm(at.xz * 1.7 + vec2(at.y, -TIME * 0.35));
	float shape;
	if (box.x > 0.0) {
		vec3 d = box * 0.5 - abs(at) + flat_n * 9.0;      // to the edges of this face
		float e = min(d.x, min(d.y, d.z));
		shape = 0.9 * smoothstep(0.09, 0.02, e) + 0.3 * smoothstep(1.1, 0.0, e) + 0.14 * n;
	} else {
		shape = 0.05 + 1.15 * pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 1.7) + 0.16 * n;
	}
	float going = smoothstep(0.0, 0.28, left) * (left < 0.28 ? 0.45 + 0.55 * step(0.4, fract(TIME * 7.0)) : 1.0);
	ALBEDO = tint * shape * going * (0.55 + 0.6 * left);
}
"""

static var _shader: Shader
static var _core: StandardMaterial3D


static func there() -> bool:
	return Blink.shut or Blink.after > 0.0


static func material(tint := Color(0.45, 0.95, 0.9), box := Vector3.ZERO) -> ShaderMaterial:
	if _shader == null:
		_shader = ArenaNoise.make_shader(SHADER)
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("box", box)
	m.set_shader_parameter("left", 1.0)
	return m


# What stands behind the glow of a figure: nothing at all, so that only its edge burns. Drawn only while
# the figure is.
static func core(mesh: Mesh) -> MeshInstance3D:
	if _core == null:
		_core = StandardMaterial3D.new()
		_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_core.disable_fog = true
		_core.albedo_color = Color(0.004, 0.003, 0.004)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _core
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = BIT
	return m


# Call every frame: on the ordinary layer only while it is there.
static func show_on(v: VisualInstance3D, mat: ShaderMaterial = null) -> void:
	v.layers = BIT | (1 if Blink.after > 0.0 and not Blink.shut else 0)
	if mat:
		mat.set_shader_parameter("left", 1.0 if Blink.shut else Blink.after)
