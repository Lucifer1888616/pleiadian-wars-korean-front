// A flag stirring in the wind; the hoist (UV.x = 0) stays on the pole.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 cloth : source_color = vec4(0.8, 0.1, 0.1, 1.0);

void vertex() {
	float loose = UV.x;
	VERTEX.z += sin(UV.x * 7.0 - TIME * 5.0 + NODE_POSITION_WORLD.x) * 0.16 * loose;
	VERTEX.y += sin(UV.x * 4.0 - TIME * 3.4) * 0.05 * loose;
}

void fragment() {
	// a seven-pointed device in the fly
	vec2 p = (UV - vec2(0.45, 0.5)) * vec2(1.5, 1.0);
	float r = length(p);
	float star = step(r, 0.17 + 0.07 * cos(atan(p.x, -p.y) * 7.0));
	float fold = 0.88 + 0.12 * sin(UV.x * 7.0 - TIME * 5.0);
	ALBEDO = mix(cloth.rgb, vec3(0.85, 0.7, 0.25), star) * fold;
	ROUGHNESS = 1.0;
}
