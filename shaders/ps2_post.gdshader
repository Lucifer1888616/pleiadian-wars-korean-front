// Soft 448-line picture with 16-bit ordered dithering, drawn under the HUD.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float lines = 448.0;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 res = vec2(floor(lines * aspect), lines);
	vec2 cell = floor(SCREEN_UV * res);
	// a slight horizontal smear, like a composite signal
	vec2 step_x = vec2(0.6 / res.x, 0.0);
	vec3 c = texture(screen, SCREEN_UV).rgb * 0.6;
	c += (texture(screen, SCREEN_UV - step_x).rgb + texture(screen, SCREEN_UV + step_x).rgb) * 0.2;
	// bright things bleed into what is around them
	vec3 spill = vec3(0.0);
	for (int k = 0; k < 8; k++) {
		float angle = float(k) * 0.785398;
		vec2 off = vec2(cos(angle) / aspect, sin(angle)) * (k % 2 == 0 ? 3.5 : 7.0) / res.y;
		spill += max(texture(screen, SCREEN_UV + off).rgb - vec3(0.62), vec3(0.0));
	}
	c += spill / 8.0 * 0.7;
	// war-film grade: muted colour, warm highlights, cool shadows, firm contrast
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(grey), c, 0.84);
	c *= mix(vec3(0.94, 0.97, 1.03), vec3(1.07, 1.01, 0.91), smoothstep(0.2, 0.75, grey));
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.2);
	// keep shaded figures readable: open up the darkest tones
	c += 0.07 * (1.0 - smoothstep(0.0, 0.45, grey));
	int i = int(mod(cell.x, 4.0)) + int(mod(cell.y, 4.0)) * 4;
	c += (BAYER[i] / 16.0 - 0.5) / 31.0;
	c = floor(clamp(c, 0.0, 1.0) * 31.0 + 0.5) / 31.0;
	c *= 1.0 - 0.035 * mod(cell.y, 2.0);
	COLOR = vec4(c, 1.0);
}
