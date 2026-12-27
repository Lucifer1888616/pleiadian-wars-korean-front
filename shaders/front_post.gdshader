// A soft war-film picture: bright things bloom, shadows lean cool and
// highlights warm, and the corners fall away a little.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec3 soft = vec3(0.0);
	vec3 glow = vec3(0.0);
	for (int k = 0; k < 12; k++) {
		float a = float(k) * 0.5236;
		float r = (k % 3 == 0) ? 1.5 : ((k % 3 == 1) ? 3.0 : 5.5);
		vec3 s = texture(screen, SCREEN_UV + vec2(cos(a), sin(a)) * px * r).rgb;
		soft += s;
		// strong colour or strong light spills over
		float hot = max(s.r, max(s.g, s.b));
		float vivid = hot - min(s.r, min(s.g, s.b));
		glow += s * smoothstep(0.78, 1.0, hot) * smoothstep(0.25, 0.7, vivid + max(hot - 0.9, 0.0) * 4.0);
	}
	c = mix(c, soft / 12.0, 0.08);
	c += glow / 12.0 * 1.1;
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(grey), c, 0.98);
	c *= mix(vec3(0.93, 0.98, 1.06), vec3(1.07, 1.02, 0.91), smoothstep(0.2, 0.75, grey));
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.18);
	c += 0.05 * (1.0 - smoothstep(0.0, 0.4, grey));
	float edge = distance(SCREEN_UV, vec2(0.5));
	c *= 1.0 - smoothstep(0.45, 0.85, edge) * 0.3;
	COLOR = vec4(c, 1.0);
}
