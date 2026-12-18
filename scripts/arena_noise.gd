@tool
extends RefCounted
# Shared noise for the arena shaders. The random values sit in a small texture instead of being
# hashed per pixel: one lookup replaces four sin() calls, which integrated GPUs need.

const SIZE := 256

const GLSL := """
uniform sampler2D noise_tex : filter_linear, repeat_enable;
float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_tex, (i + f + 0.5) / 256.0, 0.0).r;     // 256 = SIZE
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}
float heartbeat(float x) {
	return pow(max(sin(x), 0.0), 6.0) * 0.6 + pow(max(sin(x - 0.9), 0.0), 6.0) * 0.4;
}
"""

static var _tex: ImageTexture = null


# A shader from `code`, with the noise functions put in at its //NOISE// line.
static func make_shader(code: String) -> Shader:
	var s := Shader.new()
	s.code = code.replace("//NOISE//", GLSL)
	if code.contains("//NOISE//"):
		s.set_default_texture_parameter("noise_tex", _texture())
	return s


# The same random values hash21() gives at whole numbers, repeating every SIZE cells.
static func _texture() -> ImageTexture:
	if _tex == null:
		var data := PackedFloat32Array()
		data.resize(SIZE * SIZE)
		for y in SIZE:
			for x in SIZE:
				var h: float = sin(x * 127.1 + y * 311.7) * 43758.5453
				data[y * SIZE + x] = h - floorf(h)
		var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, data.to_byte_array())
		img.convert(Image.FORMAT_RH)
		_tex = ImageTexture.create_from_image(img)
	return _tex
