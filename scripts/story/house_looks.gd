extends RefCounted
# The materials of the House. Nothing here uses the engine's lights: every room gets a short list
# of lamps and windows and works the light out per pixel, which is cheap and needs no baking.

const ArenaNoise := preload("res://scripts/arena_noise.gd")

const SUN := Vector3(-0.863, 0.389, 0.324)          # towards the evening sun

const ROOM := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform vec3 lo = vec3(-100.0);
uniform vec3 hi = vec3(100.0);
uniform vec3 ambient = vec3(0.03);
uniform vec4 lamps[5];             // position, reach
uniform vec3 lamp_colors[5];
uniform vec4 panes[4];             // windows the sun shines through: from, to, bottom, top
uniform vec2 pane_walls[4];        // x: 0 = stands on x, 1 = stands on z. y: where
uniform vec3 sun;
uniform vec3 sun_color;
//NOISE//
varying vec3 wp;
varying vec3 wn;
varying flat float kind;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	kind = UV.x;
}
vec3 paint(vec3 base, vec3 n, inout float gloss) {
	vec3 a = abs(n);
	vec2 p = a.y > 0.6 ? wp.xz : (a.x > a.z ? wp.zy : wp.xy);
	float cloud = fbm(p * 1.3);
	if (kind < 0.5) return base * (0.85 + 0.3 * cloud);
	if (kind < 1.5) {                                  // floorboards, running along z
		float board = floor(p.x / 0.17);
		float off = hash21(vec2(board, 3.0)) * 2.0;
		float piece = floor((p.y + off) / 2.1);
		float tint = hash21(vec2(board, piece));
		float grain = vnoise(vec2(p.x * 60.0, p.y * 2.2 + tint * 40.0)) * 0.6 + vnoise(vec2(p.x * 22.0, p.y * 0.9 + tint * 17.0)) * 0.4;
		float seam = smoothstep(0.5, 0.455, abs(fract(p.x / 0.17) - 0.5));
		seam *= smoothstep(0.5, 0.497, abs(fract((p.y + off) / 2.1) - 0.5));
		gloss = 0.35 * grain;
		return base * (0.6 + 0.35 * tint + 0.35 * grain) * mix(0.25, 1.0, seam) * (0.8 + 0.35 * cloud);
	}
	if (kind < 2.5) {                                  // wallpaper over a panelled base
		if (wp.y < 0.95) {
			float panel = abs(fract(p.x / 0.62) - 0.5);
			float frame = smoothstep(0.40, 0.41, panel) + smoothstep(0.12, 0.11, wp.y) + smoothstep(0.82, 0.83, wp.y);
			float edge = smoothstep(0.03, 0.0, abs(panel - 0.40)) * step(0.12, wp.y) * step(wp.y, 0.82);
			float rail = smoothstep(0.9, 0.905, wp.y);
			float grain = vnoise(vec2(p.x * 45.0, p.y * 3.0));
			return vec3(0.30, 0.20, 0.13) * (0.7 + 0.25 * grain + 0.14 * min(frame, 1.0) + 0.25 * rail) * (1.0 - edge * 0.55);
		}
		float stripe = smoothstep(0.42, 0.44, abs(fract(p.x / 0.28) - 0.5));
		vec2 q = vec2(fract(p.x / 0.28) - 0.5, fract(p.y / 0.34 + 0.5 * mod(floor(p.x / 0.28), 2.0)) - 0.5);
		float petal = length(q) * (1.5 + 0.5 * sin(atan(q.y, q.x) * 5.0));
		float flower = smoothstep(0.17, 0.14, petal) * (1.0 - smoothstep(0.05, 0.03, length(q)));
		float damp = smoothstep(0.5, 0.8, fbm(p * 0.55 + 7.0)) * 0.35;
		float run = smoothstep(0.6, 0.95, vnoise(vec2(p.x * 3.0, p.y * 0.3))) * 0.2;
		return base * (1.0 - stripe * 0.13) * mix(1.0, 0.72, flower) * (0.85 + 0.22 * cloud) * (1.0 - damp - run);
	}
	if (kind < 3.5) {                                  // furniture
		vec2 q = a.y > 0.6 ? p.yx : p;
		float grain = vnoise(vec2(q.x * 9.0, q.y * 55.0)) * 0.5 + vnoise(vec2(q.x * 3.0, q.y * 18.0)) * 0.5;
		gloss = 0.5 * grain;
		return base * (0.62 + 0.6 * grain) * (0.85 + 0.25 * cloud);
	}
	if (kind < 4.5) {
		float weave = 0.5 + 0.5 * sin(p.x * 420.0) * sin(p.y * 420.0);
		weave = mix(weave, 0.5, smoothstep(0.2, 1.0, fwidth(p.x * 420.0)));
		return base * (0.86 + 0.1 * weave + 0.14 * cloud);
	}
	vec2 q = p / vec2(0.42, 0.21);                      // stone
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 c = abs(fract(q) - 0.5);
	float joint = smoothstep(0.5, 0.44, c.x) * smoothstep(0.5, 0.40, c.y);
	return base * mix(0.45, 0.75 + 0.4 * hash21(floor(q)), joint) * (0.7 + 0.5 * fbm(p * 6.0));
}
void fragment() {
	vec3 n = normalize(wn);
	if (!FRONT_FACING) n = -n;
	float gloss = 0.0;
	vec3 col = paint(COLOR.rgb, n, gloss);
	vec3 view = normalize(CAMERA_POSITION_WORLD - wp);

	// Corners are darker. The surface's own wall does not count.
	vec3 near = min(wp - lo, hi - wp) + abs(n) * 9.0;
	vec3 shade = mix(vec3(0.52), vec3(1.0), smoothstep(vec3(0.0), vec3(0.75), near));
	float corner = shade.x * shade.y * shade.z;

	vec3 light = ambient * (0.8 + 0.35 * n.y);
	for (int i = 0; i < 5; i++) {
		vec3 to = lamps[i].xyz - wp;
		float d = length(to);
		float fall = max(1.0 - d / max(lamps[i].w, 0.01), 0.0);
		to /= max(d, 0.01);
		float lit = clamp(dot(n, to) * 0.75 + 0.25, 0.0, 1.0) * fall * fall / (0.35 + d * d * 0.35);
		float shine = pow(max(dot(n, normalize(to + view)), 0.0), 40.0) * gloss * fall;
		light += lamp_colors[i] * (lit + shine * 0.6);
	}
	light *= corner;
	float facing = dot(n, sun);
	if (facing > 0.0) {
		float through = 0.0;
		for (int i = 0; i < 4; i++) {
			bool on_z = pane_walls[i].x > 0.5;
			float t = (pane_walls[i].y - (on_z ? wp.z : wp.x)) / (on_z ? sun.z : sun.x);
			if (t < 0.05) continue;
			vec3 hit = wp + sun * t;
			vec2 q = vec2(on_z ? hit.x : hit.z, hit.y);
			vec2 mid = (panes[i].xz + panes[i].yw) * 0.5;
			vec2 half_size = (panes[i].yw - panes[i].xz) * 0.5;
			float soft = 0.012 + t * 0.012;
			vec2 in_frame = smoothstep(vec2(0.0), vec2(soft * 2.0), half_size - abs(q - mid));
			vec2 bars = smoothstep(vec2(0.02 - soft), vec2(0.025 + soft), abs(q - mid));
			through = max(through, in_frame.x * in_frame.y * (half_size.y > 0.9 ? 1.0 : bars.x * bars.y));
		}
		light += sun_color * through * facing;
	}
	ALBEDO = col * light;
}
"""

# Shared by everything outdoors.
const OPEN_AIR := """
uniform float wither = 0.0;        // 0 = the evening you remember, 1 = what is really there
uniform vec3 sun;
// The house keeps the sun off whatever stands behind it.
float sunlit(vec3 p) {
	vec3 a = (vec3(-6.9, -1.0, -12.9) - p) / sun;
	vec3 b = (vec3(6.9, 4.4, 0.9) - p) / sun;
	vec3 near = min(a, b);
	vec3 far = max(a, b);
	float enter = max(max(near.x, near.y), near.z);
	float leave = min(min(far.x, far.y), far.z);
	return 1.0 - smoothstep(0.0, 1.2, leave - max(enter, 0.0));
}
vec3 air(vec3 col, vec3 n, float lit) {
	float face = clamp(dot(n, sun) * 0.8 + 0.2, 0.0, 1.0) * lit;
	vec3 warm = col * (vec3(0.20, 0.25, 0.33) * (0.7 + 0.3 * n.y) + vec3(1.25, 0.86, 0.5) * face);
	float grey = dot(col, vec3(0.35, 0.5, 0.15));
	vec3 dead = mix(vec3(grey), col, 0.25) * (0.20 + 0.16 * n.y + 0.1 * face) * vec3(0.95, 0.97, 1.05);
	return mix(warm, dead, wither);
}
vec3 haze(vec3 col, float dist) {
	vec3 far = mix(vec3(0.80, 0.56, 0.36), vec3(0.16, 0.165, 0.175), wither);
	return mix(col, far, (1.0 - exp(-dist * mix(0.009, 0.032, wither))) * 0.92);
}
float path_x(float z) { return sin(z * 0.16) * 1.6 * smoothstep(4.0, 14.0, z); }
"""

const OUTSIDE := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
//OPEN_AIR//
//NOISE//
varying vec3 wp;
varying vec3 wn;
varying flat float kind;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	kind = UV.x;
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 a = abs(n);
	vec2 p = a.y > 0.75 ? wp.xz : (a.x > a.z ? wp.zy : wp.xy);
	float cloud = fbm(p * 0.8);
	vec3 col = COLOR.rgb * (0.8 + 0.4 * cloud);
	if (kind > 5.5) {                  // roof tiles
		vec2 q = vec2(wp.z, wp.y) / vec2(0.3, 0.2);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float row = fract(q.y);
		col *= (0.65 + 0.5 * hash21(floor(q))) * mix(0.5, 1.0, smoothstep(0.0, 0.25, row)) * (0.75 + 0.25 * smoothstep(0.5, 0.4, abs(fract(q.x) - 0.5)));
	} else if (kind > 4.5) {           // stone
		vec2 q = p / vec2(0.5, 0.26);
		q.x += 0.5 * mod(floor(q.y), 2.0) + 0.3 * hash21(vec2(floor(q.y), 1.0));
		vec2 c = abs(fract(q) - 0.5);
		col *= mix(0.5, 0.7 + 0.5 * hash21(floor(q)), smoothstep(0.5, 0.42, c.x) * smoothstep(0.5, 0.38, c.y));
	} else if (kind > 2.5) {           // timber and bark
		col *= 0.6 + 0.7 * vnoise(vec2(p.x * 24.0, p.y * 2.5));
	} else if (kind > 1.5) {           // whitewash, dirty at the foot
		col *= mix(0.62, 1.0, smoothstep(0.0, 1.1, wp.y + cloud * 0.6));
		col *= 1.0 - 0.3 * wither * smoothstep(0.35, 0.7, vnoise(vec2(p.x * 2.5, p.y * 0.25)));
	}
	ALBEDO = haze(air(col, n, kind > 1.5 && kind < 6.5 && wp.x > -7.0 && wp.x < 7.0 && wp.z < 1.0 ? 1.0 : sunlit(wp)), length(wp - CAMERA_POSITION_WORLD));
}
"""

