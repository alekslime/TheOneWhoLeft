shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// A ball of nothing: what is behind it is dragged round its edge, and the middle gives no light back.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float pull = 0.5;

void fragment() {
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);     // 1 in the middle, 0 at the rim
	vec2 out_dir = normalize(NORMAL.xy + 0.0001) * vec2(1.0, -1.0);
	float bend = pow(face, 1.5) * 0.12 * pull;
	vec3 behind = texture(screen, SCREEN_UV + out_dir * bend).rgb;
	float core = smoothstep(0.86 - 0.3 * pull, 0.95 - 0.2 * pull, face);
	float ring = smoothstep(0.12, 0.0, abs(face - (0.82 - 0.3 * pull)));
	ALBEDO = mix(behind, vec3(0.0), core) + vec3(0.35, 0.08, 0.75) * ring * (0.5 + pull);
	ALPHA = smoothstep(0.0, 0.25, face);
}
