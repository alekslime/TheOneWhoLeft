@tool
extends RefCounted
# What the Lodger looks like: a man too tall for a door, all arm, with nothing on the front of his head.
# Joints for the same rough people as kit_people.gd. Faces +Z, origin on the floor.

const People := preload("res://scripts/kit/kit_people.gd")

# Left and right, unless a pose says otherwise, are mirrored: only the left (x < 0) is written down.
const POSES := {
	"stand": {"hip": Vector3(0, 1.16, 0), "neck": Vector3(0, 1.97, -0.03), "head": Vector3(0.02, 2.17, 0.07),
		"shoulder": Vector3(-0.2, 1.9, -0.02), "elbow": Vector3(-0.27, 1.36, 0.0), "hand": Vector3(-0.23, 0.82, 0.08),
		"knee": Vector3(-0.11, 0.6, 0.04), "foot": Vector3(-0.12, 0.05, 0.0)},
	"walk": {"hip": Vector3(0, 1.13, 0), "neck": Vector3(0, 1.9, 0.14), "head": Vector3(-0.03, 2.06, 0.28),
		"shoulder": Vector3(-0.2, 1.84, 0.1), "elbow": Vector3(-0.28, 1.34, 0.28), "hand": Vector3(-0.2, 0.98, 0.62),
		"knee": Vector3(-0.1, 0.66, 0.24), "foot": Vector3(-0.11, 0.05, 0.36),
		"elbow_r": Vector3(0.28, 1.32, -0.12), "hand_r": Vector3(0.25, 0.8, -0.2), "knee_r": Vector3(0.1, 0.6, -0.1), "foot_r": Vector3(0.11, 0.08, -0.45)},
	"reach": {"hip": Vector3(0, 1.08, -0.12), "neck": Vector3(0, 1.72, 0.3), "head": Vector3(0, 1.82, 0.52),
		"shoulder": Vector3(-0.2, 1.7, 0.24), "elbow": Vector3(-0.36, 1.5, 0.66), "hand": Vector3(-0.17, 1.62, 1.18),
		"knee": Vector3(-0.12, 0.62, 0.2), "foot": Vector3(-0.13, 0.05, 0.15),
		"knee_r": Vector3(0.12, 0.58, -0.3), "foot_r": Vector3(0.12, 0.08, -0.62)},
	"lean": {"hip": Vector3(0, 1.16, -0.1), "neck": Vector3(0, 1.66, 0.42), "head": Vector3(0.02, 1.6, 0.66),
		"shoulder": Vector3(-0.2, 1.62, 0.36), "elbow": Vector3(-0.27, 1.12, 0.46), "hand": Vector3(-0.2, 0.7, 0.62),
		"knee": Vector3(-0.11, 0.6, -0.06), "foot": Vector3(-0.12, 0.05, -0.1)},
	"crouch": {"hip": Vector3(0, 0.62, -0.25), "neck": Vector3(0, 1.0, 0.3), "head": Vector3(0.04, 1.05, 0.52),
		"shoulder": Vector3(-0.21, 0.96, 0.24), "elbow": Vector3(-0.42, 0.55, 0.36), "hand": Vector3(-0.3, 0.05, 0.56),
		"knee": Vector3(-0.32, 0.72, 0.18), "foot": Vector3(-0.24, 0.05, -0.1)},
	"sit": {"hip": Vector3(0, 0.58, -0.05), "neck": Vector3(0, 1.4, -0.08), "head": Vector3(0.0, 1.6, 0.0),
		"shoulder": Vector3(-0.2, 1.33, -0.07), "elbow": Vector3(-0.34, 0.92, 0.16), "hand": Vector3(-0.19, 0.84, 0.64),
		"knee": Vector3(-0.17, 0.72, 0.5), "foot": Vector3(-0.17, 0.05, 0.42)},
}
static var _made := {}


static func make(pose: String) -> ArrayMesh:
	if _made.has(pose):
		return _made[pose]
	var p: Dictionary = POSES[pose]
	var j := {}
	for k: String in p:
		if k in ["hip", "neck", "head"] or k.ends_with("_r"):
			continue
		j[k + "_l"] = p[k]
		j[k + "_r"] = p.get(k + "_r", p[k] * Vector3(-1, 1, 1))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	People._limb(st, p["hip"], p["neck"], 0.135, 0.62)
	People._limb(st, p["neck"], p["head"], 0.036, 1.0)
	for s in ["_l", "_r"]:
		var hip: Vector3 = p["hip"] + Vector3(-0.09 if s == "_l" else 0.09, -0.02, 0)
		for b in [[p["neck"], j["shoulder" + s], 0.05], [j["shoulder" + s], j["elbow" + s], 0.036], [j["elbow" + s], j["hand" + s], 0.029],
				[hip, j["knee" + s], 0.056], [j["knee" + s], j["foot" + s], 0.04],
				[j["foot" + s], j["foot" + s] + Vector3(0, -0.01, 0.16), 0.035]]:
			People._limb(st, b[0], b[1], b[2], 1.0)
		var along: Vector3 = (j["hand" + s] - j["elbow" + s]).normalized()
		for f in 4:                        # the fingers go on for too long
			var side := Vector3((f - 1.5) * 0.028, 0, 0.0)
			People._limb(st, j["hand" + s] + side, j["hand" + s] + side * 1.9 + along * (0.25 - absf(f - 1.4) * 0.03), 0.009, 1.0)
	var skull := SphereMesh.new()
	skull.radius = 0.105
	skull.height = 0.36
	skull.radial_segments = 14
	skull.rings = 9
	st.append_from(skull, 0, Transform3D(Basis(Vector3.RIGHT, 0.16), p["head"] + Vector3(0, 0.03, 0.02)))
	st.generate_normals()
	_made[pose] = st.commit()
	return _made[pose]