const GROUND := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
//OPEN_AIR//
//NOISE//
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (abs(wp.x) < 6.15 && wp.z < 0.15 && wp.z > -12.15) discard;
	vec2 p = wp.xz;
	float cloud = fbm(p * 0.22);
	float fine = fbm(p * 2.7);
	vec3 grass = mix(vec3(0.075, 0.15, 0.03), vec3(0.2, 0.27, 0.06), cloud * 0.8 + fine * 0.35);
	vec3 earth = vec3(0.27, 0.19, 0.12) * (0.65 + 0.6 * fine);
	float off = abs(p.x - path_x(p.y)) + (fine - 0.5) * 0.7;
	float path = smoothstep(1.05, 0.6, off) * step(0.0, p.y);
	float ruts = smoothstep(0.16, 0.0, abs(off - 0.42)) * 0.2;
	vec3 col = mix(grass, earth * (1.0 - ruts), path);
	col = mix(col, vec3(0.11, 0.09, 0.07) * (0.6 + fine), wither * (1.0 - path) * 0.75);
	float lit = sunlit(wp) * mix(1.0, 0.35, smoothstep(0.42, 0.62, vnoise(p * vec2(0.16, 0.3) + 5.0)) * smoothstep(5.0, 12.0, abs(p.x)));
	ALBEDO = haze(air(col, vec3(0.0, 1.0, 0.0), lit), length(wp - CAMERA_POSITION_WORLD));
}
"""

# Blades and flowers. COLOR.a = how much it bends.
const GRASS := """
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, fog_disabled;
uniform float flower = 0.0;
//OPEN_AIR//
varying vec3 wp;
varying vec3 tint;
varying float up;
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 root = MODEL_MATRIX[3].xyz;
	up = COLOR.a;
	float gust = sin(TIME * 1.3 + root.x * 0.35 + root.z * 0.2) + 0.5 * sin(TIME * 3.1 + id);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wp.x += gust * 0.06 * up * (1.0 - 0.7 * wither);
	wp.y *= 1.0 - 0.35 * wither * up * (1.0 - flower);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	float pick = fract(sin(id * 12.9898) * 43758.5);
	tint = mix(vec3(0.10, 0.2, 0.035), vec3(0.34, 0.38, 0.09), pick) * (0.35 + 0.85 * up);
	tint = mix(tint, COLOR.rgb, flower);
}
void fragment() {
	vec3 col = mix(tint, vec3(0.16, 0.13, 0.095) * (0.4 + 0.8 * up), wither * (1.0 - flower));
	vec3 lit = air(col, vec3(0.0, 1.0, 0.0), sunlit(wp));
	lit += col * vec3(0.6, 0.42, 0.15) * up * (1.0 - wither) * (1.0 - flower);        // light through the tips
	if (COLOR.r > 0.5) lit = mix(lit, vec3(0.42, 0.012, 0.008), wither);             // the poppies stay
	ALBEDO = haze(lit, length(wp - CAMERA_POSITION_WORLD));
}
"""

const LEAVES := """
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, fog_disabled;
//OPEN_AIR//
//NOISE//
varying vec3 wp;
varying flat float id;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	id = COLOR.r;
	VERTEX.x += sin(TIME * 1.1 + wp.x + id * 9.0) * 0.05;
}
void fragment() {
	if (id < wither * 1.02) discard;
	vec2 p = UV * 2.0 - 1.0;
	float ragged = vnoise(UV * 9.0 + id * 70.0);
	if (length(p) > 0.55 + 0.55 * ragged || ragged < 0.26) discard;
	vec3 n = normalize(NORMAL);
	vec3 wide = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 col = mix(vec3(0.06, 0.12, 0.02), vec3(0.28, 0.3, 0.06), ragged * 0.7 + id * 0.3);
	ALBEDO = haze(air(col, wide, 1.0), length(wp - CAMERA_POSITION_WORLD));
}
"""

const SKY := """
shader_type sky;
uniform float wither = 0.0;
uniform float watch = 0.0;         // the eye behind the house: 0 = shut, 1 = wide open
uniform vec3 sun;
//NOISE//
void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	float s = max(dot(d, sun), 0.0);
	vec3 col = mix(vec3(0.86, 0.55, 0.31), vec3(0.13, 0.25, 0.36), smoothstep(0.0, 0.55, up));
	col = mix(col, vec3(1.15, 0.72, 0.33), pow(s, 6.0) * 0.6);
	vec2 q = d.xz / (up + 0.2);
	float bank = smoothstep(0.48, 0.8, fbm(q * vec2(0.8, 1.5) + TIME * 0.004));
	col = mix(col, mix(vec3(0.62, 0.36, 0.31), vec3(1.2, 0.78, 0.45), pow(s, 2.0)), bank * 0.7);
	col += vec3(1.3, 0.95, 0.55) * (smoothstep(0.9975, 0.9985, s) + pow(s, 90.0) * 0.35);

	float smoke = fbm(q * 0.9 + vec2(TIME * 0.012, 0.0) + fbm(q * 0.7) * 1.2);
	vec3 ash = mix(vec3(0.17, 0.175, 0.185), vec3(0.05, 0.052, 0.06), smoothstep(0.25, 0.75, smoke) * smoothstep(0.0, 0.25, up + 0.05));
	col = mix(col, ash, wither);

	if (watch > 0.001 && d.z < -0.2) {
		vec2 e = vec2(d.x, d.y - 0.10) / -d.z;
		float lid = 0.21 * watch * (1.0 - pow(abs(e.x) / 0.46, 2.0));
		float in_eye = smoothstep(0.0, 0.012, lid - abs(e.y));
		float r = length(e);
		float a = atan(e.y, e.x);
		vec3 eye = mix(vec3(0.62, 0.55, 0.47), vec3(0.35, 0.02, 0.015), smoothstep(0.12, 0.46, r) * (0.5 + 0.5 * vnoise(vec2(a * 14.0, r * 18.0))));
		vec3 iris = vec3(0.75, 0.05, 0.02) * (0.45 + 0.75 * vnoise(vec2(a * 22.0, r * 8.0)));
		eye = mix(eye, iris, smoothstep(0.175, 0.165, r));
		eye = mix(eye, vec3(0.0), smoothstep(0.07, 0.06, r));
		col = mix(col, vec3(0.0), smoothstep(0.1, 0.0, abs(e.y) - lid) * 0.8 * step(abs(e.x), 0.46) * watch);
		col = mix(col, eye, in_eye * step(abs(e.x), 0.46));
	}
	COLOR = col;
}
"""

# Flat pictures, drawn in code. what: 0 photograph, 1 child's drawing, 2 heights on a door post,
# 3 rug, 4 soft shadow
const PICTURE := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
uniform int what = 0;
uniform vec3 glow = vec3(0.6);     // the light where it hangs
//NOISE//
float oval(vec2 p, vec2 c, vec2 r) { return 1.0 - smoothstep(0.94, 1.06, length((p - c) / r)); }
float stroke(vec2 p, vec2 a, vec2 b, float w) {
	p += (vec2(vnoise(p * 22.0), vnoise(p * 22.0 + 40.0)) - 0.5) * 0.02;
	vec2 d = b - a;
	return 1.0 - smoothstep(w * 0.6, w, length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)));
}
float ring(vec2 p, vec2 c, float r, float w) {
	p += (vec2(vnoise(p * 18.0), vnoise(p * 18.0 + 40.0)) - 0.5) * 0.02;
	return 1.0 - smoothstep(w * 0.6, w, abs(length(p - c) - r));
}
void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y);
	vec3 col = vec3(0.0);
	float a = 1.0;
	if (what == 0) {
		col = vec3(0.50, 0.40, 0.28) * (0.75 + 0.4 * fbm(p * 4.0)) * (1.0 - 0.5 * length(p - 0.5));
		float coat = max(oval(p, vec2(0.30, 0.16), vec2(0.19, 0.38)), oval(p, vec2(0.30, 0.70), vec2(0.085, 0.115)));
		float dress = max(oval(p, vec2(0.66, 0.10), vec2(0.17, 0.40)), oval(p, vec2(0.64, 0.60), vec2(0.075, 0.1)));
		float child = max(oval(p, vec2(0.49, 0.02), vec2(0.115, 0.3)), oval(p, vec2(0.49, 0.38), vec2(0.065, 0.08)));
		col = mix(col, vec3(0.075, 0.06, 0.045), coat);
		col = mix(col, vec3(0.30, 0.24, 0.18), dress);
		col = mix(col, vec3(0.42, 0.35, 0.26), oval(p, vec2(0.64, 0.585), vec2(0.052, 0.07)));
		col = mix(col, vec3(0.55, 0.47, 0.36), child);
		col = mix(col, vec3(0.43, 0.36, 0.27), oval(p, vec2(0.49, 0.37), vec2(0.046, 0.056)));
		float cut = 0.0;               // somebody took a nail to the tall one's face
		for (int i = 0; i < 11; i++) {
			float k = float(i);
			vec2 c = vec2(0.30, 0.70) + (vec2(hash21(vec2(k, 1.0)), hash21(vec2(k, 2.0))) - 0.5) * 0.09;
			vec2 d = vec2(cos(k * 2.4), sin(k * 2.4)) * (0.07 + 0.07 * hash21(vec2(k, 5.0)));
			cut = max(cut, stroke(p, c - d, c + d, 0.011));
		}
		col = mix(col, vec3(0.85, 0.8, 0.7), cut);
	} else if (what == 1) {
		col = vec3(0.78, 0.73, 0.62) * (0.88 + 0.2 * fbm(p * 5.0));
		float sky = stroke(p, vec2(0.05, 0.93), vec2(0.95, 0.91), 0.02) + stroke(p, vec2(0.04, 0.89), vec2(0.96, 0.875), 0.015);
		col = mix(col, vec3(0.18, 0.28, 0.5), min(sky, 1.0) * 0.8);
		col = mix(col, vec3(0.16, 0.34, 0.1), max(stroke(p, vec2(0.02, 0.1), vec2(0.98, 0.11), 0.03), stroke(p, vec2(0.02, 0.06), vec2(0.98, 0.07), 0.03)) * 0.85);
		col = mix(col, vec3(0.85, 0.55, 0.05), ring(p, vec2(0.85, 0.8), 0.06, 0.02));
		// mother, child, and the tall one
		float m = ring(p, vec2(0.36, 0.56), 0.055, 0.011);
		m = max(m, max(stroke(p, vec2(0.36, 0.50), vec2(0.28, 0.24), 0.011), stroke(p, vec2(0.36, 0.50), vec2(0.44, 0.24), 0.011)));
		m = max(m, max(stroke(p, vec2(0.28, 0.24), vec2(0.44, 0.24), 0.011), stroke(p, vec2(0.36, 0.42), vec2(0.52, 0.36), 0.011)));
		m = max(m, max(stroke(p, vec2(0.33, 0.24), vec2(0.33, 0.12), 0.011), stroke(p, vec2(0.39, 0.24), vec2(0.39, 0.12), 0.011)));
		col = mix(col, vec3(0.5, 0.06, 0.05), m);
		float c = ring(p, vec2(0.56, 0.40), 0.045, 0.011);
		c = max(c, max(stroke(p, vec2(0.56, 0.355), vec2(0.56, 0.22), 0.011), stroke(p, vec2(0.52, 0.36), vec2(0.6, 0.30), 0.011)));
		c = max(c, max(stroke(p, vec2(0.56, 0.22), vec2(0.53, 0.12), 0.011), stroke(p, vec2(0.56, 0.22), vec2(0.59, 0.12), 0.011)));
		col = mix(col, vec3(0.1, 0.2, 0.45), c);
		for (int i = 0; i < 2; i++) {       // two of them have faces
			vec2 f = i == 0 ? vec2(0.36, 0.56) : vec2(0.56, 0.40);
			float face = max(oval(p, f + vec2(-0.017, 0.012), vec2(0.007)), oval(p, f + vec2(0.017, 0.012), vec2(0.007)));
			face = max(face, stroke(p, f + vec2(-0.018, -0.017), f + vec2(0.018, -0.017), 0.007));
			col = mix(col, vec3(0.06), face);
		}
		float t = ring(p, vec2(0.77, 0.62), 0.062, 0.012);
		t = max(t, max(stroke(p, vec2(0.77, 0.56), vec2(0.77, 0.30), 0.013), stroke(p, vec2(0.77, 0.50), vec2(0.70, 0.36), 0.013)));
		t = max(t, max(stroke(p, vec2(0.77, 0.50), vec2(0.84, 0.36), 0.013), stroke(p, vec2(0.84, 0.36), vec2(0.88, 0.62), 0.016)));
		t = max(t, max(stroke(p, vec2(0.77, 0.30), vec2(0.72, 0.12), 0.013), stroke(p, vec2(0.77, 0.30), vec2(0.82, 0.12), 0.013)));
		col = mix(col, vec3(0.05), t);
	} else if (what == 2) {
		col = vec3(0.34, 0.24, 0.16) * (0.7 + 0.5 * vnoise(vec2(p.x * 12.0, p.y * 9.0)));
		float marks = 0.0;
		for (int i = 0; i < 8; i++) {
			float y = 0.06 + 0.118 * float(i) - 0.004 * float(i * i);
			marks = max(marks, stroke(p, vec2(0.12, y), vec2(0.62 + 0.2 * hash21(vec2(float(i), 2.0)), y + 0.004), 0.011));
		}
		col = mix(col, vec3(0.88, 0.82, 0.7), marks);
	} else if (what == 3) {
		vec2 q = abs(p - 0.5) * 2.0;
		float edge = max(q.x, q.y);
		float line = step(0.5, fract(edge * 9.0));
		col = mix(vec3(0.22, 0.035, 0.03), vec3(0.34, 0.25, 0.15), line * step(0.6, edge) * 0.7);
		col = mix(col, vec3(0.34, 0.25, 0.15), step(q.x + q.y, 0.55) * step(0.4, q.x + q.y));
		col *= 0.7 + 0.45 * fbm(p * vec2(9.0, 30.0));
		a = step(edge, 0.985 - 0.03 * vnoise(p * 60.0));
	} else {
		a = smoothstep(1.0, 0.25, length(p * 2.0 - 1.0)) * 0.6;
	}
	ALBEDO = col * glow;
	ALPHA = a;
}
"""

