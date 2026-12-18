class_name Portal
extends Node3D
# A doorway into somewhere else. Place two Portals and point each `target` at the other: looking
# into one shows the view out of the other, and walking through moves you there with your speed and
# facing kept. The two can be far apart, at any angle (a wall door that comes out of a floor hatch
# turns your gravity with it), so a cupboard can open onto a cathedral.
#
# `target` can also be any Node3D, even a scaled one: then this is a window (`traversable` off)
# that shows the place around `target` as if it were behind this one. A dollhouse whose window
# shows the real room, live, is a Portal inside a scaled-down copy pointing at a marker in the room.
#
# The node's origin is the centre of the opening; it opens toward +Z (the side you look from).
# Leave at least a metre of free floor behind it: the player's body steps in before the camera
# crosses. Cost: one more render of the scene, at `resolution` of the screen, but only while it is
# on screen and closer than `render_distance`. Keep one or two in view at once on integrated GPUs.

const SCREEN_LAYER := 1 << 19        # render layer 20: portal screens, as the player sees them
const ECHO_LAYER := 1 << 18          # render layer 19: what recursive portals see of each other
const DEPTH := 0.6                   # the screen is a box this deep, so it never clips at the plane

@export var target: Node3D
@export var size := Vector2(2.0, 3.0)
@export var traversable := true
## Its own screen shows up in its view, so two portals facing each other go on forever.
## Costs nothing extra: two views take turns, each showing the other's last frame.
@export var recursive := false
@export_range(0.25, 1.0) var resolution := 0.5
@export var render_distance := 60.0

var _vps: Array[SubViewport] = []
var _cams: Array[Camera3D] = []
var _screen: MeshInstance3D
var _echo: MeshInstance3D
var _mat: ShaderMaterial
var _echo_mat: ShaderMaterial
var _turn := 0
var _warm := 0                       # frames rendered, so the echo never shows an empty view
var _prev_side := 1.0

static var _shader: Shader


func _ready() -> void:
	for i in (2 if recursive else 1):
		var vp := SubViewport.new()
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.handle_input_locally = false
		vp.gui_disable_input = true
		vp.scaling_3d_scale = 1.0
		add_child(vp)
		var cam := Camera3D.new()
		cam.current = true
		vp.add_child(cam)
		_vps.append(vp)
		_cams.append(cam)

	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D view : source_color, filter_linear;
uniform float shown = 0.0;          // 0 = too far away to draw what is beyond: a dark opening
void fragment() {
	ALBEDO = mix(vec3(0.01, 0.008, 0.008), texture(view, SCREEN_UV).rgb, shown);
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.set_shader_parameter("view", _vps[0].get_texture())
	_screen = _make_screen(_mat, SCREEN_LAYER)
	if recursive:
		_echo_mat = ShaderMaterial.new()
		_echo_mat.shader = _shader
		_echo_mat.set_shader_parameter("shown", 1.0)
		_echo = _make_screen(_echo_mat, ECHO_LAYER)


func _make_screen(mat: Material, layer: int) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = Vector3(size.x, size.y, DEPTH)
	box.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.position = Vector3(0.0, 0.0, -DEPTH * 0.5)
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


# Maps a point in front of this portal to the matching point beyond `target`.
func link() -> Transform3D:
	if target is Portal:
		return target.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * global_transform.affine_inverse()
	return target.global_transform * global_transform.affine_inverse()


func _process(_delta: float) -> void:
	var main := get_viewport().get_camera_3d()
	if main == null or target == null or _cams.has(main):
		return
	main.cull_mask &= ~ECHO_LAYER
	var local := global_transform.affine_inverse() * main.global_position
	var away := main.global_position.distance_to(global_position)
	_mat.set_shader_parameter("shown", 1.0 - smoothstep(render_distance * 0.75, render_distance, away))
	var on := local.z > -DEPTH and away < render_distance and _in_view(main)
	_screen.visible = local.z > -DEPTH
	if _echo:
		_echo.visible = _screen.visible and _warm > 1
	for vp in _vps:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not on:
		return

	# Recursive: this frame one view renders (seeing the other's last frame on the echo screen)
	# and the player sees it.
	_turn = (_turn + 1) % _vps.size()
	_warm += 1
	var vp := _vps[_turn]
	var cam := _cams[_turn]
	_mat.set_shader_parameter("view", vp.get_texture())
	if _echo_mat:
		_echo_mat.set_shader_parameter("view", _vps[1 - _turn].get_texture())

	var want := Vector2i((Vector2(get_viewport().get_visible_rect().size) * resolution).max(Vector2(16, 16)))
	if vp.size != want:
		vp.size = want
	var m := link()
	var s := m.basis.get_scale().x
	var t := m * main.global_transform
	cam.global_transform = Transform3D(t.basis.orthonormalized(), t.origin)
	cam.fov = main.fov
	cam.far = main.far * s
	cam.environment = main.environment
	cam.attributes = main.attributes
	cam.cull_mask = (main.cull_mask & ~SCREEN_LAYER) | (ECHO_LAYER if recursive else 0)
	# Clip everything between the virtual camera and the far opening (no oblique near plane in
	# Godot, so this is the plane's distance, a little short).
	var exit_n := (m.basis * global_basis.z).normalized()
	var exit_p := m * global_position
	cam.near = maxf(0.05, absf((cam.global_position - exit_p).dot(exit_n)) * 0.98 - 0.05)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _in_view(cam: Camera3D) -> bool:
	var hx := global_basis.x * size.x * 0.5
	var hy := global_basis.y * size.y * 0.5
	for p in [global_position, global_position + hx + hy, global_position - hx + hy, global_position + hx - hy, global_position - hx - hy]:
		if cam.is_position_in_frustum(p):
			return true
	return false


func _physics_process(_delta: float) -> void:
	if not traversable or not (target is Portal):
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or not player.has_method("pass_through"):
		return
	var cam: Node3D = player.get("camera")
	var local := global_transform.affine_inverse() * (cam.global_position if cam else player.global_position)
	var side := local.z
	var inside := absf(local.x) < size.x * 0.5 + 0.1 and absf(local.y) < size.y * 0.5 + 0.6
	# Both sides close to the plane: a teleport elsewhere is not a crossing.
	if _prev_side > 0.0 and _prev_side < 2.0 and side <= 0.0 and side > -2.0 and inside:
		player.pass_through(link())
		var other := target as Portal
		other._prev_side = 1.0
		side = 1.0
	_prev_side = side if absf(side) < 4.0 else signf(side)
