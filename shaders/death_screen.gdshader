shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float pixelation : hint_range(0.0, 1.0) = 0.0;
uniform float blur : hint_range(0.0, 1.0) = 0.0;
uniform float blood : hint_range(0.0, 1.5) = 0.0;
uniform float blackout : hint_range(0.0, 1.0) = 0.0;
uniform float static_amt : hint_range(0.0, 1.0) = 0.0;
uniform float low_width = 200.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bayer(vec2 cell) {
	int x = int(mod(cell.x, 4.0));
	int y = int(mod(cell.y, 4.0));
	float m[16] = float[](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0
	);
	return (m[x + y * 4] + 0.5) / 16.0;
}

void fragment() {
	float width = mix(1920.0, low_width, pixelation);
	vec2 grid = vec2(width, width * 0.5625);
	vec2 cell = floor(UV * grid);
	vec2 puv = (cell + 0.5) / grid;
	float d = bayer(cell);

	float lod = blur * 3.0;
	vec2 px = vec2(blur * 6.0) / grid;
	vec3 col = textureLod(screen_tex, puv, lod).rgb * 0.4;
	col += textureLod(screen_tex, puv + vec2(px.x, 0.0), lod).rgb * 0.15;
	col += textureLod(screen_tex, puv - vec2(px.x, 0.0), lod).rgb * 0.15;
	col += textureLod(screen_tex, puv + vec2(0.0, px.y), lod).rgb * 0.15;
	col += textureLod(screen_tex, puv - vec2(0.0, px.y), lod).rgb * 0.15;

	float grade = max(pixelation, blur);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum) * vec3(1.0, 0.62, 0.55), grade * 0.85);
	col *= mix(1.0, 0.7, grade);
	col *= 1.0 - smoothstep(0.35, 0.9, distance(UV, vec2(0.5))) * grade * 0.8;

	float steps = mix(64.0, 10.0, pixelation);
	col = floor(col * steps + d) / steps;

	float xn = UV.x * 24.0;
	float xi = floor(xn);
	float xf = fract(xn);
	float xu = xf * xf * (3.0 - 2.0 * xf);
	float n = mix(hash(vec2(xi, 1.0)), hash(vec2(xi + 1.0, 1.0)), xu);
	float streak = step(0.82, hash(vec2(floor(UV.x * 90.0), 5.0))) * 0.25 * blood;
	float edge = blood * (0.7 + 0.8 * n) + streak;
	float soft = 0.06 + blur * 0.12;
	float mask = 1.0 - smoothstep(edge - soft, edge, puv.y);
	float rim = smoothstep(0.09, 0.0, edge - puv.y);
	vec3 blood_col = mix(vec3(0.33, 0.0, 0.02), vec3(0.62, 0.02, 0.04), rim);
	blood_col *= 0.9 + 0.2 * hash(cell * 0.25);
	col = mix(col, blood_col, step(d, mask));

	col += (hash(cell + floor(TIME * 12.0)) - 0.5) * 0.06 * grade;
	col = mix(col, vec3(hash(cell + floor(TIME * 30.0))), static_amt);
	col *= step(d, 1.0 - blackout);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
