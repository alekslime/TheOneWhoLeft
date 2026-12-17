extends Node

# Builds a chain of walled halls around the player's start, running in one direction, and
# gates progression through them. Waves 1-3 happen in the first hall; clearing the last wave
# of a hall opens its exit door, you walk the corridor to the next hall, the door seals behind
# you and the next wave starts. Each hall is further gone than the last: the cellar under the
# house -> the hall of hooks -> the abattoir -> the breach into hell. The first three halls are
# roofed (you are underground); the open eclipse sky is only revealed in the Breach.
#
# Why rectangles and straight corridors: most enemies chase in a straight line (no navmesh),
# so every hall is a simple rectangle and enemies only ever spawn in the hall you are standing
# in. Cover and pillars are fine, enemies slide around them like before.
#
# Everything is built in the local space of the "Arena" node (x = across, z = forward, y = up,
# floor at y = 0), so the whole chain can run north, south, east or west. The halls have their
# own collision floor, so they don't depend on the terrain under them.
#
# Retro low-res CC0 textures for the base surfaces, with blood, flesh, veins and glowing floor
# cracks generated in the shaders. Plus procedural props. Created by the WaveSpawner, which
# is told which hall is active (spawner.arena_rect) so enemies never spawn outside it.

var size: float = 100.0          # reference size: every hall is a fraction of this (the spawner sets it from arena_size)
var cover_count: int = 12        # scales the random cover in each hall (12 = default amount)
var wall_height: float = 24.0    # 12m above the floor (12m sunk below): tall ruined walls, with the skyline visible over them
var wall_thickness: float = 4.0
var seed_value: int = 7          # same seed = same layout every run
var layout_dir: Vector2 = Vector2.ZERO   # world x/z direction the halls run in. Zero = pick the clearest one

var atmosphere: bool = true      # hell sky, fog, per-hall light, wet floor. false = old look
var backdrop: bool = true        # burning ruined skyline, hell spires, rifts in the sky
var _patch_lo: float = 0.70       # flesh patch threshold for the materials being built
var gore_props: bool = true      # carcasses, chains, gibs, flesh growths
var sound: bool = true           # door sounds, ambience per hall, random creaks and drips (scripts/arena_audio.gd)
var ambient_energy: float = 0.6          # raise this if it gets too dark to play (scales every hall's ambient)
var ground_fog_density: float = 0.12     # extra mist that sits low, around knee height
var ground_fog_height: float = 5.0       # metres above the floor
var hell_upgrade: bool = true            # the Breach as a ruined gothic cathedral (scripts/hell_arena.gd). false = the old Breach
var hell_quality: int = 1                # 0 = lean (integrated GPUs), 1 = full
var hell_glow: bool = true               # bloom on the Breach's emissives. Off is a bit cheaper
var cellar_upgrade: bool = true          # the first hall: vaulted brick, real timber, candlelit table (scripts/cellar_arena.gd)
var hooks_upgrade: bool = true           # the second hall: butcher's tile, wall hooks, swaying carcasses (scripts/hooks_arena.gd)
var abattoir_upgrade: bool = true        # the third hall: disassembly line, machinery, steel walls (scripts/abattoir_arena.gd)

# ── Layout ───────────────────────────────────────────────────────────────────
const DOOR_W := 6.0              # doorway and corridor width (a double gate, three people abreast)
const DOOR_H := 4.6              # doorway height = corridor ceiling height
const CORRIDOR_LEN := 24.0

# One entry per hall. w / l are fractions of `size`. last_wave = clearing it opens the way on
# (-1 = the last hall, endless). The rest is the look: decay climbs from hall to hall.
const STAGES: Array = [
	{
		"name": "THE CELLAR", "sub": "Home. It was never empty.", "kind": "cellar", "w": 0.26, "l": 0.40, "last_wave": 3, "cover": 3, "ceiling": 4.4,
		"flesh": 0.9, "blood": 0.5, "top": 4.4, "patch": 0.5, "crack": 0.0, "hell": 0.0, "ritual": 0.0,
		"ambient": Color(0.5, 0.4, 0.36), "ambient_e": 1.9, "fog": Color(0.05, 0.025, 0.02), "fog_d": 0.008, "sun_e": 0.0,
		"light": Color(1.0, 0.58, 0.32), "light_e": 6.5, "lights": 14, "light_y": 2.9, "light_range": 19.0,
		"rails": false, "growths": 10, "gibs": 6, "fixture": "torch", "slab": 1.4, "pitch": 10.0,
	},
	{
		"name": "THE HALL OF HOOKS", "sub": "They hung their offerings here.", "kind": "hall", "w": 0.28, "l": 0.46, "last_wave": 6, "cover": 2, "ceiling": 5.2,
		"flesh": 0.9, "blood": 0.7, "top": 5.2, "patch": 0.45, "crack": 0.35, "hell": 0.35, "ritual": 0.0,
		"ambient": Color(0.48, 0.36, 0.32), "ambient_e": 1.9, "fog": Color(0.05, 0.025, 0.02), "fog_d": 0.009, "sun_e": 0.0,
		"light": Color(1.0, 0.5, 0.28), "light_e": 6.8, "lights": 10, "light_y": 3.0, "light_range": 19.0,
		"rails": true, "growths": 8, "gibs": 8, "fixture": "sconce", "slab": 2.2, "pitch": 10.0,
	},
	{
		"name": "THE ABATTOIR", "sub": "Salvation through suffering.", "kind": "abattoir", "w": 0.36, "l": 0.48, "last_wave": 9, "cover": 7, "ceiling": 6.5,
		"flesh": 1.0, "blood": 1.0, "top": 6.5, "patch": 0.38, "crack": 1.2, "hell": 0.65, "ritual": 0.0,
		"ambient": Color(0.46, 0.34, 0.31), "ambient_e": 3.0, "fog": Color(0.07, 0.02, 0.016), "fog_d": 0.01, "sun_e": 0.0,
		"light": Color(1.0, 0.36, 0.2), "light_e": 6.5, "lights": 10, "light_y": 4.2, "light_range": 20.0,
		"rails": true, "growths": 14, "gibs": 14, "fixture": "lamp", "slab": 2.4, "pitch": 12.0,
	},
	{
		"name": "THE BREACH", "sub": "It was watching the whole time.", "kind": "breach", "w": 0.42, "l": 0.5, "last_wave": -1, "cover": 6, "ceiling": 0.0,
		"flesh": 1.0, "blood": 1.0, "top": 9.0, "patch": 0.35, "crack": 2.4, "hell": 1.0, "ritual": 1.0,
		"ambient": Color(0.3, 0.05, 0.06), "ambient_e": 0.55, "fog": Color(0.2, 0.022, 0.022), "fog_d": 0.0065, "sun_e": 0.7, "sun_color": Color(1.0, 0.42, 0.32), "gate_depth": 16.0,
		"light": Color(0.9, 0.06, 0.04), "light_e": 2.2, "lights": 10, "light_y": 1.6, "light_range": 26.0,
		"rails": true, "growths": 16, "gibs": 20, "fixture": "vent", "slab": 0.0, "pitch": 12.0,
	},
]

# What drifts through the air of each hall (same order as STAGES).
# drift = constant push, speed = random wander (m/s), size in metres, life in seconds.
const MOTES: Array = [
	{"color": Color(0.75, 0.78, 0.85, 0.5), "amount": 160, "size": 0.05, "drift": Vector3(0.05, -0.06, 0.03), "speed": 0.25, "life": 10.0},   # nave: pale dust
	{"color": Color(0.7, 0.6, 0.6, 0.5), "amount": 140, "size": 0.05, "drift": Vector3(0.0, -0.04, 0.0), "speed": 0.2, "life": 10.0},       # hooks: warm dust
	{"color": Color(0.5, 0.48, 0.46, 0.7), "amount": 260, "size": 0.08, "drift": Vector3(0.12, -0.5, 0.05), "speed": 0.3, "life": 8.0},       # abattoir: falling ash
	{"color": Color(0.9, 0.08, 0.04, 0.9), "amount": 260, "size": 0.06, "drift": Vector3(0.25, 0.9, 0.1), "speed": 0.5, "life": 6.0},          # breach: rising embers
]

const TEX_DIR := "res://assets/arena/"
const HellArena := preload("res://scripts/hell_arena.gd")
const CellarArena := preload("res://scripts/cellar_arena.gd")
const HooksArena := preload("res://scripts/hooks_arena.gd")
const AbattoirArena := preload("res://scripts/abattoir_arena.gd")