const FLAME := """
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled, depth_draw_never;
uniform float lit = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], vec4(0.0, 1.0, 0.0, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	p.x += sin(TIME * 9.0 + p.y * 5.0) * 0.12 * p.y;
	float width = 0.26 * sqrt(max(p.y - 0.22, 0.0)) * (1.0 - smoothstep(0.35, 0.8, p.y)) * 2.2;
	float body = (1.0 - smoothstep(width * 0.4, width + 0.001, abs(p.x))) * step(0.22, p.y) * step(p.y, 0.78);
	float halo = exp(-dot(p - vec2(0.0, 0.42), p - vec2(0.0, 0.42)) * 9.0) * 0.16;
	ALBEDO = (mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.9, 0.6), body) * body + vec3(1.0, 0.45, 0.12) * halo) * lit;
}
"""

# Eyes scratched into the walls. They are always there; they only open once.
const WALL_EYE := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never;
uniform float open = 0.0;
varying vec2 look;
varying flat float id;
void vertex() {
	id = fract(sin(float(INSTANCE_ID) * 78.233) * 43758.5);
	vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	look = vec2(dot(to, normalize(MODEL_MATRIX[0].xyz)), dot(to, normalize(MODEL_MATRIX[1].xyz))) / (length(to) + 0.4);
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float here = smoothstep(id * 0.7, id * 0.7 + 0.3, open);
	float blink = 1.0 - smoothstep(0.0, 0.03, abs(fract(TIME * 0.13 + id) - 0.5));
	float arc = 0.62 * (1.0 - p.x * p.x * 1.15);
	float lid = arc * here * (1.0 - blink);
	float rim = 1.0 - smoothstep(0.0, 0.07, abs(abs(p.y) - lid));
	float lash = step(0.55, fract(atan(p.y, p.x) * 5.0)) * (1.0 - smoothstep(0.0, 0.2, abs(abs(p.y) - lid - 0.12))) * step(lid, abs(p.y));
	vec2 q = p - look * vec2(0.42, 0.3);
	float r = length(q);
	float ball = step(abs(p.y), lid);
	float iris = (1.0 - smoothstep(0.30, 0.33, r)) * ball;
	vec3 col = mix(vec3(0.62, 0.55, 0.46), vec3(0.6, 0.02, 0.01), iris);
	col = mix(col, vec3(0.01), max(1.0 - smoothstep(0.13, 0.15, r), max(rim, lash)));
	ALBEDO = col;
	ALPHA = max(ball, max(rim, lash * 0.8)) * step(abs(p.x), 0.93) * smoothstep(0.0, 0.1, here);
}
"""


static func make(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ArenaNoise.make_shader(code.replace("//OPEN_AIR//", OPEN_AIR))
	m.set_shader_parameter("sun", SUN)
	return m
