class_name EnemyModel
extends Node3D

# A Mixamo character plus its animation library. Reusable for the other enemies.

@export var animations: AnimationLibrary
@export var tint: Color = Color.WHITE                    # multiplies the skin
@export var rim_color: Color = Color(0.75, 0.8, 0.85)    # the edge light

var _anim: AnimationPlayer

# A pale edge light, so dark bodies stand out from dark walls in every hall.
const RIM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 rim : source_color = vec3(0.75, 0.8, 0.85);
uniform float strength = 0.34;
uniform float fill = 0.008;
void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.8);
	float far = clamp(length(VERTEX) / 25.0, 0.35, 1.0);      // softer up close
	ALBEDO = rim * (edge * strength * far + fill);
}
"""
static var _rims: Dictionary = {}      # one shared material per colour


func _ready() -> void:
	set_look(tint, rim_color)
	var found := find_children("*", "AnimationPlayer", true, false)
	if found.is_empty() or animations == null:
		push_warning("EnemyModel: missing AnimationPlayer or animation library")
		return
	_anim = found[0]
	_anim.add_animation_library("enemy", animations)
	play("idle")
	# Start each enemy at a different point so a group doesn't move in lockstep.
	if _anim.current_animation != "":
		_anim.seek(randf() * _anim.current_animation_length, true)


# Colours that set one kind of enemy apart from another.
func set_look(skin: Color, rim: Color) -> void:
	tint = skin
	rim_color = rim
	if not _rims.has(rim):
		var mat := ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = RIM_SHADER
		mat.set_shader_parameter("rim", rim)
		_rims[rim] = mat
	for m in find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = _rims[rim]
		if skin == Color.WHITE or m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var base = m.mesh.surface_get_material(i)
			if base is BaseMaterial3D:
				var copy: BaseMaterial3D = base.duplicate()
				copy.albedo_color = base.albedo_color * skin
				m.set_surface_override_material(i, copy)


func play(anim_name: String, speed: float = 1.0, from: float = -1.0) -> void:
	if _anim == null:
		return
	var full := "enemy/" + anim_name
	_anim.speed_scale = speed
	if from >= 0.0:
		_anim.play(full, 0.1)
		_anim.seek(from, true)
	elif _anim.assigned_animation != full:
		_anim.play(full, 0.15)


# Mixamo characters look toward +Z.
func face(target: Vector3) -> void:
	var to := target - global_position
	if Vector2(to.x, to.z).length() > 0.01:
		global_rotation.y = atan2(to.x, to.z)
