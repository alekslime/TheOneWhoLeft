@tool
extends RefCounted
# The shaders of the Hell halls, as source text. arena_builder.gd compiles them
# (some through ArenaNoise.make_shader, which adds the noise functions).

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
