// Ground splat: a base layer and a road layer, tinted by vertex colour.
// UV2.x carries the road weight and UV2.y the upland weight.
shader_type spatial;

uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D base_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bump = 0.55;

varying vec2 ground_uv;

void vertex() {
	ground_uv = VERTEX.xz;
}

void fragment() {
	vec2 uv = ground_uv / 5.0;
	vec3 base = texture(base_tex, uv).rgb;
	// a second, much larger sample hides the tiling
	float macro = texture(road_tex, ground_uv / 61.0).r;
	base *= mix(0.9, 1.08, macro);
	vec3 road = texture(road_tex, uv * 0.9).rgb;
	float edge = texture(road_tex, ground_uv / 9.0).r - 0.82;
	float w = smoothstep(0.3, 0.7, UV2.x + edge * 0.8);
	// vertex colours arrive in sRGB
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(base, road, w) * tint * 1.25;
	NORMAL_MAP = mix(texture(base_n, uv).rgb, texture(road_n, uv * 0.9).rgb, w);
	NORMAL_MAP_DEPTH = bump;
	ROUGHNESS = 0.95;
}
