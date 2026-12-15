shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float fade : hint_range(0.0, 1.0) = 0.0;
uniform float lids : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vein(vec2 p) {
	float a = sin(p.x * 38.0 + sin(p.y * 9.0) * 2.5);
	float b = sin(p.y * 31.0 + sin(p.x * 7.0) * 2.0);
	return pow(1.0 - abs(a * b), 6.0);
}

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - 0.5;
	float r = length(c * vec2(1.0, 0.75));
	float beat = pow(0.5 + 0.5 * sin(TIME * 2.4), 8.0);

	float blur = fade * 3.0;
	vec3 col;
	col.r = textureLod(screen_tex, SCREEN_UV - c * 0.03 * fade, blur).r;
	col.g = textureLod(screen_tex, SCREEN_UV, blur).g;
	col.b = textureLod(screen_tex, SCREEN_UV + c * 0.03 * fade, blur).b;

	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum) * vec3(1.0, 0.72, 0.7), fade * 0.9);
	col *= mix(1.0, 0.45, fade);

	float vig = smoothstep(0.18 - beat * (1.0 - lids) * 0.06, 0.62, r);
	col = mix(col, vec3(0.38, 0.0, 0.02), vig * fade * 0.85);

	float cols = floor(uv.x * 64.0);
	float fx = fract(uv.x * 64.0);
	float reach = (0.01 + hash(vec2(cols, 3.7)) * 0.3) * fade * fade;
	reach *= 1.0 - pow(abs(fx - 0.5) * 2.0, 3.0) * 0.6;
	float drip = 1.0 - smoothstep(reach - 0.012, reach, uv.y);
	drip *= step(0.35, hash(vec2(cols, 9.1)));
	col = mix(col, vec3(0.3, 0.0, 0.01), drip * 0.9 * smoothstep(0.0, 0.3, fade));

	float on = smoothstep(0.0, 0.05, lids);
	float arch = c.x * c.x * 1.1;
	float edge = lids * 0.5 + arch * sin(lids * 3.14159) * 0.7;
	float gap = min(uv.y - edge, (1.0 - uv.y) - edge);
	col *= 1.0 - smoothstep(0.16, 0.0, gap) * on * 0.85;
	float lid_mask = 1.0 - smoothstep(-0.006, 0.006, gap);
	float v = vein(uv * vec2(1.0, 0.6) + vec2(0.0, TIME * 0.01));
	vec3 lid_col = vec3(0.07, 0.0, 0.01) + vec3(0.12, 0.0, 0.015) * v;
	lid_col *= 0.8 + beat * 0.5;
	lid_col += vec3(0.25, 0.02, 0.02) * smoothstep(0.05, 0.0, abs(gap)) * on;
	col = mix(col, lid_col, lid_mask * on);

	col += (hash(uv * 1000.0 + fract(TIME) * 50.0) - 0.5) * 0.05 * fade;

	COLOR = vec4(col, 1.0);
}
