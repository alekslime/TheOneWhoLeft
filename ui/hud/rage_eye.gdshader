shader_type canvas_item;

// Slides the iris around by stretching the white of the eye around it.
uniform vec2 pupil = vec2(170.0, 155.0);
uniform vec2 shift = vec2(0.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0));
	vec2 p = UV * size;
	float w = 1.0 - smoothstep(54.0, 108.0, length((p - pupil) * vec2(1.0, 1.3)));
	COLOR = texture(TEXTURE, (p - shift * w) / size) * tint;
}
