@tool
extends RefCounted
# The halls' materials by name, shared between every block and prop that asks for the same one.

const ArenaNoise := preload("res://scripts/arena_noise.gd")
const Shaders := preload("res://scripts/arena_shaders.gd")
const Cellar := preload("res://scripts/cellar_arena.gd")
const Hooks := preload("res://scripts/hooks_arena.gd")
const TEX := "res://assets/arena/"
## Walls darken into corners and along the floor (see CONTACT). Off = the old flat look.
const CONTACT_SHADING := true
## Age on the kit's surfaces (see GRIME): how much each shader takes. Empty = none.
const GRIME := {"gore": 1.0, "tiles": 0.9, "floor": 0.8, "wood": 0.6, "marble": 0.5, "paper": 0.45}

# name -> [texture, tint, metres per repeat, how much of `flesh` and `blood` it takes]
const WALLS := {
	"brick": ["wall_brick", Color(0.9, 0.8, 0.76), 1.15, 1.0, 1.0],
	"concrete": ["wall_concrete", Color(0.85, 0.78, 0.74), 2.4, 1.0, 1.0],
	"dark_brick": ["wall_brick", Color(0.38, 0.3, 0.28), 1.4, 0.15, 0.25],
	"ceiling": ["wall_concrete", Color(0.4, 0.35, 0.34), 2.4, 0.4, 0.35],
	"rust": ["cover_rust", Color(0.9, 0.8, 0.72), 2.0, 0.2, 0.8],
	"plate": ["cover_plate", Color(0.75, 0.68, 0.65), 0.9, 0.0, 0.8],
}

# Striped damask above a wooden dado, browned at the edges.
const PAPER_SHADER := """
shader_type spatial;
uniform vec3 paper = vec3(0.34, 0.27, 0.17);
uniform vec3 print = vec3(0.2, 0.06, 0.05);
uniform float zoom = 1.0;            // the same paper in a giant's house
uniform float ground_y = 0.0;
uniform float top_height = 3.0;
varying vec3 wp;
varying vec3 wn;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float h = (wp.y - ground_y) / zoom;
	float high = top_height / zoom;
	vec2 p = vec2(dot(wp.xz, vec2(-wn.z, wn.x)) / zoom, h);
	if (abs(wn.y) > 0.7) { p = wp.xz / zoom; }
	vec2 c = vec2(p.x / 0.5, p.y / 0.7);
	c.x += 0.5 * mod(floor(c.y), 2.0);
	vec2 f = fract(c) - 0.5;
	f.x = abs(f.x);
	float a = atan(f.y, f.x);
	float leaf = 1.0 - smoothstep(0.0, 0.03, length(f) - 0.2 - 0.13 * cos(a * 5.0) * cos(a));
	float core = 1.0 - smoothstep(0.05, 0.08, length(f));
	float stripe = step(0.5, fract(p.x / 1.0)) * 0.12;
	float age = fbm(p * 0.7);
	vec3 col = paper * (0.9 + stripe);
	col = mix(col, print, clamp(leaf - core, 0.0, 1.0) * 0.75);
	col *= 0.45 + 0.9 * age;
	col *= 1.0 - 0.6 * smoothstep(high - 1.2, high, h + age * 0.8);
	float rough = 0.95;
	if (h < 0.95) {                                        // dado: panels under a rail
		float q = fract(p.x / 0.8);
		float groove = step(0.07, q) * step(q, 0.93) * step(0.16, h) * step(h, 0.78);
		float edge = smoothstep(0.0, 0.05, abs(q - 0.07)) * smoothstep(0.0, 0.05, abs(h - 0.78));
		col = vec3(0.13, 0.065, 0.035) * (0.7 + 0.6 * vnoise(vec2(p.x * 22.0, p.y * 2.0))) * mix(1.15, 0.8, groove) * (0.6 + 0.4 * edge);
		col *= h > 0.87 ? 1.5 : 1.0;
		rough = 0.6;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
"""

