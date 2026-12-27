// River and sea: a dull surface broken by two drifting layers of ripple, with
// glints where crests line up. Cheap enough for the hardware of its day.
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.10, 0.19, 0.22);
uniform vec3 shallow : source_color = vec3(0.24, 0.36, 0.37);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = texture(ripple, world.xz * 0.045 + vec2(TIME * 0.018, TIME * 0.011)).r;
	float b = texture(ripple, world.zx * 0.11 - vec2(TIME * 0.027, TIME * 0.006)).r;
	float swell = (a + b) * 0.5;
	ALBEDO = mix(deep, shallow, smoothstep(0.3, 0.7, swell));
	// glints where two crests meet
	ALBEDO += vec3(0.14, 0.17, 0.17) * smoothstep(0.66, 0.82, swell);
	ROUGHNESS = 1.0;
}