# Shared noise used by all three shaders.
# Faint additive beam of coloured light from a window to the floor. Soft at the edges, fades out.
const SHAFT_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(1.0);
uniform float strength = 0.05;
uniform float len = 10.0;
varying float t;
void vertex() {
	t = VERTEX.y / len + 0.5;
}
void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float near = smoothstep(2.0, 9.0, length(VERTEX));     // vanish when the camera is close, so it never fills the screen
	ALBEDO = tint * strength * pow(f, 2.0) * (1.0 - t * 0.8) * near;
	ALPHA = 1.0;
}
"""

const ArenaNoise := preload("res://scripts/arena_noise.gd")

# Walls and cover: retro texture + blood splatter, drips, blood rising from the floor,
# and flesh with pulsing veins creeping down from the top and in patches.
const GORE_SHADER := """
shader_type spatial;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec3 tint = vec3(0.5, 0.4, 0.38);
uniform float tile = 8.0;            // metres per texture repeat
uniform float ground_y = 0.0;
uniform float flesh_amount = 1.0;
uniform float blood_amount = 1.0;
uniform float top_height = 30.0;     // visible wall height, flesh grows toward this
uniform float patch_lo = 0.70;       // lower = flesh patches cover more of the wall
varying vec3 wp;
varying vec3 wn;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float h = wp.y - ground_y;
	bool is_top = abs(wn.y) > 0.7;
	float u = is_top ? wp.x : dot(wp.xz, vec2(-wn.z, wn.x));
	float v = is_top ? wp.z : h;
	vec2 p = vec2(u, v);

	vec3 col = texture(tex, p / tile).rgb * tint;

	// Blood: splatter blotches, pooling up from the floor, long drips.
	float splat = smoothstep(0.74, 0.82, fbm(p * 0.35) + fbm(p * 2.5) * 0.12);
	float rise = 1.0 - smoothstep(0.0, 1.1, h + (fbm(p * 0.8) - 0.5) * 2.0);
	float cx = floor(u * 2.5);
	float hc = hash21(vec2(cx, 1.7));
	float fx = abs(fract(u * 2.5) - 0.5);
	float thin = 1.0 - smoothstep(0.0, 0.12 * hc + 0.03, fx);
	float y0 = 2.0 + hc * top_height * 0.6;
	float drip_len = 2.0 + hash21(vec2(cx, 9.1)) * 9.0;
	float drip = thin * step(h, y0) * (1.0 - smoothstep(0.0, drip_len, y0 - h));
	drip *= (hc > 0.72 && !is_top) ? 1.0 : 0.0;
	float blood = clamp(max(max(splat, rise), drip), 0.0, 1.0) * blood_amount;
	vec3 blood_col = mix(vec3(0.34, 0.015, 0.01), vec3(0.12, 0.005, 0.004), fbm(p * 1.7));
	col = mix(col, blood_col, blood * 0.9);

	// Flesh: creeps down from the top and grows in patches. Veins throb.
	float patch = smoothstep(patch_lo, patch_lo + 0.06, fbm(p * 0.1 + 3.0));
	float up = smoothstep(top_height * 0.6, top_height * 0.9, h + (fbm(p * 0.12) - 0.5) * 14.0);
	float fm = clamp(max(patch * 0.9, up), 0.0, 1.0) * flesh_amount;
	vec2 w = p * 0.5 + vec2(fbm(p * 0.4), fbm(p * 0.4 + 5.0)) * 2.0;
	float ridge = 1.0 - abs(fbm(w) * 2.0 - 1.0);
	float veins = smoothstep(0.82, 0.97, ridge);
	vec3 flesh_col = mix(vec3(0.22, 0.025, 0.03), vec3(0.45, 0.08, 0.07), fbm(p * 1.2));
	flesh_col = mix(flesh_col, vec3(0.1, 0.01, 0.02), veins * 0.6);
	// Darker, and modulated by the brick/concrete underneath so flesh reads as stained stone,
	// not a flat red slab. (Under 8-energy torches the old bright flesh clipped to flat red.)
	float stone = dot(col, vec3(0.3, 0.59, 0.11)) / max(dot(tint, vec3(0.3, 0.59, 0.11)), 0.05);
	flesh_col *= 0.62 * (0.55 + 0.6 * clamp(stone, 0.0, 1.5));
	col = mix(col, flesh_col, fm);

	// Grime and shadow gather where the wall meets the floor and the ceiling.
	if (!is_top) {
		col *= mix(0.4, 1.0, smoothstep(0.0, 1.3, h)) * mix(1.0, 0.6, smoothstep(top_height - 1.4, top_height, h));
	}

	float wet = max(blood, fm);
	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.5, wet);
	SPECULAR = mix(0.2, 0.3, wet);
}
"""

# Floor: dirty concrete, glossy blood pools (SSR reflects the ember lights), hell cracks that glow.
const FLOOR_SHADER := """
shader_type spatial;
uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float tile = 8.0;
uniform float crack_energy = 1.2;
uniform float blood_amount = 1.0;
uniform float ritual_on = 1.0;
uniform vec3 floor_tint = vec3(0.55, 0.57, 0.62);
uniform vec2 ritual_center = vec2(0.0);
uniform float slab = 0.0;           // metres per floor slab, 0 = none
varying vec3 wp;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	vec3 col = texture(tex, p / tile).rgb * floor_tint;
	float grime = fbm(p * 1.1);
	col *= 0.6 + 0.7 * grime;

	// Slabs: the repeating human-sized unit on the floor that makes everything else readable.
	if (slab > 0.0) {
		vec2 sp = p / slab;
		vec2 sf = fract(sp);
		float seam = min(min(sf.x, 1.0 - sf.x), min(sf.y, 1.0 - sf.y)) * slab;
		col *= 0.82 + 0.3 * hash21(floor(sp));
		col = mix(col, col * 0.3, 1.0 - smoothstep(0.015, 0.06, seam));
	}

	float pool_n = fbm(p * 0.11 + 11.0);
	float pool = smoothstep(0.57, 0.63, pool_n);
	float rim = smoothstep(0.52, 0.57, pool_n) * (1.0 - pool);
	float spots = smoothstep(0.72, 0.78, fbm(p * 0.9 + 4.0));
	float wet = max(pool, spots) * blood_amount;
	col = mix(col, vec3(0.2, 0.025, 0.015), rim * 0.8 * blood_amount);
	col = mix(col, vec3(0.14, 0.006, 0.005), wet * 0.95);

	float c = fbm(p * 0.2 + 2.0);
	float crack = 1.0 - smoothstep(0.0, 0.03, abs(c - 0.5));
	crack *= smoothstep(0.4, 0.6, fbm(p * 0.1 + 9.0));
	crack *= 1.0 - wet;

	// Summoning circle etched into the floor around the player's start.
	vec2 rc = p - ritual_center;
	float d = length(rc);
	float ang = atan(rc.y, rc.x);
	float ring1 = 1.0 - smoothstep(0.0, 0.12, abs(d - 7.0));
	float ring2 = 1.0 - smoothstep(0.0, 0.08, abs(d - 5.2));
	float spokes = (1.0 - smoothstep(0.0, 0.05, abs(sin(ang * 4.0)))) * step(5.2, d) * step(d, 7.0);
	float ritual = max(max(ring1, ring2), spokes) * ritual_on;
	col = mix(col, vec3(0.04, 0.012, 0.01), step(d, 7.4) * 0.6 * ritual_on);

	ALBEDO = col;
	ROUGHNESS = clamp(mix(0.7 - grime * 0.2, 0.05, wet), 0.05, 0.8);
	SPECULAR = 0.6;
	// Cracks and ritual lines hold pooled blood: dark, glossy red in the grooves, no emission.
	// crack_energy scales how many cracks a hall has (the Cellar has none).
	float crack_amt = crack * clamp(crack_energy * 0.6, 0.0, 1.0);
	float line = clamp(crack_amt + ritual, 0.0, 1.0);
	float core = smoothstep(0.35, 1.0, line);                          // deeper in the middle, lighter at the meniscus
	vec3 pooled = mix(vec3(0.24, 0.02, 0.014), vec3(0.075, 0.004, 0.004), core);
	ALBEDO = mix(ALBEDO, pooled, line * 0.92);
	ROUGHNESS = mix(ROUGHNESS, 0.08, line);
	SPECULAR = mix(SPECULAR, 0.5, line);
}
"""

# Blood pools: a ragged edge instead of a disc, thick and dark in the middle, thin and redder at
# the rim, with a faint swell so the highlights break up.
const POOL_SHADER := """
shader_type spatial;
varying vec3 wp;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float ragged = (vnoise(wp.xz * 1.6) - 0.5) * 0.5 + (vnoise(wp.xz * 5.0) - 0.5) * 0.2;
	float depth = 1.0 - smoothstep(0.35, 0.8, r + ragged);     // 1 = deep, 0 = the edge
	if (depth <= 0.02) {
		discard;
	}
	ALBEDO = mix(vec3(0.2, 0.012, 0.012), vec3(0.085, 0.003, 0.004), smoothstep(0.1, 0.7, depth));
	ROUGHNESS = mix(0.45, 0.12, smoothstep(0.0, 0.35, depth));
	SPECULAR = 0.35;
	vec2 tilt = vec2(vnoise(wp.xz * 3.0), vnoise(wp.xz * 3.0 + 9.0)) - 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz * 0.25);
}
"""

# Props (carcasses, flesh growths): pulsing wet flesh with veins. Object-space noise, so
# it stays put when the carcasses sway.
const FLESH_SHADER := """
shader_type spatial;
uniform float pulse = 1.0;
uniform float phase = 0.0;
varying vec3 lp;
//NOISE//
void vertex() {
	lp = VERTEX;
}
void fragment() {
	vec3 q = lp * 2.2;
	float n = fbm(q.xy + q.z * 1.3);
	float ridge = 1.0 - abs(fbm(q.yz * 1.5 + q.x) * 2.0 - 1.0);
	float veins = smoothstep(0.8, 0.96, ridge);
	vec3 base = mix(vec3(0.20, 0.02, 0.03), vec3(0.5, 0.1, 0.09), n);
	base = mix(base, vec3(0.08, 0.005, 0.01), veins * 0.6);
	ALBEDO = base;
	ROUGHNESS = 0.4;
	SPECULAR = 0.4;
}
"""

# Hell sky: dark dome, lit red clouds, glowing rifts tearing open, a black eclipse sun.
# Hell sky: a storm of red clouds lit from below by the horizon, rifts tearing open in it,
# lightning (`flash`, driven by hell_arena.gd), and a black eclipse sun.
const SKY_SHADER := """
shader_type sky;
uniform vec3 sun_dir = vec3(0.3, 0.45, 0.84);
uniform float hell = 0.3;
uniform float flash = 0.0;
//NOISE//
void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, 0.0, 1.0);
	vec3 hz = mix(vec3(0.16, 0.1, 0.12), vec3(0.55, 0.045, 0.03), hell);
	vec3 zen = mix(vec3(0.006, 0.007, 0.022), vec3(0.055, 0.003, 0.007), hell);
	vec3 col = mix(hz, zen, pow(up, mix(0.3, 0.5, hell)));
	col += mix(vec3(0.3, 0.13, 0.1), vec3(0.95, 0.07, 0.035), hell) * exp(-abs(d.y) * mix(7.0, 4.2, hell)) * mix(0.55, 0.85, hell);   // glow along the horizon
	if (d.y < 0.0) {
		col = vec3(0.01, 0.01, 0.014);
	}
	vec2 uv = d.xz / (abs(d.y) * 0.8 + 0.35);
	float t = TIME * 0.012;
	// Storm: warped fbm for body, the same field nudged toward the horizon for the lit rims.
	vec2 q = vec2(fbm(uv * 0.8 + vec2(t, 0.0)), fbm(uv * 0.8 + vec2(5.2, 1.3 - t)));
	vec2 cuv = uv * 1.35 + 2.2 * q + vec2(t * 0.7, t * 0.4);
	float c = fbm(cuv);
	float c2 = fbm(cuv + vec2(0.0, 0.16));
	float body = smoothstep(0.34, 0.78, c);
	float rim = clamp((c - c2) * 6.0 + 0.45, 0.0, 1.0);
	vec3 dark = mix(vec3(0.02), vec3(0.03, 0.002, 0.005), hell);
	vec3 lit = mix(vec3(0.14, 0.15, 0.19), vec3(1.0, 0.11, 0.05), hell);
	col = mix(col, dark, body * mix(0.3, 0.8, hell));
	col += lit * pow(rim, 2.0) * body * (0.3 + 0.7 * exp(-up * 2.2)) * mix(0.25, 0.95, hell);
	float rn = fbm(uv * 0.9 + 3.0 + vec2(0.0, t * 3.0));
	float rift = 1.0 - smoothstep(0.0, 0.03, abs(rn - 0.5));
	rift *= smoothstep(0.05, 0.4, d.y);
	col += vec3(0.9, 0.05, 0.03) * rift * 0.9 * mix(0.1, 0.55, hell);
	col += vec3(0.9, 0.2, 0.14) * flash * (0.12 + 0.8 * body) * (0.3 + up);          // lightning inside the clouds
	float a = dot(d, normalize(sun_dir));
	float disc = smoothstep(0.9945, 0.9950, a);
	col += mix(vec3(0.7, 0.75, 0.9), vec3(1.0, 0.08, 0.03), hell) * pow(max(a, 0.0), 80.0) * 0.9;
	col = mix(col, vec3(0.0), disc);
	COLOR = col;
}
"""

# Distant silhouettes: burnt-out towers with fires in the windows, and lava-veined spires.
# Unshaded, does its own haze so it sits properly against the sky.
const BACKDROP_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled;
uniform float lava = 0.0;
uniform float hell = 0.0;
uniform vec3 arena_center = vec3(0.0);
varying vec3 wp;
varying vec3 wn;
//NOISE//
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 horizon = mix(vec3(0.1, 0.105, 0.13), vec3(0.2, 0.025, 0.02), hell);
	float dist = length(wp.xz - arena_center.xz);
	float h = wp.y - arena_center.y;
	bool is_top = wn.y > 0.7;
	float u = dot(wp.xz, vec2(-wn.z, wn.x));
	vec3 col = vec3(0.008, 0.009, 0.013);
	col += horizon * 0.9 * (1.0 - smoothstep(0.0, 45.0, h));
	vec2 cell = vec2(u / 4.0, h / 5.0);
	vec2 id = floor(cell);
	vec2 f = fract(cell);
	float lit = step(0.93, hash21(id + 3.7));
	float win = step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.7) * lit;
	win *= is_top ? 0.0 : 1.0;
	col += mix(vec3(0.85, 0.85, 0.8), vec3(1.0, 0.08, 0.04), hell) * win * 0.85 * (1.0 - lava) * (1.0 - hell * 0.6);
	if (lava > 0.5 || hell > 0.05) {
		float rn = fbm(vec2(u * 0.05, h * 0.04) + TIME * 0.02);
		float vein = 1.0 - smoothstep(0.0, 0.035, abs(rn - 0.5));
		col += vec3(0.9, 0.05, 0.03) * vein * max(lava * 1.0, hell * 0.55);
	}
	col = mix(col, horizon * 0.55, (1.0 - exp(-dist * 0.004)) * 0.5);
	ALBEDO = col;
}
"""

# How much industrial and gory dressing each hall gets (same order as STAGES, see _build_dressing).
const DRESS: Array = [
	{"pipes": false, "beams": false, "drums": 0, "grates": 3, "pools": 6, "streaks": 8, "bodies": 4, "skulls": 3, "spikes": 0},
	{"pipes": true, "beams": true, "drums": 3, "grates": 3, "pools": 10, "streaks": 16, "bodies": 6, "skulls": 4, "spikes": 1},
	{"pipes": true, "beams": true, "drums": 4, "grates": 4, "pools": 14, "streaks": 22, "bodies": 8, "skulls": 5, "spikes": 4},
	{"pipes": false, "beams": true, "drums": 2, "grates": 3, "pools": 14, "streaks": 28, "bodies": 10, "skulls": 8, "spikes": 8},
]

# ── State ────────────────────────────────────────────────────────────────────

var arena_root: Node3D
var ground_y: float = 0.0        # world height of the floor
var built: bool = false

var _player: Node3D
var _spawner: Node
var _rng := RandomNumberGenerator.new()
var _chambers: Array = []        # one Dictionary per hall, see _plan_layout()
var _corridors: Array = []
var _shared: Dictionary = {}     # materials every hall uses
var _m: Dictionary = {}          # materials of the hall (or corridor) being built right now
var _gore_shader: Shader
var _flesh_shader: Shader
var _floor_shader: Shader
var _cover_pos: Array = []       # Vector2 (local) of cover already placed in the hall being built
var _chain_xf: Array = []
var _carcasses: Array = []
var _lights: Array = []
var _drng := RandomNumberGenerator.new()   # its own dice for the dressing, so it never changes the hall layouts
var _motes: Array = []           # one particle emitter of drifting air per hall, same order as STAGES
var _time: float = 0.0

var _stage: int = 0
var _gate_open: bool = false
var _env: Environment
var _sky_mat: ShaderMaterial
var _grade_mat: ShaderMaterial   # the screen shader (crt.gdshader) from the level, gets `hell` each hall
var _sun: DirectionalLight3D
var _sun_base: float = 1.0
var _hell: float = 0.0
var _backdrop_mats: Array = []
var _look_tween: Tween
var _audio: Node
var _cellar: Node3D              # the first hall's dressing, null when cellar_upgrade is off
var _hooks: Node3D               # the Hall of Hooks' dressing, null when hooks_upgrade is off
var _abattoir: Node3D            # the Abattoir's dressing, null when abattoir_upgrade is off
var _cathedral: Node3D           # the Breach's cathedral, null when hell_upgrade is off


func _ready() -> void:
	_build()


func _process(delta: float) -> void:
	if not built:
		return
	_time += delta
	for c in _carcasses:
		if is_instance_valid(c):
			var ph: float = c.get_meta("ph")
			c.rotation.z = sin(_time * 0.5 + ph) * 0.05
			c.rotation.x = cos(_time * 0.37 + ph) * 0.04
	for l in _lights:
		if is_instance_valid(l) and l.visible:
			var ph: float = l.get_meta("ph")
			var base: float = l.get_meta("base")
			var k: float = 1.0      # steady: no flicker
			l.light_energy = base * k
			if l.has_meta("flame"):
				var fl: MeshInstance3D = l.get_meta("flame")
				if is_instance_valid(fl):
					fl.scale = Vector3(1.0, 1.0, 1.0)
					fl.rotation = Vector3.ZERO
	_track_player(delta)


# ── Build ────────────────────────────────────────────────────────────────────

func _build() -> void:
	# Wait for the level's physics bodies to be registered before casting rays.
	await get_tree().physics_frame
	await get_tree().physics_frame

	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		push_warning("ArenaBuilder: no player found, arena not built")
		return
	_spawner = get_parent()

	var level: Node = get_parent().get_parent()
	if level == null:
		level = get_tree().current_scene

	_rng.seed = seed_value
	_drng.seed = seed_value + 99

	# Ground under the player = the floor height of every hall.
	var start: Vector3 = _player.global_position
	var hit: Dictionary = _ray_down(start + Vector3(0, 2, 0), 300.0)
	ground_y = hit["position"].y if not hit.is_empty() else start.y - 1.0

	_plan_layout()
	var dir: Vector2 = _pick_direction(Vector2(start.x, start.z))
	_clear_scenery(Vector2(start.x, start.z), dir)

	# The Arena node: origin at the player's start on the floor, local +z pointing down the halls.
	arena_root = Node3D.new()
	arena_root.name = "Arena"
	level.add_child(arena_root)
	arena_root.global_position = Vector3(start.x, ground_y, start.z)
	arena_root.rotation.y = atan2(dir.x, dir.y)

	_floor_shader = ArenaNoise.make_shader(FLOOR_SHADER)
	_make_shared()

	if atmosphere and hell_upgrade:
		var bc: Dictionary = _chambers[_chambers.size() - 1]
		_cathedral = HellArena.new()
		_cathedral.setup(arena_root, float(bc["w"]), float(bc["v0"]), float(bc["v1"]), float(bc["vp"]), wall_height - 12.0, wall_thickness, ground_y, seed_value, hell_quality)
		_cathedral.set_active(false)     # switched on when the way into the Breach opens

	for c in _chambers:
		_build_chamber(c)
	for k in _chambers.size() - 1:
		_build_corridor(k)

	if atmosphere:
		_apply_atmosphere()
		if _cathedral != null:
			_cathedral.attach_sky(_sky_mat, _env)
			_cathedral.connect_spawner(_spawner)
	if backdrop:
		_build_backdrop()

	# The player starts in the air above the terrain. With a roofed first hall they would land
	# on the roof (and the enemies would spawn up there too), so stand them on the hall floor.
	_place_player(Vector3(start.x, ground_y + 1.0, start.z))

	_start_progression()
	built = true


# Positions of every hall along the local z axis. Hall 0 is centred on the player's start.
func _plan_layout() -> void:
	for i in STAGES.size():
		var st: Dictionary = STAGES[i]
		var w: float = float(st["w"]) * size
		var l: float = float(st["l"]) * size
		var gd: float = float(st.get("gate_depth", 0.0)) if hell_upgrade else 0.0   # extra length behind the invisible wall: the stairs
		l += gd
		var v0: float = -l / 2.0
		if i > 0:
			v0 = float(_chambers[i - 1]["v1"]) + wall_thickness * 2.0 + CORRIDOR_LEN
		_chambers.append({"i": i, "st": st, "w": w, "l": l, "v0": v0, "v1": v0 + l, "vp": v0 + l - gd, "lights": []})


# Everything solid the level has inside the footprint of the whole chain when it runs along d.
# Volume queries (not rays), so thin things like tree trunks are found too.
func _scenery_in_the_way(start: Vector2, d: Vector2) -> Array:
	var space := _player.get_world_3d().direct_space_state
	var v_start: float = float(_chambers[0]["v0"]) - wall_thickness
	var v_end: float = float(_chambers[_chambers.size() - 1]["v1"]) + wall_thickness
	var yaw: float = atan2(d.x, d.y)
	var found: Array = []
	var seg: float = 12.0
	var s: float = v_start
	while s < v_end:
		var vm: float = s + seg / 2.0
		var width: float = DOOR_W + wall_thickness * 2.0
		for c in _chambers:
			if vm >= float(c["v0"]) - wall_thickness and vm <= float(c["v1"]) + wall_thickness:
				width = float(c["w"]) + wall_thickness * 2.0
		var box := BoxShape3D.new()
		box.size = Vector3(width, 40.0, seg)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		# Starts 1.2m above the floor, so bumps in the ground don't count, trees and ruins do.
		q.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(start.x + d.x * vm, ground_y + 1.2 + 20.0, start.y + d.y * vm))
		if _player is CollisionObject3D:
			q.exclude = [(_player as CollisionObject3D).get_rid()]
		found.append_array(space.intersect_shape(q, 64))
		s += seg
	return found


