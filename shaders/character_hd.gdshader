// The same painted atlas with per-pixel lighting for the enhanced setting.
shader_type spatial;

uniform sampler2D atlas : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec3 c = clamp(COLOR.rgb * texture(atlas, UV).rgb * 2.0, 0.0, 1.0);
	// lift the darks so uniforms keep their painted detail
	c = pow(c, vec3(0.78));
	ALBEDO = pow(c, vec3(2.2));
	ROUGHNESS = 0.75;
}
