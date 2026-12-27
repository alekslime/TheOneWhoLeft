shader_type canvas_item;
render_mode unshaded;
// Eyelids, what is left on the eye once they are shut, and the afterimage once they open again
// (blink.gd). An afterimage is the negative of what you were looking at.

uniform sampler2D seen : source_color, filter_linear;
uniform float lids = 0.0;     // 0 open, 1 shut
uniform float ghost = 0.0;    // how strong the afterimage still is
uniform float dark = 0.0;     // the longer they are shut, the less is left of it

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// The gap between the lids: an almond, closing a little below the middle.
	float gap = (1.0 - lids) * (1.55 - 0.5 * p.x * p.x);
	float y = p.y - 0.14 * lids;
	float open = smoothstep(gap + 0.02, gap - 0.16 * smoothstep(0.0, 0.2, lids), abs(y));
	if (lids <= 0.001) open = 1.0;

	vec2 swim = vec2(noise(UV * 5.0 + TIME * 0.7), noise(UV * 5.0 - TIME * 0.6 + 9.0)) - 0.5;
	vec3 last = texture(seen, clamp(UV + swim * 0.012 * (1.0 + dark), 0.001, 0.999)).rgb;
	float luma = dot(last, vec3(0.3, 0.59, 0.11));
	vec3 negative = vec3(1.0) - last / max(max(last.r, max(last.g, last.b)), 0.08);
	negative = mix(vec3(0.35, 0.9, 0.85), negative, 0.5);
	float bright = smoothstep(0.02, 0.45, luma);

	// Behind the lids: blood through the skin, the afterimage, and the slow colours that are nothing.
	float drift = noise(UV * vec2(4.0, 2.5) + vec2(TIME * 0.25, -TIME * 0.18));
	float rings = noise(vec2(length(p) * 7.0 - TIME * 1.4, atan(p.y, p.x) * 1.5));
	vec3 inside = vec3(0.045, 0.006, 0.004) * (0.6 + drift);
	inside += vec3(0.16, 0.02, 0.13) * smoothstep(0.62, 0.95, drift * rings * 1.9) * dark;
	inside += negative * bright * 0.5 * (1.0 - dark * 0.6);

	float left = ghost * ghost;
	vec3 col = mix(inside, negative, open);
	float a = mix(1.0, bright * left * 0.42, open);
	COLOR = vec4(col, a);
}