# Picks which of the four directions has the least scenery in the way.
func _pick_direction(start: Vector2) -> Vector2:
	if layout_dir != Vector2.ZERO:
		var d: Vector2 = layout_dir.normalized()
		return Vector2(1, 0) * signf(d.x) if absf(d.x) > absf(d.y) else Vector2(0, 1) * signf(d.y)
	var dirs: Array = [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)]
	var best: Vector2 = dirs[0]
	var best_score: int = 1 << 30
	for d in dirs:
		var score: int = 0
		for r in _scenery_in_the_way(start, d):
			var body := r["collider"] as CollisionObject3D
			var big: bool = true       # solid mesh collision can't be switched off, so it counts a lot
			if body != null:
				var owner_id: int = body.shape_find_owner(int(r["shape"]))
				if owner_id >= 0:
					big = body.shape_owner_get_shape(owner_id, 0) is ConcavePolygonShape3D
			score += 10 if big else 1
		if score < best_score:
			best_score = score
			best = d
	print_verbose("[ArenaBuilder] halls run toward %s (scenery score %d)" % [best, best_score])
	return best


# Tree trunks and other simple colliders left inside the halls would block enemies and you
# for no visible reason, so switch those off. (Their meshes stay: ghost trees. Trimesh
# collision can't be split up, which is why the direction picker avoids it.)
func _clear_scenery(start: Vector2, d: Vector2) -> void:
	var cleared: int = 0
	for r in _scenery_in_the_way(start, d):
		var body := r["collider"] as StaticBody3D
		if body == null:
			continue
		var owner_id: int = body.shape_find_owner(int(r["shape"]))
		if owner_id < 0 or body.shape_owner_get_shape(owner_id, 0) is ConcavePolygonShape3D:
			continue
		if not body.is_shape_owner_disabled(owner_id):
			body.shape_owner_set_disabled(owner_id, true)
			cleared += 1
	if cleared > 0:
		print_verbose("[ArenaBuilder] switched off %d scenery colliders inside the halls" % cleared)


# Puts the player on the first hall's floor a couple of physics frames after the hall's
# colliders exist (doing it in the same frame as the build made the physics server throw the
# player out through the new roof).
func _place_player(pos: Vector3) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if _player == null or not is_instance_valid(_player):
		return
	_player.global_position = pos
	_player.set("velocity", Vector3.ZERO)


func _make_shared() -> void:
	_gore_shader = ArenaNoise.make_shader(GORE_SHADER)
	_flesh_shader = ArenaNoise.make_shader(FLESH_SHADER)

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.12, 0.1, 0.1)
	steel.metallic = 0.8
	steel.roughness = 0.45
	_shared["steel"] = steel

	var meat := StandardMaterial3D.new()
	meat.albedo_color = Color(0.3, 0.025, 0.03)
	meat.roughness = 0.25
	_shared["gib_meat"] = meat

	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.62, 0.57, 0.46)
	bone.roughness = 0.85
	_shared["gib_bone"] = bone

	var wood := StandardMaterial3D.new()    # burnt beams and pews
	wood.albedo_color = Color(0.1, 0.065, 0.05)
	wood.roughness = 0.95
	_shared["wood"] = wood

	var flame := StandardMaterial3D.new()    # fire on braziers and sconces
	flame.albedo_color = Color(0.2, 0.2, 0.2)
	flame.emission_enabled = true
	flame.emission = Color(0.95, 0.92, 0.85)
	flame.emission_energy_multiplier = 4.0
	_shared["flame"] = flame

	var flame_red := StandardMaterial3D.new()    # hell fire
	flame_red.albedo_color = Color(0.2, 0.0, 0.0)
	flame_red.emission_enabled = true
	flame_red.emission = Color(1.0, 0.05, 0.02)
	flame_red.emission_energy_multiplier = 4.5
	_shared["flame_red"] = flame_red

	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color(0.3, 0.05, 0.04)
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.1, 0.05)
	bulb.emission_energy_multiplier = 5.0
	_shared["bulb"] = bulb

	# One soft unlit quad for every particle (dust, ash, embers, sparks). Size comes from the emitter.
	var mote := StandardMaterial3D.new()
	mote.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mote.billboard_keep_scale = true
	mote.vertex_color_use_as_albedo = true
	mote.disable_receive_shadows = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = mote
	_shared["mote_mesh"] = quad

	# Wet blood on the floor, dried blood on walls, black drain plates.
	var pool := ShaderMaterial.new()
	pool.shader = ArenaNoise.make_shader(POOL_SHADER)
	_shared["blood_pool"] = pool
	var wall_blood := StandardMaterial3D.new()
	wall_blood.albedo_color = Color(0.42, 0.02, 0.035)
	wall_blood.roughness = 0.35
	_shared["blood_wall"] = wall_blood
	var drain := StandardMaterial3D.new()
	drain.albedo_color = Color(0.02, 0.02, 0.025)
	drain.roughness = 0.9
	_shared["drain"] = drain
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2.6, 2.6)      # the shader's ragged edge stays well inside this
	_shared["pool_mesh"] = sheet

	# Stained glass: bone white and blood red mostly, a little silver and dried blood.
	var glass: Array = []
	for col in [Color(0.85, 0.88, 0.95), Color(0.85, 0.05, 0.04), Color(0.5, 0.55, 0.65), Color(0.45, 0.02, 0.03)]:
		var gm := StandardMaterial3D.new()
		gm.albedo_color = col * 0.25
		gm.emission_enabled = true
		gm.emission = col
		gm.emission_energy_multiplier = 1.6
		glass.append(gm)
	_shared["glass"] = glass
	_shared["glass_colors"] = [Color(0.85, 0.88, 0.95), Color(0.85, 0.05, 0.04), Color(0.5, 0.55, 0.65), Color(0.45, 0.02, 0.03)]


# ── Materials ────────────────────────────────────────────────────────────────

func _make_mats(flesh: float, blood: float, top_override: float = -1.0) -> Dictionary:
	# Tile sizes are metres per texture repeat, picked so the photo textures come out at real
	# scale: a brick ~0.25m, a diamond-plate group ~0.5m. They used to be 4-8m, which made every
	# brick over a metre long and everything in the arena look tiny next to the player.
	var top: float = wall_height - 12.0
	if top_override > 0.0:
		top = top_override
	var m: Dictionary = {}
	m["wall_ns"] = _gore_mat("wall_concrete", Color(0.85, 0.78, 0.74), 2.4, flesh, blood, top)
	m["wall_ew"] = _gore_mat("wall_brick", Color(0.9, 0.8, 0.76), 1.15, flesh, blood, top)
	m["rust"] = _gore_mat("cover_rust", Color(0.9, 0.8, 0.72), 2.0, flesh * 0.2, blood * 0.8, top)
	m["brick"] = _gore_mat("wall_brick", Color(0.85, 0.75, 0.7), 1.0, flesh * 0.2, blood, top)
	m["concrete"] = _gore_mat("wall_concrete", Color(0.8, 0.72, 0.68), 2.0, flesh * 0.15, blood, top)
	m["corrugated"] = _gore_mat("cover_corrugated", Color(0.8, 0.72, 0.68), 0.9, flesh * 0.2, blood * 0.9, top)
	m["plate"] = _gore_mat("cover_plate", Color(0.75, 0.68, 0.65), 0.9, 0.0, blood * 0.8, top)
	m["rail"] = _gore_mat("cover_rust", Color(0.4, 0.3, 0.28), 1.0, 0.0, blood * 0.3, top)
	# Ceilings: dark stained concrete. Flesh only in a few patches (top_height 999 turns off the
	# "flesh creeps down from the top" band, which swallowed a low ceiling whole) and fewer blood splats.
	m["ceiling"] = _gore_mat("wall_concrete", Color(0.4, 0.35, 0.34), 2.4, flesh * 0.4, blood * 0.35, 999.0)
	m["ceiling"].set_shader_parameter("patch_lo", 0.8)
	# Ribs and beams under the ceiling: dry dark brick. hellstone is wet flesh (gloss + pulsing
	# emission), which lit up like neon against the red lights up there.
	m["rib"] = _gore_mat("wall_brick", Color(0.38, 0.3, 0.28), 1.4, 0.15, 0.25, 999.0)
	m["rib"].set_shader_parameter("patch_lo", 0.82)
	m["hellstone"] = _gore_mat("wall_brick", Color(0.65, 0.5, 0.46), 1.4, 1.0, 1.0, top)
	return m


