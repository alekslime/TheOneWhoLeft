@tool
class_name Ghost
extends Node3D
# Someone who never got out. A pale figure in a long dress, no face, not quite touching the floor.
# `height` 1.65 is the Hostess, 1.1 the kid.

const Cellar := preload("res://scripts/cellar_arena.gd")
const ArenaNoise := preload("res://scripts/arena_noise.gd")
const SHADER := """
shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_always, shadows_disabled;
uniform float presence = 1.0;
uniform float solid = 0.0;
uniform vec3 tint : source_color = vec3(0.75, 0.82, 0.95);
varying vec3 at;
//NOISE//
void vertex() {
	at = VERTEX;
	float low = 1.0 - clamp(VERTEX.y, 0.0, 1.0);
	VERTEX.x += sin(TIME * 1.7 + VERTEX.y * 5.0) * 0.05 * low;
	VERTEX.z += cos(TIME * 1.3 + VERTEX.y * 4.0) * 0.05 * low;
}
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.6);
	float n = fbm(at.xy * 3.0 + vec2(at.z, -TIME * 0.25));
	float feet = smoothstep(0.0, 0.55, at.y);
	ALBEDO = tint * (0.18 + rim * 1.1 + solid * 0.3) * mix(0.35, 1.0, COLOR.r);
	ALPHA = clamp((0.3 + rim * 0.6 + solid * 0.45) * feet, 0.0, 1.0) * smoothstep(1.0 - presence - 0.15, 1.0 - presence + 0.05, n * 1.2);
}
"""

static var _shader: Shader
static var _figure: ArrayMesh

@export var height := 1.65:
	set(v):
		height = v
		if _mesh:
			_mesh.scale = Vector3.ONE * height / 1.65
@export_range(0.0, 1.0) var presence := 1.0:          # 0 = gone
	set(v):
		presence = v
		if _mat:
			_mat.set_shader_parameter("presence", v)
			_mesh.visible = v > 0.01
@export_range(0.0, 1.0) var solid := 0.0:
	set(v):
		solid = v
		if _mat:
			_mat.set_shader_parameter("solid", v)
@export var faces_player := true

var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _light: OmniLight3D


func _ready() -> void:
	if _shader == null:
		_shader = ArenaNoise.make_shader(SHADER)
		_figure = _make()
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _figure
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh, false, INTERNAL_MODE_FRONT)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.6, 0.72, 1.0)
	_light.omni_range = 5.0
	_light.position.y = height * 0.7
	add_child(_light, false, INTERNAL_MODE_FRONT)
	height = height
	presence = presence
	solid = solid


func _process(_delta: float) -> void:
	_light.light_energy = presence * (0.7 + solid)
	_mesh.position.y = 0.12 + sin(Time.get_ticks_msec() * 0.0013) * 0.05
	if faces_player and not Engine.is_editor_hint():
		var cam := get_viewport().get_camera_3d()
		if cam:
			var to := cam.global_position - global_position
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 0.05)


func fade(to: float, seconds: float) -> Tween:
	var t := create_tween()
	t.tween_property(self, "presence", to, seconds)
	return t


# Dress, shoulders, hanging arms, head and hair (vertex red = how bright: hair is dark).
static func _make() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dress := [Vector2(0.36, 0.0), Vector2(0.3, 0.35), Vector2(0.21, 0.75), Vector2(0.15, 1.0), Vector2(0.18, 1.2), Vector2(0.19, 1.32), Vector2(0.07, 1.41), Vector2(0.05, 1.46)]
	st.append_from(Cellar._lathe(dress, 14, []), 0, Transform3D(Basis.from_scale(Vector3(1, 1, 0.7)), Vector3.ZERO))
	var head := [Vector2(0.0, 1.42), Vector2(0.06, 1.45), Vector2(0.092, 1.53), Vector2(0.09, 1.6), Vector2(0.05, 1.67), Vector2(0.0, 1.685)]
	st.append_from(Cellar._lathe(head, 12, []), 0, Transform3D(Basis(), Vector3(0, 0, 0.015)))
	var hair := [Vector2(0.11, 1.15), Vector2(0.125, 1.4), Vector2(0.112, 1.58), Vector2(0.07, 1.68), Vector2(0.0, 1.71)]
	st.append_from(Cellar._lathe(hair, 10, [0, 1, 2, 3]), 0, Transform3D(Basis.from_scale(Vector3(1, 1, 0.75)), Vector3(0, 0, -0.045)))
	var arm := [Vector2(0.0, -0.62), Vector2(0.028, -0.58), Vector2(0.03, -0.3), Vector2(0.045, 0.0), Vector2(0.0, 0.03)]
	for s in [-1.0, 1.0]:
		st.append_from(Cellar._lathe(arm, 7, []), 0, Transform3D(Basis(Vector3.BACK, s * 0.13), Vector3(s * 0.185, 1.3, 0)))
	return st.commit()