# Pale stone in big blocks, with grey veins.
const MARBLE_SHADER := """
shader_type spatial;
varying vec3 wp;
varying vec3 wn;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	bool flat_top = abs(wn.y) > 0.7;
	vec2 p = flat_top ? wp.xz : vec2(dot(wp.xz, vec2(-wn.z, wn.x)), wp.y);
	vec2 b = flat_top ? p / 1.5 : vec2(p.x / 2.0 + 0.5 * mod(floor(p.y), 2.0), p.y);
	vec2 id = floor(b);
	vec2 f = abs(fract(b) - 0.5);
	float joint = smoothstep(0.485, 0.497, max(f.x, f.y));
	vec2 q = p + hash21(id) * 37.0;
	float vein = 1.0 - smoothstep(0.0, 0.07, abs(fbm(q * 0.9 + fbm(q * 1.7) * 1.4) - 0.48));
	vec3 col = vec3(0.62, 0.59, 0.54) * (0.82 + 0.2 * hash21(id + 5.0)) * (0.8 + 0.35 * fbm(p * 0.6));
	col = mix(col, vec3(0.27, 0.25, 0.27), vein * 0.6);
	col *= 1.0 - joint * 0.6;
	ALBEDO = col;
	ROUGHNESS = 0.4 + vein * 0.2;
	SPECULAR = 0.35;
}
"""

static var _made: Dictionary = {}
static var _shaders: Dictionary = {}


static func surface(name: String, flesh: float = 0.0, blood: float = 0.0) -> Material:
	var key := "%s|%.2f|%.2f" % [name, flesh, blood]
	if not _made.has(key):
		_made[key] = _make(name, flesh, blood)
	return _made[key]


static func _shader(id: String, code: String) -> Shader:
	if not _shaders.has(id):
		# Per block, so a room below ground is not "under" the blood line of the one above it.
		for u in ["ground_y", "top_height"]:
			code = code.replace("uniform float %s" % u, "instance uniform float %s" % u)
		# The gore walls already darken toward floor and ceiling themselves.
		_shaders[id] = ArenaNoise.make_shader(_with_contact(code, id != "gore", GRIME.get(id, 0.0)))
	return _shaders[id]


# Contact shading, the cheap kind: a room's walls darken where they meet the floor, the ceiling and
# each other, and its floor and ceiling darken toward the walls. No extra pass and no geometry
# lookups: each KitBlock tells its shader its own size (kit_half) and where its wall's floor and top
# are (kit_wall), and the darkening is worked out from where the pixel sits on the box. Blocks that
# do not set kit_half (stairs, balls, props) are left as they were.
const CONTACT := """
instance uniform vec3 kit_half = vec3(0.0);
instance uniform vec2 kit_wall = vec2(0.0);   // x: floor below the block's bottom, y: whole wall height
varying vec3 kit_lp;
varying vec3 kit_ln;
varying vec3 kit_wp;
float kit_contact() {
	if (kit_half.x <= 0.0) { return 1.0; }
	vec3 kc_d = kit_half - abs(kit_lp);              // distance to the box's own edges, per axis
	vec3 kc_n = abs(kit_ln);
	float kc_ao = 1.0;
	if (kc_n.y > 0.7) {                              // a floor or a ceiling: the walls stand on its edges
		if (min(kit_half.x, kit_half.z) < 1.25) { return 1.0; }
		kc_ao = smoothstep(0.1, 1.9, kc_d.x) * smoothstep(0.1, 1.9, kc_d.z);
	} else {                                      // a wall: floor, ceiling and the corners
		float kc_along = kc_n.x > kc_n.z ? kit_half.z : kit_half.x;
		float kc_da = kc_n.x > kc_n.z ? kc_d.z : kc_d.x;
		if (kit_half.y < 0.75 || kc_along < 0.6) { return 1.0; }
		float kc_corner = mix(0.35, 1.0, smoothstep(0.2, 1.6, kc_da));
		if (KIT_HEIGHT) {
			float kc_h = kit_lp.y + kit_half.y + kit_wall.x;
			float kc_top = max(kit_wall.y, kit_half.y * 2.0);
			kc_corner *= mix(0.3, 1.0, smoothstep(0.0, 1.4, kc_h)) * mix(0.5, 1.0, smoothstep(0.0, 1.0, kc_top - kc_h));
		}
		kc_ao = kc_corner;
	}
	return mix(0.3, 1.0, kc_ao);
}
"""

