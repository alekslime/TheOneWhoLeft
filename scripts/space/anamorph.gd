class_name Anamorph
extends Node3D
# Wreckage adrift that is a picture from one spot only: his house, with a light on. The picture is cut
# into pieces and every piece pushed away from `eye` along the line of sight, and made larger by as much,
# so that from there nothing has moved. One step to the side and it is rubbish.

const ArenaNoise := preload("res://scripts/arena_noise.gd")
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
varying float shade;
//NOISE//
float box(vec2 p, vec2 at, vec2 half_size) { vec2 d = abs(p - at) - half_size; return max(d.x, d.y); }
void vertex() { shade = COLOR.r; }
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, UV.y * 2.0 - 1.0) * vec2(1.5, 1.0);      // y up
	float wall = box(p, vec2(0.0, -0.45), vec2(0.78, 0.4));
	float roof = max(-p.y - 0.05, abs(p.x) * 0.62 + p.y - 0.55 + 0.02 * sin(p.x * 40.0));
	float chimney = box(p, vec2(0.42, 0.42), vec2(0.075, 0.26));
	float ground = box(p, vec2(0.0, -0.9), vec2(1.45 - 0.2 * vnoise(p * 7.0), 0.06));
	float tree = min(box(p, vec2(-1.15 + 0.04 * sin(p.y * 9.0), -0.3), vec2(0.028, 0.6)),
			min(box(vec2(p.x + p.y * 0.8, p.y), vec2(-1.1, 0.16), vec2(0.018, 0.2)), box(vec2(p.x - p.y * 0.7, p.y), vec2(-1.2, 0.2), vec2(0.016, 0.22))));
	float all = min(min(min(wall, roof), min(chimney, ground)), tree);
	if (all > 0.0) discard;
	float grain = fbm(p * vec2(3.0, 40.0));
	vec3 col = vec3(0.23, 0.2, 0.19) * (0.6 + 0.7 * grain);
	if (wall < 0.0) col *= 0.75 + 0.35 * step(0.12, fract(p.y * 13.0));
	if (roof < 0.0) col = vec3(0.15, 0.1, 0.1) * (0.7 + 0.6 * fbm(p * 22.0));
	if (chimney < 0.0 && roof > 0.0) col = vec3(0.24, 0.11, 0.09) * (0.7 + 0.5 * grain);
	if (min(ground, tree) < 0.0 && wall > 0.0) col = vec3(0.09, 0.075, 0.07);
	if (box(p, vec2(0.0, -0.58), vec2(0.13, 0.27)) < 0.0) col = vec3(0.05, 0.03, 0.03);      // the door
	for (float s = -1.0; s < 2.0; s += 2.0) {
		vec2 at = vec2(s * 0.46, -0.42);
		if (box(p, at, vec2(0.155, 0.165)) < 0.0) col = vec3(0.1, 0.08, 0.075);
		if (box(p, at, vec2(0.13, 0.14)) < 0.0 && min(abs(p.x - at.x), abs(p.y - at.y)) > 0.012)
			col = s > 0.0 ? vec3(1.0, 0.62, 0.22) * (0.85 + 0.15 * vnoise(vec2(TIME * 5.0, 0.0))) : vec3(0.03, 0.035, 0.05);
	}
	if (length((p - vec2(0.0, 0.2)) * vec2(1.0, 1.0)) < 0.09) col = vec3(0.03, 0.03, 0.04);   // attic
	col *= 1.0 - 0.5 * smoothstep(0.02, 0.0, -all);
	ALBEDO = col * shade * (FRONT_FACING ? 1.0 : 0.45);
}
"""

## Where it must be seen from, in this node's space. The picture hangs at the origin, facing +Z.
@export var eye := Vector3(0, 0, 16)
@export var size := Vector2(21, 14)
@export var spread := Vector2(0.38, 3.4)     # nearest and farthest, as a part of the way from the eye
@export var pieces := Vector2i(11, 7)
@export var seed_number := 5


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	var pts := {}
	for y in pieces.y + 1:
		for x in pieces.x + 1:
			var inner := Vector2(float(x > 0 and x < pieces.x), float(y > 0 and y < pieces.y))
			pts[Vector2i(x, y)] = (Vector2(x, y) + Vector2(rng.randf_range(-0.36, 0.36), rng.randf_range(-0.36, 0.36)) * inner) / Vector2(pieces)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in pieces.y:
		for x in pieces.x:
			var c := [pts[Vector2i(x, y)], pts[Vector2i(x + 1, y)], pts[Vector2i(x + 1, y + 1)], pts[Vector2i(x, y + 1)]]
			for half in ([[0, 1, 2], [0, 2, 3]] if rng.randf() < 0.5 else [[0, 1, 3], [1, 2, 3]]):
				var far := rng.randf_range(spread.x, spread.y)
				# Tilted a little too: each corner its own distance, on its own line of sight.
				for i in half:
					var on := Vector3((c[i].x - 0.5) * size.x, (c[i].y - 0.5) * size.y, 0)
					st.set_uv(c[i])
					st.set_color(Color.WHITE)
					st.add_vertex(eye + (on - eye) * far * rng.randf_range(0.93, 1.07))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = ArenaNoise.make_shader(SHADER)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
