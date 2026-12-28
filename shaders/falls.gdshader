// A sheet of falling water: two layers of streaks sliding downward.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;

void fragment() {
	float a = texture(ripple, vec2(UV.x * 3.0, UV.y * 0.55 - TIME * 0.55)).r;
	float b = texture(ripple, vec2(UV.x * 7.0 + 0.3, UV.y * 0.9 - TIME * 0.9)).r;
	float foam = smoothstep(0.35, 0.75, (a + b) * 0.5);
	ALBEDO = mix(vec3(0.28, 0.45, 0.5), vec3(0.86, 0.93, 0.95), foam);
	ALPHA = (0.62 + 0.38 * foam) * smoothstep(0.0, 0.08, UV.x) * smoothstep(0.0, 0.08, 1.0 - UV.x);
}