# Age, so a long wall stops looking like one texture repeated: its tone drifts, water has run down
# from the ceiling in streaks, damp has crept up from the floor and left a tide mark; floors get
# patches of dirt. World-placed noise, so it carries on across blocks; heights from the block's own
# wall, so it is right in a room built on its side or upside down too.
const GRIME_CODE := """
vec3 kit_grime() {
	if (kit_half.x <= 0.0 || KIT_GRIME <= 0.0) { return vec3(1.0); }
	vec3 kg_n = abs(kit_ln);
	vec3 kg = vec3(1.0);
	if (kg_n.y > 0.7) {
		vec2 kg_p = kit_wp.xz;
		float kg_dirt = smoothstep(0.55, 0.8, fbm(kg_p * 0.45 + 7.0));
		kg *= (0.62 + 0.7 * fbm(kg_p * 0.2)) * mix(1.0, 0.5, kg_dirt);
	} else {
		float kg_u = kg_n.x > kg_n.z ? kit_wp.z : kit_wp.x;
		float kg_h = kit_lp.y + kit_half.y + kit_wall.x;
		float kg_top = max(kit_wall.y, kit_half.y * 2.0);
		kg *= 0.6 + 0.75 * fbm(vec2(kg_u, kit_wp.y) * 0.2);
		float kg_len = 1.0 + 3.5 * vnoise(vec2(kg_u * 0.6, 9.0));
		float kg_streak = smoothstep(0.55, 0.78, vnoise(vec2(kg_u * 1.7, 0.5)))
			* smoothstep(kg_top - kg_len, kg_top - 0.2, kg_h) * (0.6 + 0.4 * vnoise(vec2(kg_u * 9.0, kg_h * 0.7)));
		kg *= 1.0 - 0.62 * kg_streak;
		float kg_line = 0.35 + 0.7 * fbm(vec2(kg_u * 0.35, 3.0));
		float kg_damp = 1.0 - smoothstep(kg_line - 0.15, kg_line + 0.04, kg_h);
		float kg_mark = 1.0 - smoothstep(0.0, 0.09, abs(kg_h - kg_line));
		kg *= mix(vec3(1.0), vec3(0.5, 0.48, 0.4), kg_damp);
		kg *= 1.0 - 0.35 * kg_mark;
	}
	return mix(vec3(1.0), kg, KIT_GRIME);
}
"""


static func _with_contact(code: String, height: bool, grime := 0.0) -> String:
	var at := code.find("void vertex()")
	var frag := code.find("void fragment()")
	if frag < 0:
		return code
	var decl := "const bool KIT_HEIGHT = %s;\nconst float KIT_GRIME = %.2f;\n%s%s" % ["true" if height else "false", grime if code.contains("//NOISE//") else 0.0, CONTACT, GRIME_CODE if code.contains("//NOISE//") else "vec3 kit_grime() { return vec3(1.0); }\n"]
	if at < 0:                                     # no vertex function: give it one
		code = code.insert(frag, decl + "void vertex() {\n\tkit_lp = VERTEX;\n\tkit_ln = NORMAL;\n\tkit_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n}\n")
	else:
		code = code.insert(at, decl)
		var open := code.find("{", code.find("void vertex()")) + 1
		code = code.insert(open, "\n\tkit_lp = VERTEX;\n\tkit_ln = NORMAL;\n\tkit_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;")
	# The end of fragment(): find its closing brace and darken whatever it ended up with.
	var start := code.find("{", code.find("void fragment()"))
	var depth := 0
	for i in range(start, code.length()):
		var ch := code[i]
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				return code.insert(i, "\tALBEDO *= kit_contact() * kit_grime();\n")
	return code


