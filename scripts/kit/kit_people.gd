@tool
extends RefCounted
# People, low and rough on purpose (it is a retro screen): capsules between joints, a flattened
# trunk, a round head. A pose is a handful of joint positions; the body is one mesh and the head
# another, so they can be dressed differently (a guest's suit and sack, a prisoner's bare skin).
# Origin on the floor, facing +Z.

# joint -> position. Missing joints are not drawn.
const POSES := {
	# On a chair whose seat is 0.46 up, hands on the lap.
	"sit": {
		"front": Vector3(0, 0, 1),
		"hip": Vector3(0, 0.56, -0.04), "neck": Vector3(0, 1.12, -0.1), "head": Vector3(0, 1.27, -0.06),
		"shoulder_l": Vector3(-0.2, 1.06, -0.1), "elbow_l": Vector3(-0.25, 0.82, 0.04), "hand_l": Vector3(-0.15, 0.66, 0.28),
		"shoulder_r": Vector3(0.2, 1.06, -0.1), "elbow_r": Vector3(0.25, 0.82, 0.04), "hand_r": Vector3(0.15, 0.66, 0.28),
		"hip_l": Vector3(-0.1, 0.54, 0.0), "knee_l": Vector3(-0.11, 0.55, 0.44), "foot_l": Vector3(-0.12, 0.07, 0.5),
		"hip_r": Vector3(0.1, 0.54, 0.0), "knee_r": Vector3(0.11, 0.55, 0.44), "foot_r": Vector3(0.13, 0.07, 0.52),
	},
	# On its back, head toward -Z, one arm flung out.
	"lie": {
		"front": Vector3(0, 1, 0),
		"hip": Vector3(0, 0.13, 0.05), "neck": Vector3(0, 0.12, -0.52), "head": Vector3(0.05, 0.12, -0.68),
		"shoulder_l": Vector3(-0.2, 0.12, -0.46), "elbow_l": Vector3(-0.3, 0.09, -0.18), "hand_l": Vector3(-0.27, 0.06, 0.08),
		"shoulder_r": Vector3(0.2, 0.12, -0.46), "elbow_r": Vector3(0.48, 0.09, -0.62), "hand_r": Vector3(0.66, 0.06, -0.86),
		"hip_l": Vector3(-0.1, 0.12, 0.07), "knee_l": Vector3(-0.15, 0.13, 0.5), "foot_l": Vector3(-0.2, 0.08, 0.92),
		"hip_r": Vector3(0.1, 0.12, 0.07), "knee_r": Vector3(0.14, 0.2, 0.48), "foot_r": Vector3(0.12, 0.08, 0.9),
	},
	# Sat on the floor against a wall behind it (-Z), knees up, head dropped.
	"slump": {
		"front": Vector3(0, 0.35, 1),
		"hip": Vector3(0, 0.15, 0.0), "neck": Vector3(0, 0.66, -0.17), "head": Vector3(0.07, 0.74, -0.03),
		"shoulder_l": Vector3(-0.2, 0.6, -0.17), "elbow_l": Vector3(-0.3, 0.33, -0.08), "hand_l": Vector3(-0.36, 0.05, 0.12),
		"shoulder_r": Vector3(0.2, 0.6, -0.17), "elbow_r": Vector3(0.27, 0.36, 0.1), "hand_r": Vector3(0.14, 0.4, 0.34),
		"hip_l": Vector3(-0.1, 0.14, 0.02), "knee_l": Vector3(-0.13, 0.42, 0.38), "foot_l": Vector3(-0.16, 0.06, 0.72),
		"hip_r": Vector3(0.1, 0.14, 0.02), "knee_r": Vector3(0.16, 0.2, 0.5), "foot_r": Vector3(0.22, 0.06, 0.9),
	},
}

# bone: [from, to, radius]
const BONES := [["shoulder_l", "elbow_l", 0.052], ["elbow_l", "hand_l", 0.044], ["shoulder_r", "elbow_r", 0.052],
	["elbow_r", "hand_r", 0.044], ["hip_l", "knee_l", 0.075], ["knee_l", "foot_l", 0.058], ["hip_r", "knee_r", 0.075],
	["knee_r", "foot_r", 0.058], ["shoulder_l", "shoulder_r", 0.06], ["hip_l", "hip_r", 0.09]]


# [body mesh, head mesh] for a pose.
static func make(pose: String) -> Array:
	var j: Dictionary = POSES[pose]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The trunk: a capsule from the hips to the neck, flattened front to back.
	_limb(st, j["hip"], j["neck"], 0.17, 0.62, j["front"])
	for b in BONES:
		_limb(st, j[b[0]], j[b[1]], b[2], 1.0)
		_limb(st, j[b[1]], j[b[1]], b[2] * 0.9, 1.0)          # a knuckle at the joint
	_limb(st, j["neck"], j["head"] + (j["neck"] - j["head"]) * 0.4, 0.05, 1.0)
	st.generate_normals()
	var body := st.commit()
	var head := SphereMesh.new()
	head.radius = 0.11
	head.height = 0.25
	head.radial_segments = 8
	head.rings = 5
	var hs := SurfaceTool.new()
	hs.begin(Mesh.PRIMITIVE_TRIANGLES)
	hs.append_from(head, 0, Transform3D(Basis(), j["head"]))
	return [body, hs.commit()]


# A capsule from a to b; `flat` squashes it toward `front` (the trunk is thinner front to back).
static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, r: float, flat: float, front := Vector3.BACK) -> void:
	var c := CapsuleMesh.new()
	c.radius = r
	var along := b - a
	c.height = along.length() + r * 2.0
	c.radial_segments = 6
	c.rings = 1
	var y := along.normalized() if along.length() > 0.001 else Vector3.UP
	var z := front - y * front.dot(y)
	if z.length() < 0.05:
		z = Vector3.RIGHT - y * y.x
	z = z.normalized()
	var x := y.cross(z).normalized()
	var basis := Basis(x, y, z) * Basis.from_scale(Vector3(1.0, 1.0, flat))
	st.append_from(c, 0, Transform3D(basis, (a + b) * 0.5))