func _gore_mat(tex_name: String, tint: Color, tile: float, flesh: float, blood: float, top: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _gore_shader
	var path: String = TEX_DIR + tex_name + ".png"
	if ResourceLoader.exists(path):
		mat.set_shader_parameter("tex", load(path))
	mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("tile", tile)
	mat.set_shader_parameter("ground_y", ground_y)
	mat.set_shader_parameter("flesh_amount", flesh)
	mat.set_shader_parameter("blood_amount", blood)
	mat.set_shader_parameter("top_height", top)
	mat.set_shader_parameter("patch_lo", _patch_lo)
	return mat


func _flesh_mat(pulse: float, phase: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _flesh_shader
	mat.set_shader_parameter("pulse", pulse)
	mat.set_shader_parameter("phase", phase)
	return mat


func _floor_mat(blood: float, crack: float, ritual: float, centre_local: Vector3, slab: float = 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _floor_shader
	var path: String = TEX_DIR + "floor.png"
	if ResourceLoader.exists(path):
		mat.set_shader_parameter("tex", load(path))
	var wc: Vector3 = arena_root.to_global(centre_local)
	mat.set_shader_parameter("ritual_center", Vector2(wc.x, wc.z))
	mat.set_shader_parameter("ritual_on", ritual)
	mat.set_shader_parameter("blood_amount", blood)
	mat.set_shader_parameter("crack_energy", crack)
	mat.set_shader_parameter("slab", slab)
	return mat


# ── Geometry helpers (all positions are local to the Arena node, floor at y = 0) ──

func _add_box(box_size: Vector3, pos: Vector3, yaw: float, material: Material, node_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	var shape := CollisionShape3D.new()
	shape.name = "Col"
	var box := BoxShape3D.new()
	box.size = box_size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mesh.mesh = bm
	mesh.material_override = material
	body.add_child(mesh)
	arena_root.add_child(body)
	body.position = pos
	body.rotation.y = yaw
	return body


# Collision only.
func _add_collider(box_size: Vector3, pos: Vector3, node_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = box_size
	shape.shape = box
	body.add_child(shape)
	arena_root.add_child(body)
	body.position = pos


# Visual only, no collision.
func _add_mesh(mesh: Mesh, pos: Vector3, material: Material, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena_root.add_child(mi)
	mi.position = pos
	return mi


func _add_visual_box(box_size: Vector3, pos: Vector3, material: Material, node_name: String) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = box_size
	return _add_mesh(bm, pos, material, node_name)


func _add_multimesh(mesh: Mesh, transforms: Array, material: Material, node_name: String) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena_root.add_child(mmi)     # transforms are local to the Arena node


func _ray_down(from: Vector3, length: float, exclude_player: bool = true) -> Dictionary:
	var space := _player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, length, 0))
	if exclude_player and _player is CollisionObject3D:
		query.exclude = [(_player as CollisionObject3D).get_rid()]
	return space.intersect_ray(query)


# Axis-aligned world rectangle of a hall, which is what the spawner wants.
func _world_rect(u0: float, u1: float, v0: float, v1: float) -> Rect2:
	var a: Vector3 = arena_root.to_global(Vector3(u0, 0, v0))
	var b: Vector3 = arena_root.to_global(Vector3(u1, 0, v1))
	var mn := Vector2(minf(a.x, b.x), minf(a.z, b.z))
	var mx := Vector2(maxf(a.x, b.x), maxf(a.z, b.z))
	return Rect2(mn, mx - mn)


# Random spot in a hall, never in the doorway lanes.
func _rand_in(c: Dictionary, margin: float) -> Vector2:
	var w: float = c["w"]
	var v0: float = c["v0"]
	var v1: float = c.get("vp", c["v1"])
	for attempt in 30:
		var p := Vector2(_rng.randf_range(-w / 2.0 + margin, w / 2.0 - margin), _rng.randf_range(v0 + margin, v1 - margin))
		if absf(p.x) < DOOR_W / 2.0 + 3.0 and (p.y < v0 + 14.0 or p.y > v1 - 14.0):
			continue
		return p
	return Vector2(0.0, (v0 + v1) / 2.0)


# ── One hall ─────────────────────────────────────────────────────────────────

func _build_chamber(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var i: int = c["i"]
	_patch_lo = float(st.get("patch", 0.70))
	_m = _make_mats(float(st["flesh"]), float(st["blood"]), float(st.get("top", -1.0)))
	_patch_lo = 0.70
	_cover_pos.clear()
	_chain_xf.clear()

	# The Breach gets black gothic stone everywhere instead of the brick/concrete/flesh shader.
	var is_breach: bool = _cathedral != null and String(st["kind"]) == "breach"
	if is_breach:
		var hs: Material = _cathedral.stone_material()
		for key in ["wall_ew", "wall_ns", "hellstone", "brick", "concrete", "corrugated", "rib"]:
			_m[key] = hs

	_build_floor(c)
	_build_chamber_walls(c)
	if not is_breach:
		_wall_dressing(c)
	if float(st["ceiling"]) > 0.0:
		var w: float = c["w"]
		var t: float = wall_thickness
		var span: float = float(c["l"]) + t * 2.0
		_add_box(Vector3(w + t * 2.0, 1.5, span), Vector3(0, float(st["ceiling"]) + 0.75, (float(c["v0"]) + float(c["v1"])) / 2.0), 0.0, _m["ceiling"], "Ceiling")

	match String(st["kind"]):
		"cellar":
			_kind_cellar(c)
		"nave":
			_kind_nave(c)
		"hall":
			_kind_hall(c)
		"abattoir":
			_kind_abattoir(c)
		_:
			_kind_breach(c)

	if gore_props:
		if bool(st["rails"]):
			_build_rails(c)
		_build_growths(c, int(st["growths"]))
		_build_gibs(c, int(st["gibs"]))
	_build_dressing(c)
	_build_chamber_lights(c)
	_build_motes(c)
	c["rect"] = _world_rect(-float(c["w"]) / 2.0, float(c["w"]) / 2.0, float(c["v0"]), float(c.get("vp", c["v1"])))
	c["name_idx"] = i


func _build_floor(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var t: float = wall_thickness
	var w: float = c["w"]
	var l: float = c["l"]
	var vm: float = (float(c["v0"]) + float(c["v1"])) / 2.0
	# Solid floor, so the halls don't care what the level has underneath.
	_add_collider(Vector3(w + t * 2.0, 12.0, l + t * 2.0), Vector3(0, -6.0, vm), "Floor%d" % int(c["i"]))
	if not atmosphere:
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(w + 0.5, l + 0.5)
	var mi := MeshInstance3D.new()
	mi.name = "BloodFloor%d" % int(c["i"])
	mi.mesh = plane
	if _cathedral != null and String(st["kind"]) == "breach":
		mi.material_override = _cathedral.floor_material(Vector3(0, 0, (float(c["v0"]) + float(c.get("vp", c["v1"]))) / 2.0))
	else:
		mi.material_override = _floor_mat(float(st["blood"]), float(st["crack"]), float(st["ritual"]), Vector3(0, 0, vm), float(st["slab"]))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena_root.add_child(mi)
	mi.position = Vector3(0, 0.05, vm)    # just above the collision floor so it doesn't z-fight


func _build_chamber_walls(c: Dictionary) -> void:
	var t: float = wall_thickness
	var w: float = c["w"]
	var v0: float = c["v0"]
	var v1: float = c["v1"]
	var bottom: float = -12.0
	var cy: float = bottom + wall_height / 2.0
	var side_len: float = (v1 - v0) + t * 2.0
	var vm: float = (v0 + v1) / 2.0
	_add_box(Vector3(t, wall_height, side_len), Vector3(-(w / 2.0 + t / 2.0), cy, vm), 0.0, _m["wall_ew"], "WallLeft")
	_add_box(Vector3(t, wall_height, side_len), Vector3(w / 2.0 + t / 2.0, cy, vm), 0.0, _m["wall_ew"], "WallRight")
	_end_wall(c, v0 - t / 2.0, int(c["i"]) > 0, "WallBack")
	_end_wall(c, v1 + t / 2.0, int(c["i"]) < STAGES.size() - 1, "WallFront")


# An end wall, with a doorway in the middle when it leads to a corridor.
func _end_wall(c: Dictionary, vc: float, has_door: bool, node_name: String) -> void:
	var t: float = wall_thickness
	var w: float = c["w"]
	var bottom: float = -12.0
	var top: float = bottom + wall_height
	if not has_door:
		_add_box(Vector3(w, wall_height, t), Vector3(0, bottom + wall_height / 2.0, vc), 0.0, _m["wall_ns"], node_name)
		return
	var seg: float = (w - DOOR_W) / 2.0
	for side in [-1.0, 1.0]:
		_add_box(Vector3(seg, wall_height, t), Vector3(side * (DOOR_W / 2.0 + seg / 2.0), bottom + wall_height / 2.0, vc), 0.0, _m["wall_ns"], node_name)
	var lintel_h: float = top - DOOR_H
	_add_box(Vector3(DOOR_W, lintel_h, t), Vector3(0, DOOR_H + lintel_h / 2.0, vc), 0.0, _m["wall_ns"], node_name + "Lintel")


# ── Wall dressing ────────────────────────────────────────────────────────────
# What makes a wall read as a wall at human scale: a base, a cap, regular pilasters, and
# stone frames round the doorways.

func _wall_dressing(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var w: float = c["w"]
	var v0: float = c["v0"]
	var v1: float = c["v1"]
	var vm: float = (v0 + v1) / 2.0
	var ch: float = float(st["ceiling"])
	var top: float = ch if ch > 0.0 else wall_height - 12.0
	var pitch: float = float(st["pitch"])

	for side in [-1.0, 1.0]:
		_add_visual_box(Vector3(0.3, 0.5, v1 - v0), Vector3(side * (w / 2.0 - 0.15), 0.25, vm), _m["concrete"], "Plinth")
		_add_visual_box(Vector3(0.7, 0.5, v1 - v0), Vector3(side * (w / 2.0 - 0.35), top - 0.25, vm), _m["concrete"], "Cornice")
	# End walls: a plinth either side of the doorway (or all the way across where there is none).
	for end in [[v0 + 0.15, int(c["i"]) > 0], [v1 - 0.15, int(c["i"]) < STAGES.size() - 1]]:
		var ev: float = end[0]
		if bool(end[1]):
			var seg: float = (w - DOOR_W) / 2.0 - 0.5
			for side in [-1.0, 1.0]:
				_add_visual_box(Vector3(seg, 0.5, 0.3), Vector3(side * (DOOR_W / 2.0 + 0.5 + seg / 2.0), 0.25, ev), _m["concrete"], "PlinthEnd")
		else:
			_add_visual_box(Vector3(w, 0.5, 0.3), Vector3(0, 0.25, ev), _m["concrete"], "PlinthEnd")

	var n: int = 0
	var v: float = v0 + pitch * 0.6
	while v <= v1 - pitch * 0.4:
		for side in [-1.0, 1.0]:
			_add_box(Vector3(0.7, top, 1.1), Vector3(side * (w / 2.0 - 0.35), top / 2.0 - 0.1, v), 0.0, _m["concrete"], "Pilaster%d" % n)
			n += 1
		v += pitch

	# Portal frames round the doorways (stone jambs and a heavy lintel beam).
	var ends: Array = []
	if int(c["i"]) > 0:
		ends.append(v0 + 0.4)
	if int(c["i"]) < STAGES.size() - 1:
		ends.append(v1 - 0.4)
	for ev in ends:
		for side in [-1.0, 1.0]:
			_add_box(Vector3(0.9, DOOR_H, 0.8), Vector3(side * (DOOR_W / 2.0 + 0.45), DOOR_H / 2.0, ev), 0.0, _m["concrete"], "DoorJamb")
		_add_visual_box(Vector3(DOOR_W + 2.4, 0.8, 0.9), Vector3(0, DOOR_H + 0.4, ev), _m["concrete"], "DoorLintel")


# ── Hall 1: the cellar ───────────────────────────────────────────────────────
# Home, underneath. Squat stone piers and ribs hold up a low roof, barrels and crates are the
# cover, wine racks line the walls, a stair at the back is caved in, and one table is still
# laid for dinner.

func _kind_cellar(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var w: float = c["w"]
	var v0: float = c["v0"]
	var v1: float = c["v1"]
	var ch: float = float(st["ceiling"])
	if atmosphere and cellar_upgrade:
		_cellar = CellarArena.new()
		_cellar.setup(arena_root, w, v0, v1, ch, ground_y, seed_value, _m["wall_ew"])
		_cellar.build_vault()
	# Ordinary timber, lighter than the burnt wood used elsewhere (planks and grain when upgraded).
	var wood: Material
	if _cellar != null:
		wood = _cellar.wood_material()
	else:
		var plain := StandardMaterial3D.new()
		plain.albedo_color = Color(0.36, 0.23, 0.13)
		plain.roughness = 0.9
		wood = plain

	# Piers in two rows, with a stone rib across the roof at every pair.
	var n: int = 0
	var v: float = v0 + 8.0
	while v <= v1 - 6.0:
		for side in [-1.0, 1.0]:
			var u: float = side * w * 0.22
			_add_box(Vector3(1.7, ch, 1.7), Vector3(u, ch / 2.0 - 0.1, v), 0.0, _m["wall_ew"], "Pier%d" % n)
			_add_visual_box(Vector3(2.2, 0.5, 2.2), Vector3(u, 0.25, v), _m["wall_ew"], "PierBase%d" % n)
			_add_visual_box(Vector3(2.2, 0.5, 2.2), Vector3(u, ch - 0.25, v), _m["wall_ew"], "PierCap%d" % n)
			_cover_pos.append(Vector2(u, v))
			n += 1
		_add_visual_box(Vector3(w, 0.6, 0.9), Vector3(0, ch - 0.3, v), _m["rib"], "Rib%d" % n)
		v += 8.0

	# Wine racks against both side walls, bottles on the shelves.
	var glass: Array = _shared["glass"]
	var rv: float = v0 + 7.0
	var rn: int = 0
	while rv <= v1 - 4.0:
		for side in [-1.0, 1.0]:
			if _rng.randf() < 0.3:
				if _cellar != null:
					_cellar.maybe_eyes(Vector3(side * (w / 2.0 - 0.7), 1.4, rv))
				continue
			var rx: float = side * (w / 2.0 - 0.9)
			_add_visual_box(Vector3(0.5, 2.3, 3.2), Vector3(rx, 1.15, rv), wood, "WineRack%d" % rn)
			if _cellar != null:
				_cellar.add_rack(rx, rv, side)
			else:
				for row in 3:
					_add_visual_box(Vector3(0.35, 0.18, 2.8), Vector3(rx - side * 0.12, 0.55 + float(row) * 0.65, rv), _shared["steel"], "Bottles%d" % rn)
			rn += 1
		rv += 7.0

	# The way you came down: stairs against the back wall, caved in near the top.
	var sx: float = -w * 0.3
	for k in 5:
		var sh: float = float(k + 1) * ch / 5.0
		_add_box(Vector3(4.0, sh, 1.0), Vector3(sx, sh / 2.0 - 0.05, v0 + 0.5 + float(4 - k)), 0.0, wood, "CellarStair%d" % k)
	_add_visual_box(Vector3(4.0, 0.6, 1.0), Vector3(sx, ch - 0.3, v0 + 0.5), _m["concrete"], "StairLintel")
	_add_box(Vector3(3.4, 1.4, 1.8), Vector3(sx + 0.8, 0.65, v0 + 6.2), 0.2, _m["concrete"], "StairRubble")
	if _cellar != null:
		_cellar.dress_stairs(sx, v0)
	_cover_pos.append(Vector2(sx, v0 + 6.0))

	# The table, still laid for dinner. Off to one side, clear of the doorway lanes.
	var tx: float = w * 0.33
	var tz: float = (v0 + v1) / 2.0 + 3.0
	_add_box(Vector3(1.7, 0.9, 5.0), Vector3(tx, 0.45, tz), 0.0, wood, "DinnerTable")
	_cover_pos.append(Vector2(tx, tz))
	for k in 4:
		var plate := CylinderMesh.new()
		plate.top_radius = 0.2
		plate.bottom_radius = 0.2
		plate.height = 0.03
		plate.radial_segments = 10
		var px: float = tx + (-0.5 if k % 2 == 0 else 0.5)
		var pz: float = tz - 1.5 + float(k / 2) * 3.0
		_add_mesh(plate, Vector3(px, 0.93, pz), _shared["gib_bone"], "Plate%d" % k)
	for k in 4:
		var cside: float = -1.0 if k % 2 == 0 else 1.0
		var chair := _add_visual_box(Vector3(0.55, 0.9, 0.55), Vector3(tx + cside * 1.5, 0.45, tz - 1.5 + float(k / 2) * 3.0), wood, "Chair%d" % k)
		if k == 3:
			chair.rotation = Vector3(0.0, 0.6, PI / 2.0)
			chair.position.y = 0.28
	if _cellar != null:
		_cellar.dress_table(tx, tz)
	var cl := OmniLight3D.new()
	cl.name = "TableCandle"
	cl.light_color = Color(1.0, 0.7, 0.35)
	cl.omni_range = 9.0
	cl.omni_attenuation = 1.5
	cl.shadow_enabled = false
	arena_root.add_child(cl)
	cl.position = Vector3(tx, 1.4, tz)
	var cbase: float = 1.6
	cl.light_energy = cbase
	cl.set_meta("base", cbase)
	cl.set_meta("ph", _rng.randf_range(0.0, TAU))
	_lights.append(cl)
	(c["lights"] as Array).append(cl)

	# Barrels in clusters, and crates, as cover.
	var placed: int = 0
	var attempts: int = 0
	while placed < 9 and attempts < 300:
		attempts += 1
		var p: Vector2 = _rand_in(c, 3.0)
		if p.length() < 6.0:
			continue
		var close: bool = false
		for q in _cover_pos:
			if p.distance_to(q) < 3.2:
				close = true
				break
		if close:
			continue
		if placed % 3 == 2:
			var yaw: float = _rng.randf_range(-0.5, 0.5)
			_add_box(Vector3(1.5, 1.2, 1.5), Vector3(p.x, 0.5, p.y), yaw, wood, "Crate%d" % placed)
			if _rng.randf() < 0.4:
				_add_box(Vector3(1.1, 0.9, 1.1), Vector3(p.x + 0.2, 1.55, p.y), yaw + 0.3, wood, "CrateTop%d" % placed)
		else:
			for k in _rng.randi_range(2, 3):
				var bp: Vector2 = p + Vector2(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.9, 0.9))
				var barrel := CylinderMesh.new()
				barrel.top_radius = 0.5
				barrel.bottom_radius = 0.5
				barrel.height = 1.1
				barrel.radial_segments = 10
				if _cellar != null:
					_cellar.add_barrel(Vector3(bp.x, 0.0, bp.y), fmod(bp.x * 7.3 + bp.y * 3.1, TAU))
				else:
					_add_mesh(barrel, Vector3(bp.x, 0.55, bp.y), wood, "Barrel%d_%d" % [placed, k])
				_add_collider(Vector3(1.0, 1.1, 1.0), Vector3(bp.x, 0.55, bp.y), "BarrelCol")
		_cover_pos.append(p)
		placed += 1

	_scatter(c, _scaled(int(st["cover"])), [
		{"name": "LowWall", "w": Vector2(3.5, 5), "h": Vector2(1.1, 1.4), "d": Vector2(0.8, 1.2), "weight": 3, "mat": "brick"},
		{"name": "Rubble", "w": Vector2(2.4, 3.6), "h": Vector2(1.0, 1.6), "d": Vector2(2.4, 3.6), "weight": 2, "mat": "concrete"},
	], 4.0)
	if _cellar != null:
		_cellar.finish()


# ── Hall 1: the ruined nave ──────────────────────────────────────────────────
# Two rows of columns (some snapped off), broken pews, rafters hanging open to the sky.

func _kind_nave(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var w: float = c["w"]
	var v0: float = c["v0"]
	var v1: float = c["v1"]
	var col_h: float = 10.5            # the walls are 12m, the columns just under

	var n: int = 0
	var v: float = v0 + 9.0
	while v <= v1 - 9.0:
		for side in [-1.0, 1.0]:
			var u: float = side * w * 0.22
			var broken: bool = _rng.randf() < 0.35
			var h: float = _rng.randf_range(3.0, 6.0) if broken else col_h
			_add_box(Vector3(1.8, h, 1.8), Vector3(u, h / 2.0 - 0.1, v), 0.0, _m["concrete"], "Column%d" % n)
			_add_visual_box(Vector3(2.3, 0.6, 2.3), Vector3(u, 0.3, v), _m["concrete"], "ColumnBase%d" % n)
			if not broken:
				_add_visual_box(Vector3(2.4, 0.6, 2.4), Vector3(u, h - 0.3, v), _m["concrete"], "ColumnCap%d" % n)
			_cover_pos.append(Vector2(u, v))
			if broken:
				_add_box(Vector3(1.3, 0.9, 3.6), Vector3(u + side * 2.0, 0.4, v + _rng.randf_range(-2.5, 2.5)), _rng.randf_range(-0.5, 0.5), _m["concrete"], "FallenColumn%d" % n)
			n += 1
		v += 12.0

	# Pews, knocked about. Real size: ~3m long, chest-high at the back.
	var placed: int = 0
	var attempts: int = 0
	while placed < 14 and attempts < 200:
		attempts += 1
		var p: Vector2 = _rand_in(c, 6.0)
		if p.length() < 11.0:
			continue
		var close: bool = false
		for q in _cover_pos:
			if p.distance_to(q) < 4.0:
				close = true
				break
		if close:
			continue
		var yaw: float = _rng.randf_range(-0.35, 0.35) + (PI / 2.0 if _rng.randf() < 0.25 else 0.0)
		_add_box(Vector3(3.0, 0.95, 0.8), Vector3(p.x, 0.4, p.y), yaw, _shared["wood"], "Pew%d" % placed)
		_cover_pos.append(p)
		placed += 1

	# Rafters, most of the roof is gone.
	var rv: float = v0 + 4.0
	var rn: int = 0
	while rv < v1 - 2.0:
		if _rng.randf() < 0.6:
			# Broken stubs growing out of the wall, snapped off and drooping. Never a full span.
			var side2: float = 1.0 if _rng.randf() < 0.5 else -1.0
			var blen: float = w * _rng.randf_range(0.1, 0.32)
			var beam := _add_visual_box(Vector3(blen, 0.32, 0.4), Vector3(side2 * (w / 2.0 - blen / 2.0), 10.8 + _rng.randf_range(-0.3, 0.4), rv), _shared["wood"], "Rafter%d" % rn)
			beam.rotation.z = -side2 * _rng.randf_range(0.0, 0.25)
			rn += 1
		rv += 6.0

	_scatter(c, _scaled(int(st["cover"])), [
		{"name": "LowWall", "w": Vector2(4, 6), "h": Vector2(1.1, 1.4), "d": Vector2(0.8, 1.2), "weight": 4, "mat": "brick"},
		{"name": "Rubble", "w": Vector2(2.4, 3.6), "h": Vector2(1.0, 1.6), "d": Vector2(2.4, 3.6), "weight": 3, "mat": "concrete"},
		{"name": "Block", "w": Vector2(3, 4), "h": Vector2(2.2, 2.6), "d": Vector2(3, 4), "weight": 1, "mat": "rust"},
	], 7.0)
	_nave_windows(c)


# Broken stained-glass windows between the pilasters, each throwing a coloured light shaft
# and a spot of light across the nave. Panes are missing at random.
func _nave_windows(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var w: float = c["w"]
	var v0: float = c["v0"]
	var v1: float = c["v1"]
	var pitch: float = float(st["pitch"])
	var glass: Array = _shared["glass"]
	var cols: Array = _shared["glass_colors"]
	var pick: Array = [0, 0, 1, 1, 1, 2, 3]      # weights: bone, blood, then a little silver and dried blood
	var shaft_shader := Shader.new()
	shaft_shader.code = SHAFT_SHADER
	var pane_w: float = 1.2
	var pane_h: float = 1.3
	var gap: float = 0.1
	var cy: float = 7.2
	var n: int = 0
	var v: float = v0 + pitch * 0.6 + pitch * 0.5
	while v <= v1 - pitch * 0.4:
		for side in [-1.0, 1.0]:
			var x: float = side * (w / 2.0 - 0.08)
			var main: int = pick[_rng.randi() % pick.size()]
			var alive: int = 0
			for col in 2:
				for row in 4:
					if _rng.randf() < 0.3:
						continue
					var gi: int = main if _rng.randf() < 0.75 else pick[_rng.randi() % pick.size()]
					var pz: float = v + (float(col) - 0.5) * (pane_w + gap)
					var py: float = cy + (float(row) - 1.5) * (pane_h + gap)
					_add_visual_box(Vector3(0.05, pane_h, pane_w), Vector3(x, py, pz), glass[gi], "GlassPane")
					alive += 1
			# Lead frame: one upright, three crossbars.
			_add_visual_box(Vector3(0.12, pane_h * 4.0 + gap * 5.0, 0.12), Vector3(x + side * 0.02, cy, v), _shared["steel"], "WindowUpright")
			for row in 3:
				_add_visual_box(Vector3(0.12, 0.1, pane_w * 2.0 + gap * 3.0), Vector3(x + side * 0.02, cy + (float(row) - 1.0) * (pane_h + gap), v), _shared["steel"], "WindowBar")
			if alive >= 3:
				var tint: Color = cols[main]
				var p0 := Vector3(side * (w / 2.0 - 0.5), cy, v)
				var p1 := Vector3(-side * w * 0.18, 0.0, v + 1.5)
				var dir: Vector3 = (p1 - p0).normalized()
				var sl := SpotLight3D.new()
				sl.name = "WindowLight%d" % n
				sl.light_color = tint
				sl.light_energy = 2.5
				sl.spot_range = 24.0
				sl.spot_angle = 32.0
				sl.shadow_enabled = false
				arena_root.add_child(sl)
				sl.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), p0)
				(c["lights"] as Array).append(sl)
				var length: float = p0.distance_to(p1)
				var cone := CylinderMesh.new()
				cone.top_radius = 1.1          # +Y points at the floor, so the wide end is down there
				cone.bottom_radius = 0.35
				cone.height = length
				cone.radial_segments = 12
				cone.rings = 1
				cone.cap_top = false
				cone.cap_bottom = false
				var sm := ShaderMaterial.new()
				sm.shader = shaft_shader
				sm.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
				sm.set_shader_parameter("len", length)
				var shaft := _add_mesh(cone, (p0 + p1) / 2.0, sm, "LightShaft%d" % n)
				shaft.basis = Basis(Quaternion(Vector3.UP, dir))
			n += 1
		v += pitch


# ── Hall 2: the hall of hooks ────────────────────────────────────────────────
# Long and roofed. A colonnade holds up the ceiling, meat rails run overhead, and low
# barricades stagger down the middle so you can't just back up in a straight line.

func _kind_hall(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var w: float = c["w"]
	var v0: float = c["v0"]
	var v1: float = c["v1"]
	var ch: float = float(st["ceiling"])
	var row_u: float = w * 0.25
	c["row_u"] = row_u
	if atmosphere and hooks_upgrade:
		_hooks = HooksArena.new()
		_hooks.setup(arena_root, w, v0, v1, ch, ground_y, seed_value, _m["wall_ew"])
	var col_vs: Array = []

	var n: int = 0
	var v: float = v0 + 8.0
	while v <= v1 - 8.0:
		col_vs.append(v)
		for side in [-1.0, 1.0]:
			var u: float = side * row_u
			if _hooks != null:
				_add_collider(Vector3(1.6, ch, 1.6), Vector3(u, ch / 2.0, v), "Colonnade%d" % n)
				_hooks.add_column(u, v)
			else:
				_add_box(Vector3(1.6, ch, 1.6), Vector3(u, ch / 2.0, v), 0.0, _m["wall_ew"], "Colonnade%d" % n)
				_add_visual_box(Vector3(2.1, 0.5, 2.1), Vector3(u, 0.25, v), _m["wall_ew"], "ColonnadeBase%d" % n)
				_add_visual_box(Vector3(2.1, 0.5, 2.1), Vector3(u, ch - 0.25, v), _m["wall_ew"], "ColonnadeCap%d" % n)
			_cover_pos.append(Vector2(u, v))
			n += 1
		_add_visual_box(Vector3(w, 0.6, 0.8), Vector3(0, ch - 0.3, v), _m["rib"], "Rib%d" % n)
		v += 10.0
	for side in [-1.0, 1.0]:
		_add_visual_box(Vector3(0.7, 0.7, v1 - v0), Vector3(side * row_u, ch - 0.35, (v0 + v1) / 2.0), _m["rib"], "Beam")

	if _hooks != null:
		_hooks.build_hall(row_u, col_vs)

	# Barricades staggered down the middle (between the pillars), chest high.
	var vb: float = v0 + 13.0
	var k: int = 0
	while vb < v1 - 10.0:
		var u2: float = 2.5 if k % 2 == 0 else -2.5
		_add_box(Vector3(4.5, 1.1, 0.9), Vector3(u2, 0.45, vb), 0.0, _m["brick"], "Barricade%d" % k)
		_cover_pos.append(Vector2(u2, vb))
		vb += 10.0
		k += 1

	_scatter(c, _scaled(int(st["cover"])), [
		{"name": "LowWall", "w": Vector2(3.5, 5), "h": Vector2(1.1, 1.4), "d": Vector2(0.8, 1.2), "weight": 1, "mat": "brick"},
	], 6.0)
	if _hooks != null:
		_hooks.finish()


# ── Hall 3: the abattoir ─────────────────────────────────────────────────────
# The original arena: raised platform with ramps, sandbag nests in the corners, scattered cover.

func _kind_abattoir(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var w: float = c["w"]
	var l: float = c["l"]
	var v0: float = c["v0"]
	var vm: float = (v0 + float(c["v1"])) / 2.0
	if atmosphere and abattoir_upgrade:
		_abattoir = AbattoirArena.new()
		_abattoir.setup(arena_root, w, v0, float(c["v1"]), float(st["ceiling"]), ground_y, seed_value,
			[_flesh_mat(0.3, 0.0), _flesh_mat(0.3, 1.7), _flesh_mat(0.3, 3.1), _flesh_mat(0.3, 4.6)])

	# Platform with a ramp on each side. 2.4m up: you can't jump it (jump is ~1.2m), you take the ramps.
	var pu: float = w * 0.2
	var pv: float = vm + l * 0.1
	var plat := Vector3(8.0, 2.4, 8.0)
	_add_box(plat, Vector3(pu, plat.y / 2.0 - 0.1, pv), 0.0, _m["plate"], "Platform")
	_cover_pos.append(Vector2(pu, pv))
	for dx in [-9.0, -5.0, 5.0, 9.0]:
		_cover_pos.append(Vector2(pu + dx, pv))
	var rise: float = plat.y - 0.1
	var run: float = 6.0
	var angle: float = atan2(rise, run)
	var length: float = sqrt(run * run + rise * rise)
	var thick: float = 0.5
	for side in [1.0, -1.0]:
		var edge_u: float = pu + side * (plat.x / 2.0)
		var mid := Vector2(edge_u + side * run / 2.0, rise / 2.0)
		var normal := Vector2(side * sin(angle), cos(angle))
		var pos2: Vector2 = mid - normal * (thick / 2.0)
		var ramp := _add_box(Vector3(length, thick, 5.0), Vector3(pos2.x, pos2.y, pv), 0.0, _m["plate"], "Ramp")
		ramp.rotation.z = -side * angle
	# A low rim around the platform edge so it reads as a stage, not a block.
	_add_visual_box(Vector3(plat.x + 0.6, 0.3, plat.z + 0.6), Vector3(pu, plat.y - 0.05, pv), _m["wall_ew"], "PlatformRim")
	if _abattoir != null:
		_abattoir.dress_platform(pu, pv, plat)

	# Sandbag crescents in the four corners, facing the middle. Real height ~1.2m.
	var seg_w: float = 2.0
	var h: float = 1.2
	for k in 4:
		var sx: float = 1.0 if k % 2 == 0 else -1.0
		var sz: float = 1.0 if k < 2 else -1.0
		var c2 := Vector2(sx * (w / 2.0 - 8.0), vm + sz * (l / 2.0 - 8.0))
		_cover_pos.append(c2)
		var face: float = atan2(sz, sx) + PI
		for i in 5:
			var phi: float = face + deg_to_rad(-50.0 + i * 25.0)
			var px: float = c2.x + cos(phi) * 4.5
			var pz: float = c2.y + sin(phi) * 4.5
			var nest_yaw: float = atan2(-cos(phi), -sin(phi))
			var nest := _add_box(Vector3(seg_w, h, 1.0), Vector3(px, h / 2.0 - 0.1, pz), nest_yaw, _m["brick"], "Nest%d_%d" % [k, i])
			if _abattoir != null:
				for child in nest.get_children():
					if child is MeshInstance3D:
						child.visible = false      # keep the collider, show real bags
				_abattoir.add_sandbags(Vector3(px, 0.0, pz), nest_yaw, seg_w, h)

	_scatter(c, _scaled(int(st["cover"])), [
		{"name": "LowWall", "dress": "trough", "w": Vector2(4, 7), "h": Vector2(1.1, 1.4), "d": Vector2(0.8, 1.3), "weight": 4, "mat": "brick"},
		{"name": "Block", "dress": "grinder", "w": Vector2(3.5, 5), "h": Vector2(2.2, 2.6), "d": Vector2(3.5, 5), "weight": 3, "mat": "rust"},
		{"name": "Pillar", "dress": "column", "w": Vector2(1.4, 2.0), "h": Vector2(5.5, 6.3), "d": Vector2(1.4, 2.0), "weight": 3, "mat": "wall_ew"},
		{"name": "HighBlock", "dress": "vat", "w": Vector2(5, 7), "h": Vector2(3.0, 3.6), "d": Vector2(5, 7), "weight": 2, "mat": "corrugated"},
	], 5.5)
	if _abattoir != null:
		_abattoir.build_hall(pu, pv)
		_abattoir.finish()


# ── Hall 4: the breach ───────────────────────────────────────────────────────
# Flesh everywhere, hellstone pillars, a glowing rift in the floor.

func _kind_breach(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var vm: float = (float(c["v0"]) + float(c.get("vp", c["v1"]))) / 2.0
	if _cathedral != null:
		_cathedral.build()

	var rift_mat := StandardMaterial3D.new()
	rift_mat.albedo_color = Color(0.05, 0.01, 0.0)
	rift_mat.emission_enabled = true
	rift_mat.emission = Color(1.0, 0.25, 0.04)
	rift_mat.emission_energy_multiplier = 2.2
	var disc := CylinderMesh.new()
	disc.top_radius = 5.0
	disc.bottom_radius = 5.0
	disc.height = 0.06
	disc.radial_segments = 32
	_add_mesh(disc, Vector3(0, 0.09, vm), rift_mat, "Rift")
	_cover_pos.append(Vector2(0, vm))

	var l := OmniLight3D.new()
	l.name = "RiftLight"
	l.light_color = Color(1.0, 0.2, 0.05)
	l.omni_range = 26.0
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	arena_root.add_child(l)
	l.position = Vector3(0, 1.6, vm)
	l.light_energy = 3.5
	l.set_meta("base", 3.5)
	l.set_meta("ph", 0.0)
	_lights.append(l)
	(c["lights"] as Array).append(l)

	if _cathedral != null:
		# Ruined cathedral furniture: broken columns, sarcophagi, standing arch ruins.
		_scatter(c, _scaled(int(st["cover"])), [
			{"name": "Column", "gothic": "column", "w": Vector2(2.1, 2.8), "h": Vector2(7, 12), "d": Vector2(2.1, 2.8), "weight": 4, "mat": "hellstone"},
			{"name": "Sarcophagus", "gothic": "sarcophagus", "w": Vector2(4.5, 6.5), "h": Vector2(1.5, 1.9), "d": Vector2(1.9, 2.6), "weight": 2, "mat": "hellstone"},
			{"name": "ArchRuin", "gothic": "arch", "w": Vector2(6.5, 8.0), "h": Vector2(8, 10), "d": Vector2(1.4, 1.8), "weight": 2, "mat": "hellstone"},
		], 6.0)
	else:
		_scatter(c, _scaled(int(st["cover"])), [
			{"name": "Hellstone", "w": Vector2(2.0, 3.5), "h": Vector2(7, 12), "d": Vector2(2.0, 3.5), "weight": 4, "mat": "hellstone"},
			{"name": "HighBlock", "w": Vector2(5, 7), "h": Vector2(3.0, 3.6), "d": Vector2(5, 7), "weight": 2, "mat": "corrugated"},
			{"name": "LowWall", "w": Vector2(4, 7), "h": Vector2(1.1, 1.4), "d": Vector2(0.8, 1.3), "weight": 2, "mat": "brick"},
		], 6.0)


# ── Cover ────────────────────────────────────────────────────────────────────

func _scaled(n: int) -> int:
	return int(round(float(n) * float(cover_count) / 12.0))


func _scatter(c: Dictionary, count: int, kinds: Array, sep: float) -> void:
	var placed: int = 0
	var attempts: int = 0
	while placed < count and attempts < 300:
		attempts += 1
		var p: Vector2 = _rand_in(c, 7.0)
		if int(c["i"]) == 0 and p.length() < 12.0:
			continue    # keep the player's start clear
		var too_close: bool = false
		for q in _cover_pos:
			if p.distance_to(q) < sep:
				too_close = true
				break
		if too_close:
			continue
		var k: Dictionary = _pick_kind(kinds)
		var w: float = _rng.randf_range(k["w"].x, k["w"].y)
		var h: float = _rng.randf_range(k["h"].x, k["h"].y)
		var d: float = _rng.randf_range(k["d"].x, k["d"].y)
		var yaw: float = deg_to_rad(_rng.randi_range(0, 11) * 15.0)
		if k.has("gothic") and _cathedral != null:
			_cathedral.add_cover(String(k["gothic"]), Vector3(p.x, 0.0, p.y), Vector3(w, h, d), yaw)
		elif k.has("dress") and _abattoir != null:
			_abattoir.add_cover(String(k["dress"]), Vector3(p.x, 0.0, p.y), Vector3(w, h, d), yaw)
		else:
			_add_box(Vector3(w, h, d), Vector3(p.x, h / 2.0 - 0.1, p.y), yaw, _m[k["mat"]], "%s%d" % [k["name"], placed])
		_cover_pos.append(p)
		placed += 1


func _pick_kind(kinds: Array) -> Dictionary:
	var total: float = 0.0
	for k in kinds:
		total += k["weight"]
	var roll: float = _rng.randf() * total
	for k in kinds:
		roll -= k["weight"]
		if roll <= 0.0:
			return k
	return kinds[0]


# ── Corridors and doors ──────────────────────────────────────────────────────

func _build_corridor(k: int) -> void:
	var a: Dictionary = _chambers[k]
	var b: Dictionary = _chambers[k + 1]
	var t: float = wall_thickness
	var sa: Dictionary = a["st"]
	var sb: Dictionary = b["st"]
	_patch_lo = 0.5
	_m = _make_mats((float(sa["flesh"]) + float(sb["flesh"])) / 2.0, (float(sa["blood"]) + float(sb["blood"])) / 2.0, DOOR_H)
	_patch_lo = 0.70

	var va: float = float(a["v1"]) + t          # corridor proper, between the two end walls
	var vb: float = float(b["v0"]) - t
	var vmid: float = (va + vb) / 2.0
	var vfull_mid: float = (float(a["v1"]) + float(b["v0"])) / 2.0
	var vfull: float = float(b["v0"]) - float(a["v1"])
	var cy: float = -12.0 + wall_height / 2.0

	for side in [-1.0, 1.0]:
		_add_box(Vector3(t, wall_height, vb - va), Vector3(side * (DOOR_W / 2.0 + t / 2.0), cy, vmid), 0.0, _m["wall_ew"], "CorridorWall")
	_add_box(Vector3(DOOR_W + t * 2.0, 1.5, vfull), Vector3(0, DOOR_H + 0.75, vfull_mid), 0.0, _m["ceiling"], "CorridorCeiling")
	_add_collider(Vector3(DOOR_W + 2.0, 12.0, vfull), Vector3(0, -6.0, vfull_mid), "CorridorFloor%d" % k)
	if atmosphere:
		var plane := PlaneMesh.new()
		plane.size = Vector2(DOOR_W, vfull)
		var mi := MeshInstance3D.new()
		mi.name = "CorridorFloorMesh%d" % k
		mi.mesh = plane
		mi.material_override = _floor_mat((float(sa["blood"]) + float(sb["blood"])) / 2.0, (float(sa["crack"]) + float(sb["crack"])) / 2.0, 0.0, Vector3.ZERO, 1.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arena_root.add_child(mi)
		mi.position = Vector3(0, 0.05, vfull_mid)

	# Stone ribs and pilasters every few metres, so it reads as a passage and not a box.
	var rv: float = va + 3.0
	var n: int = 0
	while rv < vb - 2.0:
		_add_visual_box(Vector3(DOOR_W, 0.4, 0.5), Vector3(0, DOOR_H - 0.2, rv), _m["concrete"], "CorridorRib%d" % n)
		for side in [-1.0, 1.0]:
			_add_visual_box(Vector3(0.5, DOOR_H, 0.6), Vector3(side * (DOOR_W / 2.0 - 0.25), DOOR_H / 2.0, rv), _m["concrete"], "Pilaster")
		rv += 4.5
		n += 1

	# Dim light, warmer and redder the deeper you go.
	var corridor: Dictionary = {"lights": []}
	for q in [0.3, 0.7]:
		var l := OmniLight3D.new()
		l.name = "CorridorLight"
		l.light_color = (sa["light"] as Color).lerp(sb["light"], 0.5)
		l.omni_range = 16.0
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		arena_root.add_child(l)
		l.position = Vector3(0, 3.3, lerpf(va, vb, q))
		var base: float = 3.4
		l.light_energy = base
		l.set_meta("base", base)
		l.set_meta("ph", _rng.randf_range(0.0, TAU))
		_lights.append(l)
		(corridor["lights"] as Array).append(l)
	_corridors.append(corridor)

	# The exit door of this hall (starts shut) and the seal at the next hall's entrance (starts open).
	a["exit_door"] = _make_door(float(a["v1"]) + t / 2.0, "ExitDoor%d" % k, false)
	b["entry_door"] = _make_door(float(b["v0"]) - t / 2.0, "EntryDoor%d" % (k + 1), true)

	# Amber beacon that only lights once the way is open.
	var beacon := OmniLight3D.new()
	beacon.name = "Beacon%d" % k
	beacon.light_color = Color(0.9, 0.9, 0.85)
	beacon.omni_range = 18.0
	beacon.shadow_enabled = false
	beacon.light_energy = 0.0
	arena_root.add_child(beacon)
	beacon.position = Vector3(0, 3.0, va + 2.0)
	(a["exit_door"] as Node3D).set_meta("beacon", beacon)


func _make_door(v: float, node_name: String, start_open: bool) -> Node3D:
	var door := Node3D.new()
	door.name = node_name
	arena_root.add_child(door)
	door.position = Vector3(0, 0, v)

	var slab := Vector3(DOOR_W + 0.4, DOOR_H, 1.4)
	var body := StaticBody3D.new()
	body.name = "Slab"
	var shape := CollisionShape3D.new()
	shape.name = "Col"
	var box := BoxShape3D.new()
	box.size = slab
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = slab
	mesh.mesh = bm
	mesh.material_override = _m["plate"]
	body.add_child(mesh)
	door.add_child(body)
	body.position = Vector3(0, DOOR_H / 2.0, 0)

	# A glowing lock bar across it: red while shut.
	var strip := StandardMaterial3D.new()
	strip.albedo_color = Color(0.1, 0.0, 0.0)
	strip.emission_enabled = true
	strip.emission = Color(1.0, 0.1, 0.04)
	strip.emission_energy_multiplier = 3.0
	var bar := MeshInstance3D.new()
	var barm := BoxMesh.new()
	barm.size = Vector3(DOOR_W * 0.75, 0.35, slab.z + 0.1)
	bar.mesh = barm
	bar.material_override = strip
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	door.add_child(bar)
	bar.position = Vector3(0, DOOR_H * 0.62, 0)
	door.set_meta("strip", strip)

	if start_open:
		door.position.y = -(DOOR_H + 0.6)
		(shape as CollisionShape3D).disabled = true
		strip.emission_energy_multiplier = 0.0
	return door


func _set_door(door: Node3D, open: bool) -> void:
	if door == null:
		return
	var shape := door.get_node("Slab/Col") as CollisionShape3D
	shape.set_deferred("disabled", open)
	var strip: StandardMaterial3D = door.get_meta("strip")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(door, "position:y", -(DOOR_H + 0.6) if open else 0.0, 2.2 if open else 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT if open else Tween.EASE_IN)
	tw.tween_property(strip, "emission_energy_multiplier", 0.0 if open else 3.0, 0.8)
	var z: float = door.position.z
	if open:
		_dust_burst(Vector3(0, DOOR_H, z), 30, true)
	else:
		get_tree().create_timer(0.55).timeout.connect(_dust_burst.bind(Vector3(0, 0.2, z), 60, false))
	if door.has_meta("beacon"):
		var beacon: OmniLight3D = door.get_meta("beacon")
		beacon.visible = true
		tw.tween_property(beacon, "light_energy", 4.0 if open else 0.0, 1.2)


# ── Particles ────────────────────────────────────────────────────────────────

# A particle emitter that fades in and out, using the shared quad. Added to the Arena at 0,0,0.
func _make_particles(amount: int, life: float, size: float, color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.lifetime_randomness = 0.4
	p.mesh = _shared["mote_mesh"]
	p.color = color
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = g
	arena_root.add_child(p)
	return p


# Dust or ash filling a hall. Only the hall you are in (and the next once its door is open) emits.
func _build_motes(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var m: Dictionary = MOTES[int(c["i"])]
	var h: float = float(st["ceiling"]) if float(st["ceiling"]) > 0.0 else 10.0
	var air := _make_particles(int(m["amount"]), float(m["life"]), float(m["size"]), m["color"])
	air.position = Vector3(0, h / 2.0, (float(c["v0"]) + float(c["v1"])) / 2.0)
	air.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	air.emission_box_extents = Vector3(float(c["w"]) / 2.0 - 1.0, h / 2.0, float(c["l"]) / 2.0 - 1.0)
	air.direction = Vector3.UP
	air.spread = 180.0
	air.initial_velocity_min = 0.0
	air.initial_velocity_max = float(m["speed"])
	air.gravity = m["drift"]
	air.preprocess = float(m["life"]) * 0.9
	air.emitting = false
	_motes.append(air)


# A puff of dust at a door. falling = shaken loose from the lintel, else thrown out along the floor.
func _dust_burst(at: Vector3, amount: int, falling: bool) -> void:
	var p := _make_particles(amount, 2.5, 0.35, Color(0.55, 0.5, 0.45, 0.5))
	p.position = at
	p.one_shot = true
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(DOOR_W / 2.0, 0.1, 0.6)
	if falling:
		p.direction = Vector3.DOWN
		p.spread = 30.0
		p.initial_velocity_min = 0.2
		p.initial_velocity_max = 0.7
		p.gravity = Vector3(0, -0.6, 0)
	else:
		p.direction = Vector3.UP
		p.spread = 85.0
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 3.0
		p.gravity = Vector3(0, -0.3, 0)
		p.damping_min = 1.0
		p.damping_max = 2.0
	p.emitting = true
	get_tree().create_timer(4.0).timeout.connect(p.queue_free)


# ── Lights ───────────────────────────────────────────────────────────────────

func _build_chamber_lights(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var n: int = int(st["lights"])
	var w: float = c["w"]
	var v0: float = c["v0"]
	var l: float = c["l"]
	var kind: String = String(st["fixture"])
	for i in n:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var v: float = v0 + (float(i) + 0.5) / float(n) * l
		var inset: float = 1.0 if (kind == "sconce" or kind == "torch") else 3.0
		var li := OmniLight3D.new()
		li.name = "Ember%d" % i
		li.light_color = st["light"]
		li.omni_range = float(st["light_range"])
		li.omni_attenuation = 1.5
		li.shadow_enabled = false
		arena_root.add_child(li)
		li.position = Vector3(side * (w / 2.0 - inset), float(st["light_y"]), v)
		var base: float = float(st["light_e"]) * _rng.randf_range(0.8, 1.25)
		li.light_energy = base
		li.set_meta("base", base)
		li.set_meta("ph", _rng.randf_range(0.0, TAU))
		var flame: MeshInstance3D = _fixture(kind, side, Vector2(li.position.x, v), w)
		if flame != null:
			li.set_meta("flame", flame)
			var sp: CPUParticles3D = _make_particles(6, 1.6, 0.05, st["light"])
			sp.position = flame.position + Vector3(0, 0.3, 0)
			sp.direction = Vector3.UP
			sp.spread = 25.0
			sp.initial_velocity_min = 0.6
			sp.initial_velocity_max = 1.5
			sp.gravity = Vector3(0, 0.4, 0)
			sp.emitting = false
			li.set_meta("sparks", sp)
		_lights.append(li)
		(c["lights"] as Array).append(li)


# The thing the light comes from, so it is not floating in thin air. Returns the flame mesh,
# which flickers with the light.
func _fixture(kind: String, side: float, pos: Vector2, w: float) -> MeshInstance3D:
	var steel: Material = _shared["steel"]
	match kind:
		"brazier":
			var stem := CylinderMesh.new()
			stem.top_radius = 0.07
			stem.bottom_radius = 0.1
			stem.height = 0.85
			_add_mesh(stem, Vector3(pos.x, 0.42, pos.y), steel, "BrazierStem")
			var base := CylinderMesh.new()
			base.top_radius = 0.36
			base.bottom_radius = 0.4
			base.height = 0.1
			_add_mesh(base, Vector3(pos.x, 0.05, pos.y), steel, "BrazierBase")
			var bowl := CylinderMesh.new()
			bowl.top_radius = 0.5
			bowl.bottom_radius = 0.28
			bowl.height = 0.38
			_add_mesh(bowl, Vector3(pos.x, 1.02, pos.y), steel, "BrazierBowl")
			_add_collider(Vector3(0.8, 1.2, 0.8), Vector3(pos.x, 0.6, pos.y), "BrazierCol")
			var fl := CylinderMesh.new()
			fl.top_radius = 0.0
			fl.bottom_radius = 0.3
			fl.height = 0.75
			fl.radial_segments = 8
			return _add_mesh(fl, Vector3(pos.x, 1.55, pos.y), _shared["flame"], "BrazierFlame")
		"sconce":
			var wall_u: float = side * (w / 2.0)
			var handle := CylinderMesh.new()
			handle.top_radius = 0.045
			handle.bottom_radius = 0.045
			handle.height = 0.7
			var hm := _add_mesh(handle, Vector3(wall_u - side * 0.32, 2.6, pos.y), steel, "SconceTorch")
			hm.rotation.z = side * 0.4
			var cup := CylinderMesh.new()
			cup.top_radius = 0.14
			cup.bottom_radius = 0.07
			cup.height = 0.16
			_add_mesh(cup, Vector3(wall_u - side * 0.5, 2.98, pos.y), steel, "SconceCup")
			_add_visual_box(Vector3(0.2, 0.2, 0.3), Vector3(wall_u - side * 0.1, 2.4, pos.y), steel, "SconceBracket")
			var fl2 := CylinderMesh.new()
			fl2.top_radius = 0.0
			fl2.bottom_radius = 0.17
			fl2.height = 0.45
			fl2.radial_segments = 8
			return _add_mesh(fl2, Vector3(wall_u - side * 0.5, 3.3, pos.y), _shared["flame_red"], "SconceFlame")
		"torch":
			var twall: float = side * (w / 2.0)
			var thandle := CylinderMesh.new()
			thandle.top_radius = 0.045
			thandle.bottom_radius = 0.045
			thandle.height = 0.7
			var thm := _add_mesh(thandle, Vector3(twall - side * 0.32, 2.6, pos.y), _shared["wood"], "TorchStick")
			thm.rotation.z = side * 0.4
			_add_visual_box(Vector3(0.2, 0.2, 0.3), Vector3(twall - side * 0.1, 2.4, pos.y), steel, "TorchBracket")
			var tfl := CylinderMesh.new()
			tfl.top_radius = 0.0
			tfl.bottom_radius = 0.17
			tfl.height = 0.45
			tfl.radial_segments = 8
			var tfm := StandardMaterial3D.new()
			tfm.albedo_color = Color(0.3, 0.12, 0.03)
			tfm.emission_enabled = true
			tfm.emission = Color(1.0, 0.5, 0.15)
			tfm.emission_energy_multiplier = 3.0
			return _add_mesh(tfl, Vector3(twall - side * 0.5, 3.0, pos.y), tfm, "TorchFlame")
		"lamp":
			var chain := CylinderMesh.new()
			chain.top_radius = 0.02
			chain.bottom_radius = 0.02
			chain.height = 2.6
			_add_mesh(chain, Vector3(pos.x, 6.2, pos.y), steel, "LampChain")
			var shade := CylinderMesh.new()
			shade.top_radius = 0.06
			shade.bottom_radius = 0.38
			shade.height = 0.3
			_add_mesh(shade, Vector3(pos.x, 4.95, pos.y), steel, "LampShade")
			var bulb := SphereMesh.new()
			bulb.radius = 0.15
			bulb.height = 0.3
			bulb.radial_segments = 10
			bulb.rings = 5
			return _add_mesh(bulb, Vector3(pos.x, 4.78, pos.y), _shared["bulb"], "LampBulb")
		"vent":
			var rock := CylinderMesh.new()
			rock.top_radius = 0.2
			rock.bottom_radius = 0.85
			rock.height = 1.1
			rock.radial_segments = 7
			_add_mesh(rock, Vector3(pos.x, 0.55, pos.y), _m["hellstone"], "VentRock")
			_add_collider(Vector3(1.3, 1.0, 1.3), Vector3(pos.x, 0.5, pos.y), "VentCol")
			var fl3 := CylinderMesh.new()
			fl3.top_radius = 0.0
			fl3.bottom_radius = 0.45
			fl3.height = 1.4
			fl3.radial_segments = 8
			return _add_mesh(fl3, Vector3(pos.x, 1.7, pos.y), _shared["flame_red"], "VentFlame")
	return null


# Only the hall you are in (and the next one once its door is open) and the corridor out of
# it are lit. Cheaper, and light doesn't bleed through the walls from the other halls.
func _refresh_lights() -> void:
	if _abattoir != null:
		# drawn only while you can see it: from the door opening until you leave for the Breach
		_abattoir.set_active(_stage == 2 or (_gate_open and _stage == 1))
	for c in _chambers:
		var on: bool = int(c["i"]) == _stage or (_gate_open and int(c["i"]) == _stage + 1)
		for l in c["lights"]:
			(l as Light3D).visible = on
			if l.has_meta("sparks"):
				(l.get_meta("sparks") as CPUParticles3D).emitting = on
		var air: CPUParticles3D = _motes[int(c["i"])]
		if air.emitting != on:
			air.emitting = on
	for k in _corridors.size():
		for l in _corridors[k]["lights"]:
			(l as Light3D).visible = (k == _stage)


# ── Gore props ───────────────────────────────────────────────────────────────

func _build_rails(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var w: float = c["w"]
	var v0: float = c["v0"]
	var v1: float = c["v1"]
	var ch: float = float(st["ceiling"])
	# The carcasses must hang clear above your head (you are 1.8m): rail high, chain short.
	var rail_y: float = (ch - 1.4) if ch > 0.0 else 7.5

	var link_mesh := TorusMesh.new()
	link_mesh.inner_radius = 0.03
	link_mesh.outer_radius = 0.065
	link_mesh.rings = 8
	link_mesh.ring_segments = 6
	var carcass_mesh := CapsuleMesh.new()
	carcass_mesh.radius = 0.36
	carcass_mesh.height = 2.0
	carcass_mesh.radial_segments = 8
	carcass_mesh.rings = 3

	var lines: Array = []
	for side in [-1.0, 1.0]:
		lines.append([Vector2(side * (w / 2.0 - 1.6), v0 + 2.0), Vector2(side * (w / 2.0 - 1.6), v1 - 2.0)])
	if ch > 0.0:
		var ru: float = float(c.get("row_u", 8.0))
		for side in [-1.0, 1.0]:
			lines.append([Vector2(side * ru, v0 + 2.0), Vector2(side * ru, v1 - 2.0)])
	else:
		lines.append([Vector2(-(w / 2.0 - 8.0), v0 + 1.8), Vector2(-(DOOR_W / 2.0 + 3.0), v0 + 1.8)])
		lines.append([Vector2(w / 2.0 - 8.0, v0 + 1.8), Vector2(DOOR_W / 2.0 + 3.0, v0 + 1.8)])

	var idx: int = 0
	for line in lines:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var span: float = a.distance_to(b)
		if span < 4.0:
			continue
		var along: Vector2 = (b - a).normalized()
		var rail := BoxMesh.new()
		rail.size = Vector3(span, 0.16, 0.16) if absf(along.x) > 0.5 else Vector3(0.16, 0.16, span)
		var mid: Vector2 = (a + b) / 2.0
		_add_mesh(rail, Vector3(mid.x, rail_y, mid.y), _m["rail"], "MeatRail%d" % idx)
		var hangs: int = clampi(int(span / 9.0) + 2, 2, 10)
		for i in hangs:
			var p: Vector2 = a + along * _rng.randf_range(2.0, span - 2.0)
			var chain_len: float = _rng.randf_range(1.0, 2.0) if ch > 0.0 else _rng.randf_range(1.2, 2.4)
			var anchor := Vector3(p.x, rail_y, p.y)
			var use_hooks: bool = _hooks != null and String(st["kind"]) == "hall"
			var links: int = 0 if use_hooks else int(chain_len / 0.1)
			for j in links:
				var pos := anchor - Vector3(0, 0.1 + j * 0.1, 0)
				var bs := Basis(Vector3.UP, (j % 2) * PI / 2.0) * Basis(Vector3.RIGHT, PI / 2.0)
				_chain_xf.append(Transform3D(bs, pos))
			var ph: float = _rng.randf_range(0.0, TAU)
			if use_hooks:
				_hooks.add_hanger(anchor, chain_len, _flesh_mat(0.3, ph))
				_rng.randf_range(0.9, 1.15)        # keep the random sequence the same as without the upgrade
			else:
				var carcass := _add_mesh(carcass_mesh, anchor - Vector3(0, chain_len + 1.0, 0), _flesh_mat(0.3, ph), "Carcass%d_%d" % [idx, i])
				if _abattoir != null and String(st["kind"]) == "abattoir":
					carcass.mesh = _abattoir.body_mesh(idx + i)
					carcass.position = anchor - Vector3(0, chain_len, 0)     # these hang from their origin
				carcass.scale = Vector3(1.0, _rng.randf_range(0.9, 1.15), 0.8)
				carcass.set_meta("ph", ph)
				_carcasses.append(carcass)
			_add_blood_pool(Vector3(p.x, 0.07, p.y), _drng.randf_range(0.6, 1.2))
		idx += 1
	_add_multimesh(link_mesh, _chain_xf, _shared["steel"], "Chains%d" % int(c["i"]))


# Pulsing flesh tumours growing out of the base of the walls and a few in the open.
func _build_growths(c: Dictionary, count: int) -> void:
	if count <= 0:
		return
	var w: float = c["w"]
	var v0: float = c["v0"]
	var v1: float = c["v1"]
	var blob := SphereMesh.new()
	blob.radius = 1.0
	blob.height = 2.0
	blob.radial_segments = 12
	blob.rings = 8
	var wall_count: int = int(count * 0.7)
	for g in count:
		var pos2: Vector2
		if g < wall_count:
			var inset: float = _rng.randf_range(1.0, 2.5)
			match g % 4:
				0:
					pos2 = Vector2(-w / 2.0 + inset, _rng.randf_range(v0 + 4.0, v1 - 4.0))
				1:
					pos2 = Vector2(w / 2.0 - inset, _rng.randf_range(v0 + 4.0, v1 - 4.0))
				2:
					pos2 = Vector2(_rng.randf_range(DOOR_W / 2.0 + 3.0, w / 2.0 - 3.0) * (1.0 if _rng.randf() < 0.5 else -1.0), v0 + inset)
				_:
					pos2 = Vector2(_rng.randf_range(DOOR_W / 2.0 + 3.0, w / 2.0 - 3.0) * (1.0 if _rng.randf() < 0.5 else -1.0), v1 - inset)
		else:
			pos2 = _rand_in(c, 10.0)
			if int(c["i"]) == 0 and pos2.length() < 15.0:
				continue
		var ph: float = _rng.randf_range(0.0, TAU)
		var mat := _flesh_mat(1.0, ph)
		for k in _rng.randi_range(3, 5):
			var r: float = _rng.randf_range(0.4, 1.1)
			var off := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
			var mi := _add_mesh(blob, Vector3(pos2.x, r * 0.5, pos2.y) + off, mat, "Growth%d_%d" % [g, k])
			mi.scale = Vector3(r, r * _rng.randf_range(0.7, 1.2), r)


# Chunks of meat and bone scattered in clusters around the floor.
func _build_gibs(c: Dictionary, clusters: int) -> void:
	if clusters <= 0:
		return
	var meat_mesh := SphereMesh.new()
	meat_mesh.radius = 0.25
	meat_mesh.height = 0.35
	meat_mesh.radial_segments = 6
	meat_mesh.rings = 3
	var bone_mesh := CylinderMesh.new()
	bone_mesh.top_radius = 0.035
	bone_mesh.bottom_radius = 0.05
	bone_mesh.height = 0.9
	bone_mesh.radial_segments = 5
	var meat_xf: Array = []
	var bone_xf: Array = []
	for n in clusters:
		var cp: Vector2 = _rand_in(c, 6.0)
		if int(c["i"]) == 0 and cp.length() < 6.0:
			continue
		for i in _rng.randi_range(6, 12):
			var p := cp + Vector2(_rng.randf_range(-2.5, 2.5), _rng.randf_range(-2.5, 2.5))
			var b := Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU))
			b = b.scaled(Vector3(_rng.randf_range(0.4, 1.6), _rng.randf_range(0.4, 1.2), _rng.randf_range(0.4, 1.6)))
			meat_xf.append(Transform3D(b, Vector3(p.x, 0.12, p.y)))
		for i in _rng.randi_range(2, 4):
			var p := cp + Vector2(_rng.randf_range(-2.5, 2.5), _rng.randf_range(-2.5, 2.5))
			var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2.0)
			bone_xf.append(Transform3D(b, Vector3(p.x, 0.1, p.y)))
	_add_multimesh(meat_mesh, meat_xf, _shared["gib_meat"], "GibsMeat%d" % int(c["i"]))
	_add_multimesh(bone_mesh, bone_xf, _shared["gib_bone"], "GibsBone%d" % int(c["i"]))


# ── Dressing: industrial fittings and gore ──────────────────────────────────

# Random floor spot for dressing. Same door keep-out as _rand_in, but with its own dice.
func _drand(c: Dictionary, margin: float) -> Vector2:
	var w: float = c["w"]
	var v0: float = c["v0"]
	var v1: float = c.get("vp", c["v1"])
	for attempt in 30:
		var p := Vector2(_drng.randf_range(-w / 2.0 + margin, w / 2.0 - margin), _drng.randf_range(v0 + margin, v1 - margin))
		if absf(p.x) < DOOR_W / 2.0 + 3.0 and (p.y < v0 + 14.0 or p.y > v1 - 14.0):
			continue
		if int(c["i"]) == 0 and p.length() < 9.0:
			continue         # keep the spot you start on clear
		return p
	return Vector2(w / 2.0 - margin, (v0 + v1) / 2.0)


# A pool of blood on the floor: two overlapping sheets, the shader gives them a ragged edge.
func _add_blood_pool(pos: Vector3, r: float) -> void:
	for k in 2:
		var mi := _add_mesh(_shared["pool_mesh"], pos + Vector3(_drng.randf_range(-0.4, 0.4) * r * float(k), 0.004 * float(k), _drng.randf_range(-0.4, 0.4) * r * float(k)), _shared["blood_pool"], "BloodPool")
		var rr: float = r * (1.0 if k == 0 else 0.65)
		mi.scale = Vector3(rr * _drng.randf_range(0.8, 1.3), 1.0, rr * _drng.randf_range(0.8, 1.3))
		mi.rotation.y = _drng.randf() * TAU


func _build_dressing(c: Dictionary) -> void:
	var st: Dictionary = c["st"]
	var d: Dictionary = DRESS[int(c["i"])]
	if _cathedral != null and String(st["kind"]) == "breach":
		d = d.duplicate()
		d["drums"] = 0
		d["pipes"] = false
		d["beams"] = false
	var w: float = c["w"]
	var v0: float = c["v0"]
	var v1: float = c["v1"]
	var vm: float = (v0 + v1) / 2.0
	var ch: float = float(st["ceiling"])
	var top: float = ch if ch > 0.0 else 10.5
	var steel: Material = _shared["steel"]

	# ─ Industrial ─
	# Two pipes along each wall, in front of the pilasters, with a collar every few metres.
	if bool(d["pipes"]):
		for side in [-1.0, 1.0]:
			for py in [3.3, 3.85]:
				var pipe := CylinderMesh.new()
				pipe.top_radius = 0.12
				pipe.bottom_radius = 0.12
				pipe.height = (v1 - v0) - 6.0
				pipe.radial_segments = 8
				var pm := _add_mesh(pipe, Vector3(side * (w / 2.0 - 0.9), py, vm), _m["rail"], "WallPipe")
				pm.rotation.x = PI / 2.0
			var cv: float = v0 + 5.0
			while cv < v1 - 4.0:
				_add_visual_box(Vector3(0.34, 0.9, 0.34), Vector3(side * (w / 2.0 - 0.9), 3.58, cv), steel, "PipeCollar")
				cv += 6.0
	# Roofed halls: I-beams across the ceiling. Open halls: snapped girders sticking out of the walls.
	if bool(d["beams"]):
		if ch > 0.0:
			var bv: float = v0 + 4.0
			while bv < v1 - 3.0:
				_add_visual_box(Vector3(w - 0.6, 0.5, 0.15), Vector3(0, ch - 0.55, bv), _m["rail"], "BeamWeb")
				_add_visual_box(Vector3(w - 0.6, 0.08, 0.6), Vector3(0, ch - 0.3, bv), _m["rail"], "BeamFlange")
				_add_visual_box(Vector3(w - 0.6, 0.08, 0.6), Vector3(0, ch - 0.8, bv), _m["rail"], "BeamFlange")
				bv += 8.0
		else:
			for g in 7:
				var gs: float = 1.0 if _drng.randf() < 0.5 else -1.0
				var glen: float = _drng.randf_range(3.0, 7.0)
				var girder := _add_visual_box(Vector3(glen, 0.45, 0.45), Vector3(gs * (w / 2.0 - glen / 2.0 - 0.1), _drng.randf_range(8.5, 11.0), _drng.randf_range(v0 + 6.0, v1 - 6.0)), _m["rust"], "Girder")
				girder.rotation.z = -gs * _drng.randf_range(0.0, 0.35)
	# Oil drums in clusters along the walls, some knocked over.
	for i in int(d["drums"]):
		var side2: float = 1.0 if _drng.randf() < 0.5 else -1.0
		var base := Vector2(side2 * (w / 2.0 - _drng.randf_range(1.3, 2.8)), _drng.randf_range(v0 + 6.0, v1 - 6.0))
		if int(c["i"]) == 0 and base.length() < 9.0:
			continue
		for k in _drng.randi_range(1, 3):
			var dp := base + Vector2(_drng.randf_range(-0.8, 0.8), _drng.randf_range(-0.8, 0.8))
			var drum := CylinderMesh.new()
			drum.top_radius = 0.3
			drum.bottom_radius = 0.3
			drum.height = 0.9
			drum.radial_segments = 10
			if _drng.randf() < 0.3:
				var dm := _add_mesh(drum, Vector3(dp.x, 0.3, dp.y), _m["rust"], "DrumTipped")
				dm.rotation = Vector3(0.0, _drng.randf() * TAU, PI / 2.0)
				_add_blood_pool(Vector3(dp.x, 0.07, dp.y), 0.7)
			else:
				_add_mesh(drum, Vector3(dp.x, 0.45, dp.y), _m["rust"], "Drum")
				_add_collider(Vector3(0.65, 0.9, 0.65), Vector3(dp.x, 0.45, dp.y), "DrumCol")
	# Floor drains with blood backed up around them.
	for i in int(d["grates"]):
		var gp: Vector2 = _drand(c, 5.0)
		_add_blood_pool(Vector3(gp.x, 0.07, gp.y), 1.5)
		_add_visual_box(Vector3(1.2, 0.04, 1.2), Vector3(gp.x, 0.09, gp.y), _shared["drain"], "DrainBase")
		for k in 5:
			_add_visual_box(Vector3(0.06, 0.07, 1.2), Vector3(gp.x - 0.5 + 0.25 * float(k), 0.12, gp.y), steel, "DrainBar")

	if not gore_props:
		return

	# ─ Gore ─
	# Blood running down the walls, with a pool where it lands. Half of them get a splash too.
	for i in int(d["streaks"]):
		var ws: float = 1.0 if _drng.randf() < 0.5 else -1.0
		var wz: float = _drng.randf_range(v0 + 3.0, v1 - 3.0)
		var topy: float = _drng.randf_range(4.0, maxf(top - 0.4, 4.5))
		var h: float = minf(_drng.randf_range(1.2, 4.5), topy - 0.1)
		_add_visual_box(Vector3(0.02, h, _drng.randf_range(0.1, 0.45)), Vector3(ws * (w / 2.0 - 0.015), topy - h / 2.0, wz), _shared["blood_wall"], "WallStreak")
		if _drng.randf() < 0.5:
			var sh: float = _drng.randf_range(0.6, 1.4)
			_add_visual_box(Vector3(0.02, sh, _drng.randf_range(1.2, 2.6)), Vector3(ws * (w / 2.0 - 0.015), _drng.randf_range(1.0, 3.5), wz + _drng.randf_range(-1.0, 1.0)), _shared["blood_wall"], "WallSplash")
		_add_blood_pool(Vector3(ws * (w / 2.0 - 0.7), 0.07, wz), _drng.randf_range(0.5, 1.1))
	# Loose pools in the open.
	for i in int(d["pools"]):
		var pp: Vector2 = _drand(c, 4.0)
		_add_blood_pool(Vector3(pp.x, 0.07, pp.y), _drng.randf_range(0.9, 2.6))
	# Bodies dumped in heaps: two or three lying capsules, a pool, a few loose chunks.
	for i in int(d["bodies"]):
		var bp: Vector2 = _drand(c, 4.0)
		if int(c["i"]) == 0 and i < 4:
			# the first four heaps ring the spawn, so the first thing you see is a massacre
			var ang: float = float(i) * TAU / 4.0 + _drng.randf_range(-0.4, 0.4)
			var rad: float = _drng.randf_range(11.0, 15.0)
			bp = Vector2(clampf(cos(ang) * rad, -w / 2.0 + 3.0, w / 2.0 - 3.0), clampf(sin(ang) * rad, v0 + 3.0, v1 - 3.0))
		_add_blood_pool(Vector3(bp.x, 0.07, bp.y), _drng.randf_range(1.4, 2.2))
		for k in _drng.randi_range(2, 3):
			var body := CapsuleMesh.new()
			body.radius = 0.28
			body.height = 1.7
			body.radial_segments = 8
			body.rings = 3
			var bm := _add_mesh(body, Vector3(bp.x + _drng.randf_range(-0.6, 0.6), 0.28 + 0.3 * float(k - 1), bp.y + _drng.randf_range(-0.6, 0.6)), _flesh_mat(0.15, _drng.randf() * TAU), "Body")
			bm.rotation = Vector3(_drng.randf_range(-0.2, 0.2), _drng.randf() * TAU, PI / 2.0 + _drng.randf_range(-0.25, 0.25))
	# Skull heaps.
	var skull := SphereMesh.new()
	skull.radius = 0.12
	skull.height = 0.22
	skull.radial_segments = 8
	skull.rings = 4
	var skull_xf: Array = []
	for i in int(d["skulls"]):
		var sp: Vector2 = _drand(c, 3.0)
		for j in 14:
			var off := Vector2(_drng.randf_range(-0.5, 0.5), _drng.randf_range(-0.5, 0.5))
			var hy: float = 0.1 + (1.0 - minf(off.length() / 0.5, 1.0)) * 0.35 + _drng.randf_range(0.0, 0.08)
			var sb := Basis.from_euler(Vector3(_drng.randf() * TAU, _drng.randf() * TAU, _drng.randf() * TAU)).scaled(Vector3.ONE * _drng.randf_range(0.9, 1.2))
			skull_xf.append(Transform3D(sb, Vector3(sp.x + off.x, hy, sp.y + off.y)))
	_add_multimesh(skull, skull_xf, _shared["gib_bone"], "Skulls%d" % int(c["i"]))
	# Impaled bodies on spikes.
	for i in int(d["spikes"]):
		var kp: Vector2 = _drand(c, 4.0)
		var tilt: float = _drng.randf_range(-0.12, 0.12)
		var pole := CylinderMesh.new()
		pole.top_radius = 0.04
		pole.bottom_radius = 0.07
		pole.height = 3.4
		pole.radial_segments = 6
		var pm2 := _add_mesh(pole, Vector3(kp.x, 1.7, kp.y), steel, "Spike")
		pm2.rotation.z = tilt
		var impaled := CapsuleMesh.new()
		impaled.radius = 0.28
		impaled.height = 1.6
		impaled.radial_segments = 8
		impaled.rings = 3
		var im := _add_mesh(impaled, Vector3(kp.x - tilt * 0.8, 2.2, kp.y), _flesh_mat(0.2, _drng.randf() * TAU), "Impaled")
		im.rotation = Vector3(_drng.randf_range(-0.15, 0.15), _drng.randf() * TAU, _drng.randf_range(-0.3, 0.3))
		_add_collider(Vector3(0.5, 3.4, 0.5), Vector3(kp.x, 1.7, kp.y), "SpikeCol")
		_add_blood_pool(Vector3(kp.x, 0.07, kp.y), _drng.randf_range(0.9, 1.5))


# ── Atmosphere ───────────────────────────────────────────────────────────────

func _apply_atmosphere() -> void:
	var level: Node = arena_root.get_parent()

	# The old orange sun becomes a dim dead one. The sky draws a black eclipse in its direction.
	var sun_dir := Vector3(0.4, 0.47, 0.78).normalized()
	_sun = level.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if _sun != null:
		_sun.light_color = Color(0.75, 0.8, 0.95)
		_sun.light_energy = 1.0
		_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		_sun.rotation_degrees = Vector3(-28.0, 35.0, 0.0)
		sun_dir = _sun.global_transform.basis.z

	var we := level.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		_env = we.environment

		# Sky: custom hell sky (see SKY_SHADER). Cheap radiance settings, it animates.
		var sky_shader := ArenaNoise.make_shader(SKY_SHADER)
		_sky_mat = ShaderMaterial.new()
		_sky_mat.shader = sky_shader
		_sky_mat.set_shader_parameter("sun_dir", sun_dir)
		var sky := Sky.new()
		sky.sky_material = _sky_mat
		sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		_env.background_mode = Environment.BG_SKY
		_env.sky = sky

		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.fog_enabled = true
		_env.fog_sky_affect = 0.4         # keep the sky dramatic, fog mostly stays in the halls
		_env.fog_height = ground_y + ground_fog_height
		_env.fog_height_density = ground_fog_density

		# Reflections cost a lot on integrated GPUs and only show on the Breach's polished
		# floor, so they are off in the halls (see _apply_look).
		_env.ssr_enabled = false
		_env.ssr_max_steps = 48
		_env.glow_enabled = false      # off in the halls: it made every lit surface glow. The Breach turns it on (see _apply_look)
		_env.glow_hdr_threshold = 1.25   # only things brighter than white bloom: the halo, the portal, the veins
		_env.glow_intensity = 0.7
		_env.glow_strength = 1.0
		_env.glow_bloom = 0.0
		_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	var crt := level.get_node_or_null("CanvasLayer/ColorRect2") as ColorRect
	if crt != null:
		_grade_mat = crt.material as ShaderMaterial
		if _grade_mat != null:
			_grade_mat.set_shader_parameter("exposure", 1.2)
			_grade_mat.set_shader_parameter("gamma", 1.2)
			_grade_mat.set_shader_parameter("red_keep", 1.0)
			_grade_mat.set_shader_parameter("black_crush", 0.02)
			_grade_mat.set_shader_parameter("vignette_strength", 0.8)

	_apply_look(0, true)


# Ambient, fog, sky and sun for a hall. Fades over a few seconds when you arrive.
func _apply_look(k: int, instant: bool) -> void:
	var st: Dictionary = STAGES[k]
	_sun_base = float(st["sun_e"])
	var amb: Color = st["ambient"]
	var amb_e: float = float(st["ambient_e"]) * ambient_energy / 0.8
	var fog: Color = st["fog"]
	var fog_d: float = float(st["fog_d"]) * 1.6      # haze
	var hell: float = float(st["hell"])
	var sun_col: Color = st.get("sun_color", Color(0.75, 0.8, 0.95))
	if _look_tween != null:
		_look_tween.kill()
	if _env != null:
		_env.glow_enabled = hell_glow and _cathedral != null and hell >= 0.99
		_env.ssr_enabled = hell >= 0.99
	if instant or _env == null:
		if _sun != null:
			_sun.light_color = sun_col
		if _env != null:
			_env.ambient_light_color = amb
			_env.ambient_light_energy = amb_e
			_env.fog_light_color = fog
			_env.fog_density = fog_d
		_set_hell(hell)
		return
	_look_tween = create_tween().set_parallel(true)
	_look_tween.tween_property(_env, "ambient_light_color", amb, 3.0)
	_look_tween.tween_property(_env, "ambient_light_energy", amb_e, 3.0)
	_look_tween.tween_property(_env, "fog_light_color", fog, 3.0)
	_look_tween.tween_property(_env, "fog_density", fog_d, 3.0)
	if _sun != null:
		_look_tween.tween_property(_sun, "light_color", sun_col, 3.0)
	_look_tween.tween_method(_set_hell, _hell, hell, 4.0)


func _set_hell(x: float) -> void:
	_hell = x
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("hell", x)
	for m in _backdrop_mats:
		(m as ShaderMaterial).set_shader_parameter("hell", x)
	if _grade_mat != null:
		_grade_mat.set_shader_parameter("hell", x)


# ── Backdrop ─────────────────────────────────────────────────────────────────
# Skyline outside the halls, in the Arena's local space, along the whole chain. Burnt towers
# near the start, lava-veined spires further off that get taller toward the end, and a wall
# of them beyond the last hall, so the way forward always looks worse.

func _build_backdrop() -> void:
	var shader := ArenaNoise.make_shader(BACKDROP_SHADER)
	var ruin_mat := ShaderMaterial.new()
	ruin_mat.shader = shader
	var spire_mat := ShaderMaterial.new()
	spire_mat.shader = shader
	spire_mat.set_shader_parameter("lava", 1.0)
	_backdrop_mats = [ruin_mat, spire_mat]

	var box := BoxMesh.new()
	var spire := CylinderMesh.new()
	spire.top_radius = 0.0
	spire.bottom_radius = 1.0
	spire.height = 1.0
	spire.radial_segments = 5

	var rng := RandomNumberGenerator.new()    # own seed so the skyline never shifts the layout
	rng.seed = seed_value + 99
	var ruin_xf: Array = []
	var spire_xf: Array = []

	var v_start: float = float(_chambers[0]["v0"])
	var v_end: float = float(_chambers[_chambers.size() - 1]["v1"])
	var max_half: float = 0.0
	for c in _chambers:
		max_half = maxf(max_half, float(c["w"]) / 2.0 + wall_thickness)
	var near_u: float = max_half + 70.0

	# Burnt-out towers on both sides, each with a broken, leaning top. A few behind the start,
	# and a cluster beyond the last hall.
	for i in 66:
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var u: float = side * rng.randf_range(near_u, near_u + 110.0)
		var v: float = rng.randf_range(v_start - 130.0, v_end + 130.0)
		if i >= 54:
			u = rng.randf_range(-150.0, 150.0)
			v = (v_end + rng.randf_range(80.0, 190.0)) if i < 60 else (v_start - rng.randf_range(80.0, 190.0))
		var w: float = rng.randf_range(10.0, 26.0)
		var d: float = rng.randf_range(10.0, 24.0)
		var h: float = rng.randf_range(60.0, 140.0)    # tall enough to clear the walls
		var base := Vector3(u, -25.0, v)
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), rng.randf() * TAU, rng.randf_range(-0.08, 0.08)))
		ruin_xf.append(Transform3D(tilt * Basis.from_scale(Vector3(w, h, d)), base + Vector3(0, h / 2.0, 0)))
		var chunk_h: float = h * rng.randf_range(0.15, 0.3)
		var chunk := Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35)))
		ruin_xf.append(Transform3D(chunk * Basis.from_scale(Vector3(w * 0.55, chunk_h, d * 0.55)), base + Vector3(rng.randf_range(-3.0, 3.0), h + chunk_h * 0.3, rng.randf_range(-3.0, 3.0))))

	# Far spires: more and taller the further along you are.
	for i in 30:
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var u: float = side * rng.randf_range(max_half + 190.0, max_half + 300.0)
		var v: float = rng.randf_range(v_start - 200.0, v_end + 250.0)
		if i >= 22:
			u = rng.randf_range(-170.0, 170.0)
			v = v_end + rng.randf_range(170.0, 330.0)
		var prog: float = clampf((v - v_start) / maxf(v_end - v_start, 1.0), 0.0, 1.0)
		var rad: float = rng.randf_range(30.0, 55.0)
		var hgt: float = rng.randf_range(100.0, 200.0) * (0.6 + 0.8 * prog)
		var base := Vector3(u, -30.0, v)
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12)))
		spire_xf.append(Transform3D(tilt * Basis.from_scale(Vector3(rad, hgt, rad)), base + Vector3(0, hgt / 2.0, 0)))

	_add_multimesh(box, ruin_xf, ruin_mat, "BackdropRuins")
	_add_multimesh(spire, spire_xf, spire_mat, "BackdropSpires")
	_set_hell(_hell)


# ── Progression ──────────────────────────────────────────────────────────────

func _start_progression() -> void:
	if _spawner.has_signal("wave_cleared"):
		_spawner.wave_cleared.connect(_on_wave_cleared)
	var c: Dictionary = _chambers[0]
	_spawner.set("arena_rect", c["rect"])
	_spawner.set("full_clear_wave", int(c["st"]["last_wave"]))
	if sound:
		_audio = preload("res://scripts/arena_audio.gd").new()
		_audio.name = "ArenaAudio"
		add_child(_audio)
		_audio.setup(arena_root)
		_audio.set_state(0)
	_refresh_lights()
	_announce(String(c["st"]["name"]), String(c["st"].get("sub", "")))


# The last wave of a hall was cleared: open the way on and hold the next wave until you get there.
func _on_wave_cleared(wave: int) -> void:
	if _stage >= _chambers.size() - 1 or _gate_open:
		return
	if wave < int(_chambers[_stage]["st"]["last_wave"]):
		return
	_gate_open = true
	if _cathedral != null and _stage + 1 == _chambers.size() - 1:
		_cathedral.set_active(true)      # the Breach shows up through the open door
	_spawner.set("hold_waves", true)
	_spawner.set("hold_message", "THE WAY FORWARD IS OPEN")
	_set_door(_chambers[_stage]["exit_door"], true)
	if _audio != null:
		_audio.door_open(_chambers[_stage]["exit_door"])
	_refresh_lights()
	_announce("THE DOOR OPENS")


# You walked into the next hall: seal the way back, start its waves.
func _enter_stage(k: int) -> void:
	_stage = k
	_gate_open = false
	if _cathedral != null:
		_cathedral.set_active(k >= _chambers.size() - 1)
	if _hooks != null and k >= 2:
		_hooks.visible = false          # left behind: stop drawing it
		_hooks.set_process(false)
	if _cellar != null and k >= 1:
		_cellar.visible = false         # the way back is sealed: stop drawing the cellar
		_cellar.set_process(false)
	var c: Dictionary = _chambers[k]
	_set_door(c["entry_door"], false)
	if _audio != null:
		_audio.door_seal(c["entry_door"])
	_spawner.set("arena_rect", c["rect"])
	_spawner.set("hold_waves", false)
	_spawner.set("hold_message", "")
	_spawner.set("time_left", 3.5)
	_spawner.set("full_clear_wave", int(c["st"]["last_wave"]))
	_apply_look(k, false)
	_refresh_lights()
	_announce(String(c["st"]["name"]), String(c["st"].get("sub", "")))


func _track_player(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var lp: Vector3 = arena_root.to_local(_player.global_position)

	# Haze on the skyline is measured from the player.
	var ctr := Vector3(_player.global_position.x, ground_y, _player.global_position.z)
	for m in _backdrop_mats:
		(m as ShaderMaterial).set_shader_parameter("arena_center", ctr)

	if _gate_open and _stage + 1 < _chambers.size():
		var nxt: Dictionary = _chambers[_stage + 1]
		if lp.z > float(nxt["v0"]) + 3.0 and absf(lp.x) < float(nxt["w"]) / 2.0:
			_enter_stage(_stage + 1)

	if _audio != null:
		_audio.set_state(_hall_at(lp.z))

	# The sun has no shadows, so it would shine straight through roofs: fade it out indoors.
	if _sun != null:
		var target: float = 0.0 if _is_enclosed(lp.z) else _sun_base
		_sun.light_energy = move_toward(_sun.light_energy, target, delta * 1.5)


# Index of the hall at this distance along the chain, or -1 (the audio's CORRIDOR) between halls.
func _hall_at(v: float) -> int:
	for c in _chambers:
		if v >= float(c["v0"]) and v <= float(c["v1"]):
			return int(c["i"])
	return -1


func _is_enclosed(v: float) -> bool:
	for c in _chambers:
		if v >= float(c["v0"]) and v <= float(c["v1"]):
			return float(c["st"]["ceiling"]) > 0.0
	return true     # in a corridor (or a doorway)


func _announce(text: String, sub: String = "") -> void:
	var hud: Node = _spawner.get_node_or_null("WaveHUD")
	if hud != null and hud.has_method("announce"):
		hud.announce(text, sub)
