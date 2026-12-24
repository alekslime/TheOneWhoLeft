class_name AmesRoom
extends Node3D
# A room that is square only from its doorway. Every point of a square room `size` big is pushed
# away from the eye (the middle of the doorway, at eye height) along the line you see it on, by a
# factor that is 1 at the back right and `deep` at the back left. From the doorway nothing has moved;
# in fact the far left corner is twice as far and twice as tall, and the floor runs down to it. So
# whoever walks into that corner shrinks to half, and grows again coming out (with a ScaleZone they
# really change size as well). Walk in, and the room goes wrong all round you.
#
# The push is a projective map that keeps the eye where it is, so flat walls stay flat: the floor is
# a real slope you walk on. The node's origin is the middle of the doorway's sill; the room lies
# toward -Z and the doorway opens toward +Z. Put a Portal in the doorway (yaw PI) or build a way in.

@export var size := Vector3(10.0, 3.6, 10.0)       # the square room you think you see: width, height, depth
@export var deep := 2.0                            # how much further the back left corner really is
@export var eye_height := 1.55
@export var door := Vector2(2.8, 3.3)              # the hole in the front wall
@export var cell := 0.5                            # walls are cut this fine, so the pattern bends right

const SHADER := """
shader_type spatial;
render_mode cull_back;
// UV is where the point would be in the square room, so the slabs and bricks look square from the door.
void fragment() {
	vec2 p = UV;
	float kind = COLOR.r;          // 0 floor, 0.5 wall, 1 ceiling
	vec3 c;
	if (kind < 0.25) {
		vec2 cell = abs(fract(p) - 0.5);
		float seam = smoothstep(0.46, 0.5, max(cell.x, cell.y));
		float tone = fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
		c = vec3(0.34, 0.3, 0.27) * (0.85 + 0.25 * tone) * (1.0 - seam * 0.7);
		ROUGHNESS = 0.85;
	} else if (kind < 0.75) {
		vec2 b = vec2(p.x / 0.5 + 0.5 * floor(p.y / 0.18), p.y / 0.18);
		vec2 f = abs(fract(b) - 0.5);
		float mortar = max(smoothstep(0.44, 0.5, f.x), smoothstep(0.38, 0.5, f.y));
		float tone = fract(sin(dot(floor(b), vec2(7.13, 41.7))) * 9137.31);
		c = mix(vec3(0.36, 0.17, 0.12) * (0.8 + 0.35 * tone), vec3(0.2, 0.18, 0.16), mortar);
		c *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.35, p.y));         // grime at the foot
		ROUGHNESS = 0.9;
	} else {
		float plank = abs(fract(p.x / 0.4) - 0.5);
		c = vec3(0.16, 0.11, 0.08) * (1.0 - smoothstep(0.44, 0.5, plank) * 0.6);
		ROUGHNESS = 0.95;
	}
	ALBEDO = c;
}
"""

var _bx := 0.0
var _bz := 0.0


func _ready() -> void:
	_solve()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := size.x * 0.5
	var h := size.y
	var d := size.z
	# Each surface: a corner, its two edges in the square room, its kind, and holes ([u0, v0, u1, v1]).
	_surface(st, Vector3(-w, 0, 0), Vector3(size.x, 0, 0), Vector3(0, 0, -d), 0.0, Vector3.UP)                  # floor
	_surface(st, Vector3(-w, h, 0), Vector3(size.x, 0, 0), Vector3(0, 0, -d), 1.0, Vector3.DOWN)                # ceiling
	_surface(st, Vector3(-w, 0, 0), Vector3(0, 0, -d), Vector3(0, h, 0), 0.5, Vector3.RIGHT)                    # left
	_surface(st, Vector3(w, 0, 0), Vector3(0, 0, -d), Vector3(0, h, 0), 0.5, Vector3.LEFT)                      # right
	_surface(st, Vector3(-w, 0, -d), Vector3(size.x, 0, 0), Vector3(0, h, 0), 0.5, Vector3.BACK)                # back
	var hole := [w - door.x * 0.5, 0.0, w + door.x * 0.5, door.y]
	_surface(st, Vector3(-w, 0, 0), Vector3(size.x, 0, 0), Vector3(0, h, 0), 0.5, Vector3.FORWARD, hole)       # front
	var mesh := st.commit()
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SHADER
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	add_child(mi)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tri := mesh.create_trimesh_shape()
	tri.backface_collision = true
	shape.shape = tri
	body.add_child(shape)
	add_child(body)


# Where a point of the square room really is (local). Works before the node is in the tree.
func to_real(p: Vector3) -> Vector3:
	_solve()
	var eye := Vector3(0, eye_height, 0)
	var v := p - eye
	return eye + v / (1.0 + _bx * v.x + _bz * v.z)


# 1 + b.v is 1 along the front wall, 1/deep at the back left corner and 1 at the back right.
func _solve() -> void:
	_bx = (1.0 - 1.0 / deep) / size.x
	_bz = _bx * size.x * 0.5 / size.z


func _surface(st: SurfaceTool, o: Vector3, a: Vector3, b: Vector3, kind: float, inward: Vector3, hole := []) -> void:
	var nu := maxi(roundi(a.length() / cell), 1)
	var nv := maxi(roundi(b.length() / cell), 1)
	var n := (to_real(o + a) - to_real(o)).cross(to_real(o + b) - to_real(o)).normalized()
	if n.dot(inward) < 0.0:
		n = -n
	st.set_normal(n)
	st.set_color(Color(kind, 0, 0))
	for i in nu:
		for j in nv:
			var u0 := float(i) / nu
			var u1 := float(i + 1) / nu
			var v0 := float(j) / nv
			var v1 := float(j + 1) / nv
			if not hole.is_empty():
				var mu := (u0 + u1) * 0.5 * a.length()
				var mv := (v0 + v1) * 0.5 * b.length()
				if mu > hole[0] and mu < hole[2] and mv > hole[1] and mv < hole[3]:
					continue
			var q := [[u0, v0], [u1, v0], [u1, v1], [u0, v1]]
			var pts: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			for c in q:
				var sq: Vector3 = o + a * c[0] + b * c[1]
				pts.append(to_real(sq))
				uvs.append(Vector2(c[0] * a.length(), c[1] * b.length()))
			# Clockwise seen from inside the room (Godot's front face).
			var order := [0, 1, 2, 0, 2, 3]
			if (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(n) > 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for t in order:
				st.set_uv(uvs[t])
				st.add_vertex(pts[t])
