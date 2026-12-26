// Painted atlas over vertex colour, lit per vertex: the PS2 character look.
shader_type spatial;
render_mode vertex_lighting, specular_disabled;

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;

// One mesh serves all four soldier variants. Vertex alpha marks skin (0.5) and
// the tied-back hair only one of them has (0.25).
uniform vec2 face_offset = vec2(0.0);
uniform float tone = 1.0;
uniform vec3 hair_color = vec3(0.078, 0.063, 0.047);
uniform bool bun = false;
uniform vec3 fair_hair = vec3(0.878, 0.769, 0.471);

void vertex() {
	if (!bun && COLOR.a > 0.15 && COLOR.a < 0.35) {
		VERTEX = vec3(0.0);
	}
	if (COLOR.a > 0.4 && COLOR.a < 0.6) {
		COLOR.rgb *= tone;
	}
	if (UV.x > 0.75 && UV.y > 0.25 && UV.y < 0.375 && COLOR.r < 0.2) {
		COLOR.rgb = hair_color;
	}
	if (COLOR.a > 0.65 && COLOR.a < 0.85) {
		COLOR.rgb = fair_hair;
	}
	if (UV.x < 0.5 && UV.y < 0.25) {
		UV += face_offset;
	}
}

void fragment() {
	// both inputs are sRGB; a mid-grey texel leaves the colour unchanged
	vec3 c = clamp(COLOR.rgb * texture(atlas, UV).rgb * 2.0, 0.0, 1.0);
	// lift the darks so uniforms keep their painted detail
	c = pow(c, vec3(0.78));
	ALBEDO = pow(c, vec3(2.2));
	// flat fill light so backlit soldiers never fall to silhouette
	EMISSION = ALBEDO * 0.45;
}
