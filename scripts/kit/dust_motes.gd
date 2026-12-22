class_name DustMotes
extends CPUParticles3D
# Dust hanging in the air round the player: a few hundred specks drifting in the light, so the air
# of a room is something you can see. World space, re-centred on the camera, so walking through it
# leaves it behind like real dust. One draw call; LOW GRAPHICS halves it (game_settings.gd).

## Colour of the specks (the level's light, faint).
@export var tint := Color(1.0, 0.85, 0.7)
## How far round the camera there is dust.
@export var reach := 9.0


func _ready() -> void:
	amount = 260
	lifetime = 9.0
	preprocess = 9.0
	local_coords = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(reach, reach * 0.5, reach)
	gravity = Vector3.ZERO
	direction = Vector3(0, 1, 0)
	spread = 180.0
	initial_velocity_min = 0.02
	initial_velocity_max = 0.08
	scale_amount_min = 0.6
	scale_amount_max = 1.4
	var fade := Gradient.new()                 # in and out, never popping
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color(1, 1, 1, 1))
	fade.add_point(0.7, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = tint
	m.albedo_texture = _dot()
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 0.6                # not right in your eye
	m.distance_fade_max_distance = 2.2
	m.no_depth_test = false
	quad.material = m
	mesh = quad


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		global_position = cam.global_position


static func _dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 16
	t.height = 16
	return t
