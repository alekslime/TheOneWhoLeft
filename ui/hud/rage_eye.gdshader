shader_type canvas_item;

// Slides the iris around by stretching the white of the eye around it,
// and turns the iris red when rage is ready (rage_iris 0..1), whatever frame is showing.
uniform vec2 pupil = vec2(170.0, 155.0);
uniform vec2 shift = vec2(0.0);
uniform float rage_iris : hint_range(0.0, 1.0) = 0.0;
uniform float iris_radius = 50.0;
uniform float iris_glow = 1.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0));
	vec2 p = UV * size;
	float w = 1.0 - smoothstep(54.0, 108.0, length((p - pupil) * vec2(1.0, 1.3)));
	vec4 col = texture(TEXTURE, (p - shift * w) / size);

	// The iris sits where the pupil was moved to on screen.
	float d = length(p - (pupil + shift));
	float m = (1.0 - smoothstep(iris_radius - 6.0, iris_radius, d)) * rage_iris;
	float lum = dot(col.rgb, vec3(0.3, 0.59, 0.11));
	vec3 red = vec3(min(lum * 2.4 + 0.1, 1.0), lum * 0.12, lum * 0.1) * iris_glow;
	float already_red = smoothstep(0.2, 0.5, col.r - max(col.g, col.b));   // eye_5 already has one
	col.rgb = mix(col.rgb, red, m * (1.0 - already_red));
	col.rgb = mix(col.rgb, col.rgb * vec3(1.25, 0.9, 0.9), m * already_red);

	COLOR = col * tint;
}
