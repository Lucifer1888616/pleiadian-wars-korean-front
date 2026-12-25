// Painted atlas over vertex colour, lit per vertex: the PS2 character look.
shader_type spatial;
render_mode vertex_lighting, specular_disabled;

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;

void fragment() {
	// both inputs are sRGB; a mid-grey texel leaves the colour unchanged
	vec3 c = clamp(COLOR.rgb * texture(atlas, UV).rgb * 2.0, 0.0, 1.0);
	// lift the darks so uniforms keep their painted detail
	c = pow(c, vec3(0.78));
	ALBEDO = pow(c, vec3(2.2));
	// flat fill light so backlit soldiers never fall to silhouette
	EMISSION = ALBEDO * 0.3;
}