static func _make(name: String, flesh: float, blood: float) -> Material:
	if WALLS.has(name):
		var w: Array = WALLS[name]
		var m := ShaderMaterial.new()
		m.shader = _shader("gore", Shaders.GORE_SHADER)
		m.set_shader_parameter("tex", load(TEX + w[0] + ".png"))
		m.set_shader_parameter("tint", Vector3(w[1].r, w[1].g, w[1].b))
		m.set_shader_parameter("tile", w[2])
		m.set_shader_parameter("flesh_amount", flesh * w[3])
		m.set_shader_parameter("blood_amount", blood * w[4])
		m.set_shader_parameter("patch_lo", 0.62)
		return m
	match name:
		"floor", "slabs":
			var m := ShaderMaterial.new()
			m.shader = _shader("floor", Shaders.FLOOR_SHADER)
			m.set_shader_parameter("tex", load(TEX + "floor.png"))
			m.set_shader_parameter("ritual_on", 0.0)
			m.set_shader_parameter("blood_amount", blood)
			m.set_shader_parameter("crack_energy", flesh)
			m.set_shader_parameter("slab", 1.4 if name == "slabs" else 0.0)
			return m
		"wood", "giant_wood":
			var m := ShaderMaterial.new()
			m.shader = _shader("wood", Cellar.WOOD_SHADER)
			m.set_shader_parameter("plank", 1.56 if name == "giant_wood" else 0.26)
			return m
		"tiles":
			var m := ShaderMaterial.new()
			m.shader = _shader("tiles", Hooks.TILE_SHADER)
			return m
		"plaster", "giant_paper", "marble":
			var m := ShaderMaterial.new()
			m.shader = _shader("marble", MARBLE_SHADER) if name == "marble" else _shader("paper", PAPER_SHADER)
			if name == "giant_paper":
				m.set_shader_parameter("zoom", 6.0)
			return m
		"flesh":
			var m := ShaderMaterial.new()
			m.shader = _shader("flesh", Shaders.FLESH_SHADER)
			m.set_shader_parameter("pulse", 1.0)
			return m
		"blood":
			var m := ShaderMaterial.new()
			m.shader = _shader("pool", Shaders.POOL_SHADER)
			return m
		"steel": return _plain(Color(0.12, 0.1, 0.1), 0.45, 0.8)
		"bone": return _plain(Color(0.62, 0.57, 0.46), 0.85)
		"cloth": return _plain(Color(0.78, 0.7, 0.56), 1.0)
		"sack": return _plain(Color(0.3, 0.24, 0.15), 1.0)
		"suit": return _plain(Color(0.055, 0.045, 0.045), 0.8)
		"glass": return _plain(Color(0.05, 0.13, 0.07), 0.12)
		"carpet": return _plain(Color(0.22, 0.02, 0.025), 1.0)
		"gold": return _plain(Color(0.6, 0.42, 0.16), 0.4, 0.8)
		"paper": return _plain(Color(0.8, 0.75, 0.62), 1.0)
		"black":
			var m := _plain(Color.BLACK, 1.0)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			return m
		"fire": return _glow(Color(1.0, 0.5, 0.15), 3.0)
		"hellfire": return _glow(Color(1.0, 0.06, 0.02), 4.0)
		"bulb": return _glow(Color(1.0, 0.1, 0.05), 5.0)
		"light": return _glow(Color(1.0, 0.95, 0.82), 2.5)
	push_warning("kit: no surface called '%s'" % name)
	return _plain(Color.MAGENTA, 1.0)


static func _plain(c: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m := _plain(c * 0.3, 1.0)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m
