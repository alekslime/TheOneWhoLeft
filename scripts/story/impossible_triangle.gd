class_name ImpossibleTriangle
extends Node3D
# A Penrose triangle of Heaven's stone, floating high over the plaza against the sky, left of the
# sun. From where you come in (looking up at it, see heaven_story.gd) its three beams close into a
# loop that cannot exist; walk on and it comes apart, three beams that never met. Its reflection in
# the water never closes.
#
# How: three beams at right angles, A -> B -> C -> D, laid so that D is straight behind A as seen
# from `eye`. The last beam grows thicker toward D by exactly as much as it is further away, so its
# end looks the same size as the corner at A (that end is the corner at A, scaled up about the eye).

## The spot it closes from: the eye of a player standing where the level starts.
@export var eye := Vector3(0.0, 1.55, 43.8)
## Which way from the eye the corner A is, in degrees: right of straight ahead (-Z), and up.
@export var bearing := -26.0
@export var elevation := 20.0
@export var distance := 42.0             # from the eye to A
@export var edge := 16.0                 # each beam, corner to corner
@export var width := 2.6

var arena: Node3D                         # set by heaven_story.gd before it is built

# Its own stone: one tone for each way a face can point, as in the drawing, and only a little of the
# haze, or at that distance it would be white on white.
const SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled;
varying vec3 n;
void vertex() {
	n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	float l = dot(normalize(n), normalize(vec3(0.35, 0.6, -0.72))) * 0.5 + 0.5;      // lit from the sun, behind it
	vec3 stone = vec3(0.84, 0.8, 0.74) * mix(0.26, 1.0, l);
	ALBEDO = mix(stone, vec3(0.85, 0.79, 0.69), 0.12);
}
"""


func build() -> void:
	var az := deg_to_rad(bearing)
	var el := deg_to_rad(elevation)
	var look := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	# Three axes at right angles whose sum points along `look`; one as near upright as it can be.
	var side := (Vector3.UP - look * look.dot(Vector3.UP)).normalized()
	var e2 := look / sqrt(3.0) + side * sqrt(2.0 / 3.0)
	var axes: Array[Vector3] = [e2.rotated(look, TAU / 3.0), e2, e2.rotated(look, -TAU / 3.0)]
	var corners: Array[Vector3] = [eye + look * distance]
	for e in axes:
		corners.append(corners[-1] + e * edge)
	var grow := corners[3].distance_to(eye) / corners[0].distance_to(eye)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(0, 0, 0))          # no fluting or carving in the marble shader
	for i in 3:
		var along := axes[i]
		var a := axes[(i + 1) % 3]
		var b := axes[(i + 2) % 3]
		var far := grow if i == 2 else 1.0
		_beam(st, corners[i] - along * width * 0.5, corners[i + 1] + along * width * 0.5 * far, a, b, width * 0.5, width * 0.5 * far)
	var mesh := st.commit()
	var stone := ShaderMaterial.new()
	stone.shader = Shader.new()
	stone.shader.code = SHADER
	for parent in [arena._world, arena._mirror]:
		var mi := MeshInstance3D.new()
		mi.name = "ImpossibleTriangle"
		mi.mesh = mesh
		mi.material_override = stone
		mi.layers = arena.MARBLE_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


# A square beam from `from` to `to`, half as wide as `r0` at the start and `r1` at the end.
func _beam(st: SurfaceTool, from: Vector3, to: Vector3, a: Vector3, b: Vector3, r0: float, r1: float) -> void:
	var p: Array[Vector3] = []
	for end in [[from, r0], [to, r1]]:
		for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(end[0] + (a * k.x + b * k.y) * end[1])
	var centre := (from + to) * 0.5
	for q in [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]:
		var v: Array[Vector3] = [p[q[0]], p[q[1]], p[q[2]], p[q[3]]]
		# Clockwise seen from outside (Godot's front), whichever way the axes turn.
		var out := (v[0] + v[2]) * 0.5 - centre
		if (v[1] - v[0]).cross(v[2] - v[0]).dot(out) > 0.0:
			v.reverse()
		var n := (v[1] - v[0]).cross(v[2] - v[0]).normalized()
		st.set_normal(n if n.dot(out) > 0.0 else -n)      # flat: one tone per face
		for t in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(v[t])
